import 'dart:convert';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/friendly_error.dart';
import '../utils/user_session.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.location,
    this.avatarBase64,
  });

  final String id;
  final String name;
  final String phone;
  final String role; // buyer | seller | both
  final String location;
  final String? avatarBase64;

  AppUser copyWith({
    String? name,
    String? location,
    String? avatarBase64,
    bool clearAvatar = false,
  }) {
    return AppUser(
      id: id,
      name: name ?? this.name,
      phone: phone,
      role: role,
      location: location ?? this.location,
      avatarBase64: clearAvatar ? null : avatarBase64 ?? this.avatarBase64,
    );
  }

  factory AppUser.fromRow(Map<String, dynamic> row) {
    final String phone = (row['phone'] ?? '').toString();
    final String role = _normalizeRole(
      row['role'] ?? row['user_type'] ?? row['type'],
    );
    return AppUser(
      id: (row['id'] ?? row['user_id'] ?? phone).toString(),
      name: (row['name'] ?? row['full_name'] ?? '').toString(),
      phone: phone,
      role: role,
      location: (row['location'] ?? '').toString(),
      avatarBase64: row['avatar_base64']?.toString(),
    );
  }

  static String _normalizeRole(dynamic value) {
    final String raw = (value ?? '').toString().trim().toLowerCase();
    switch (raw) {
      case 'seller':
        return 'seller';
      case 'both':
        return 'both';
      case 'buyer':
      default:
        return 'buyer';
    }
  }
}

class AuthProvider extends ChangeNotifier {
  static const String _googleWebClientId =
      '575687118389-fkuhtn1ulln0ta32oiqevev9nt4scukh.apps.googleusercontent.com';
  static Future<void>? _googleSignInInitialization;

  AuthProvider() {
    _authSubscription = _supabase.auth.onAuthStateChange.listen(
      (AuthState state) =>
          unawaited(_loadAuthenticatedProfile(state.session?.user)),
    );
    _restoreSession();
  }

  static const Duration _inactivityTimeout = Duration(minutes: 5);
  Timer? _inactivityTimer;

  static const String _usersTable = 'users';
  static const String _prefsUserIdKey = 'auth_user_id';
  static const String _prefsUserNameKey = 'auth_user_name';
  static const String _prefsUserPhoneKey = 'auth_user_phone';
  static const String _prefsUserRoleKey = 'auth_user_role';
  static const String _prefsUserLocationKey = 'auth_user_location';
  static const String _profileNameKeyPrefix = 'profile_name_';
  static const String _profileAvatarKeyPrefix = 'profile_avatar_';

  final SupabaseClient _supabase = Supabase.instance.client;
  StreamSubscription<AuthState>? _authSubscription;

  AppUser? _user;
  String _pendingGoogleName = '';
  bool _isLoading = false;
  bool _isInitializing = true;
  bool _needsPhoneSetup = false;
  bool _googleSignInPending = false;
  bool _googleSignInCompleted = false;
  String? _errorMessage;

  AppUser? get user => _user;
  // Backward-compatible alias for existing call sites.
  AppUser? get appUser => _user;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  bool get needsPhoneSetup => _needsPhoneSetup;
  String? get errorMessage => _errorMessage;
  bool get isSignedIn => _user != null;

  bool consumeGoogleSignInCompleted() {
    final bool completed = _googleSignInCompleted;
    _googleSignInCompleted = false;
    return completed;
  }

  void recordActivity() {
    if (_user == null) return;
    _startInactivityTimer();
  }

  void _startInactivityTimer() {
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(_inactivityTimeout, () {
      if (_user == null) return;
      unawaited(signOut());
    });
  }

  @override
  void dispose() {
    _inactivityTimer?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<bool> signInWithGoogle() async {
    _googleSignInPending = true;
    _googleSignInCompleted = false;
    _setLoading(true);
    try {
      if (kIsWeb ||
          (defaultTargetPlatform != TargetPlatform.android &&
              defaultTargetPlatform != TargetPlatform.iOS)) {
        final bool started = await _supabase.auth.signInWithOAuth(
          OAuthProvider.google,
        );
        if (!started) _googleSignInPending = false;
        _errorMessage = null;
        return started;
      }

      await (_googleSignInInitialization ??= GoogleSignIn.instance.initialize(
        serverClientId: _googleWebClientId,
      ));
      final GoogleSignInAccount googleUser = await GoogleSignIn.instance
          .authenticate();
      final String? idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException('Google did not return an ID token.');
      }

      await _supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );
      _errorMessage = null;
      return true;
    } catch (error) {
      _googleSignInPending = false;
      debugPrint('Google sign-in failed: $error');
      _errorMessage = error is AuthException
          ? error.message
          : 'Could not start Google sign-in. Please try again.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> completeGoogleProfileSetup({
    required String phone,
    required String pin,
  }) async {
    final String normalizedPhone = normalizePhone(phone);
    if (!RegExp(r'^\+\d{10,15}$').hasMatch(normalizedPhone)) {
      throw const FormatException(
        'Enter a valid phone number in international format.',
      );
    }
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      throw const FormatException('Choose a secret 4-digit PIN.');
    }
    _setLoading(true);
    try {
      final FunctionResponse response = await _supabase.functions.invoke(
        'google-profile-setup',
        body: <String, String>{'phone': normalizedPhone, 'pin': pin},
      );
      if (response.status != 200 || response.data is! Map) {
        throw StateError('Could not complete account setup. Please try again.');
      }

      await _supabase.auth.refreshSession();
      final User? authUser = _supabase.auth.currentUser;
      if (authUser == null) {
        throw const AuthException(
          'Your session expired. Please sign in again.',
        );
      }
      final Map<String, dynamic>? profile = await _supabase
          .from(_usersTable)
          .select('user_id, phone, name, location, role')
          .eq('user_id', authUser.id)
          .maybeSingle();
      if (profile == null) {
        throw StateError('Could not load the new account profile.');
      }

      final AppUser appUser = AppUser.fromRow(profile);
      _user = appUser;
      _needsPhoneSetup = false;
      _pendingGoogleName = '';
      await _persistSession(appUser);
      _startInactivityTimer();
      _errorMessage = null;
    } catch (error) {
      debugPrint('Google account setup failed: $error');
      if (error is AuthException) {
        _errorMessage = error.message;
      } else if (error is FormatException) {
        _errorMessage = error.message;
      } else if (error is PostgrestException) {
        _errorMessage = _friendlyDbMessage(error);
      } else if (error is FunctionException) {
        _errorMessage =
            error.details?.toString() ?? 'Could not complete account setup.';
      } else if (error is StateError) {
        _errorMessage = error.message;
      } else {
        _errorMessage = 'Could not complete account setup. Please try again.';
      }
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  String get pendingGoogleName => _pendingGoogleName;

  Future<void> _loadAuthenticatedProfile(User? authUser) async {
    if (authUser == null) {
      if (_user != null || _needsPhoneSetup) {
        _user = null;
        _needsPhoneSetup = false;
        _pendingGoogleName = '';
        _inactivityTimer?.cancel();
        unawaited(_clearSession());
        notifyListeners();
      }
      return;
    }

    try {
      final Map<String, dynamic>? profile = await _supabase
          .from(_usersTable)
          .select('user_id, phone, name, location, role')
          .eq('user_id', authUser.id)
          .maybeSingle();
      if (profile != null) {
        final String verifiedPhone = authUser.phone ?? '';
        final AppUser appUser = AppUser.fromRow(profile);
        if (verifiedPhone.isNotEmpty &&
            authUser.phoneConfirmedAt != null &&
            normalizePhone(verifiedPhone) == normalizePhone(appUser.phone)) {
          _user = appUser;
          _needsPhoneSetup = false;
          _pendingGoogleName = '';
          await _persistSession(appUser);
          _startInactivityTimer();
          if (_googleSignInPending) {
            _googleSignInCompleted = true;
            _googleSignInPending = false;
          }
        } else if (_isGoogleUser(authUser)) {
          _user = null;
          _needsPhoneSetup = true;
          _pendingGoogleName = _googleDisplayName(authUser);
          _googleSignInPending = false;
        } else {
          _user = null;
          _needsPhoneSetup = false;
          _pendingGoogleName = '';
          _googleSignInPending = false;
        }
      } else if (_isGoogleUser(authUser)) {
        _user = null;
        _needsPhoneSetup = true;
        _pendingGoogleName = _googleDisplayName(authUser);
        _googleSignInPending = false;
      } else {
        _user = null;
        _needsPhoneSetup = false;
        _pendingGoogleName = '';
        _googleSignInPending = false;
      }
    } catch (error) {
      debugPrint('Could not load the authenticated profile: $error');
      _googleSignInPending = false;
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  bool _isGoogleUser(User authUser) {
    return authUser.appMetadata['provider'] == 'google' ||
        (authUser.identities?.any(
              (UserIdentity identity) => identity.provider == 'google',
            ) ??
            false);
  }

  String _googleDisplayName(User authUser) {
    final Map<String, dynamic> metadata = authUser.userMetadata ?? {};
    return (metadata['full_name'] ?? metadata['name'] ?? '').toString().trim();
  }

  String get displayName {
    final String? name = _user?.name.trim();
    if (name != null && name.isNotEmpty) return name;
    final String? phone = _user?.phone.trim();
    if (phone != null && phone.isNotEmpty) return phone;
    return 'User';
  }

  String get displayPhone => _user?.phone ?? '';

  String get displayRole {
    switch (_user?.role) {
      case 'seller':
        return 'Seller';
      case 'both':
        return 'Buyer & Seller';
      case 'buyer':
      default:
        return 'Buyer';
    }
  }

  String get displayMarketRole => displayRole;

  Future<bool> signIn({required String phone, required String pin}) async {
    try {
      await loginWithPin(phone, pin);
      return true;
    } catch (error) {
      _errorMessage ??= friendlyErrorMessage(
        error,
        fallback:
            'We could not sign you in. Please check your details and try again.',
      );
      notifyListeners();
      return false;
    }
  }

  Future<void> requestPinResetCode({required String email}) async {
    final String normalizedEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw const FormatException('Enter a valid email address.');
    }

    _setLoading(true);
    try {
      await _supabase.auth.signInWithOtp(
        email: normalizedEmail,
        shouldCreateUser: false,
      );
    } finally {
      _setLoading(false);
    }
  }

  Future<void> resetPinWithCode({
    required String email,
    required String code,
    required String pin,
  }) async {
    final String normalizedEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw const FormatException('Enter a valid email address.');
    }
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      throw const FormatException('Enter the 6-digit verification code.');
    }
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      throw const FormatException('Choose a new 4-digit PIN.');
    }

    _setLoading(true);
    try {
      final FunctionResponse response = await _supabase.functions.invoke(
        'pin-reset',
        body: <String, String>{
          'email': normalizedEmail,
          'code': code,
          'pin': pin,
        },
      );
      if (response.status != 200 || response.data is! Map) {
        throw StateError(
          'Could not reset your PIN. Check the code and try again.',
        );
      }
    } finally {
      _setLoading(false);
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  String normalizePhone(String input) {
    final String trimmed = input.trim();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < trimmed.length; i++) {
      final String ch = trimmed[i];
      final bool isDigit = ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;
      if (isDigit || (ch == '+' && buffer.isEmpty)) {
        buffer.write(ch);
      }
    }
    return buffer.toString();
  }

  String normalizeRole(String? value) {
    final String raw = (value ?? '').trim().toLowerCase();
    switch (raw) {
      case 'seller':
        return 'seller';
      case 'both':
        return 'both';
      case 'buyer':
      default:
        return 'buyer';
    }
  }

  Future<void> _restoreSession() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? id = prefs.getString(_prefsUserIdKey);
      final String? name = prefs.getString(_prefsUserNameKey);
      final String? phone = prefs.getString(_prefsUserPhoneKey);
      final String role = normalizeRole(prefs.getString(_prefsUserRoleKey));
      final String location = prefs.getString(_prefsUserLocationKey) ?? '';
      final String? verifiedPhone = UserSession.getCurrentUserPhone();
      if (id != null &&
          id.isNotEmpty &&
          phone != null &&
          phone.isNotEmpty &&
          verifiedPhone != null &&
          normalizePhone(verifiedPhone) == normalizePhone(phone)) {
        final String? profileName = prefs.getString(
          '$_profileNameKeyPrefix$id',
        );
        _user = AppUser(
          id: id,
          name: (profileName ?? name ?? '').trim().isEmpty
              ? phone
              : (profileName ?? name!).trim(),
          phone: phone,
          role: role,
          location: location,
          avatarBase64: prefs.getString('$_profileAvatarKeyPrefix$id'),
        );
      } else {
        await _clearSession();
      }
      if (_user != null) _startInactivityTimer();
    } catch (error) {
      debugPrint('Could not restore the authenticated session: $error');
      _user = null;
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> _persistSession(AppUser user) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsUserIdKey, user.id);
    await prefs.setString(_prefsUserNameKey, user.name);
    await prefs.setString(_prefsUserPhoneKey, user.phone);
    await prefs.setString(_prefsUserRoleKey, user.role);
    await prefs.setString(_prefsUserLocationKey, user.location);
    await prefs.setString('$_profileNameKeyPrefix${user.id}', user.name);
    if (user.avatarBase64 != null) {
      await prefs.setString(
        '$_profileAvatarKeyPrefix${user.id}',
        user.avatarBase64!,
      );
    }
  }

  Future<void> _clearSession() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsUserIdKey);
    await prefs.remove(_prefsUserNameKey);
    await prefs.remove(_prefsUserPhoneKey);
    await prefs.remove(_prefsUserRoleKey);
    await prefs.remove(_prefsUserLocationKey);
  }

  String _friendlyDbMessage(Object e) {
    final String raw = e.toString().toLowerCase();
    if (raw.contains('duplicate') ||
        raw.contains('unique') ||
        raw.contains('already exists')) {
      return 'An account with this phone number already exists. Please sign in.';
    }
    if (raw.contains('permission') ||
        raw.contains('policy') ||
        raw.contains('rls') ||
        raw.contains('not allowed') ||
        raw.contains('unauthorized')) {
      return 'Unable to access account records right now. Please try again later.';
    }
    if (raw.contains('relation') && raw.contains('does not exist')) {
      return 'Account setup is incomplete. Please try again later.';
    }
    if (raw.contains('violates check constraint') ||
        raw.contains('invalid input value')) {
      return 'Unable to create an account with the provided details. Please try again.';
    }
    return 'Something went wrong. Please try again.';
  }

  Future<void> loginWithPin(String phone, String pin) async {
    final String normalizedPhone = normalizePhone(phone);
    if (!RegExp(r'^\+\d{10,15}$').hasMatch(normalizedPhone)) {
      _errorMessage = 'Enter a valid phone number in international format.';
      notifyListeners();
      throw const FormatException(
        'Enter a valid phone number in international format.',
      );
    }
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      _errorMessage = 'Enter your 4-digit PIN.';
      notifyListeners();
      throw const FormatException('Enter your 4-digit PIN.');
    }

    _setLoading(true);
    bool sessionEstablished = false;
    try {
      final FunctionResponse response;
      try {
        response = await _supabase.functions.invoke(
          'app-login',
          body: <String, String>{'phone': normalizedPhone, 'pin': pin},
        );
      } on FunctionException catch (error) {
        if (error.status == 401) {
          throw const AuthException('Invalid PIN');
        }
        if (error.status == 404) {
          throw const AuthException(
            'No account found. Please register via SMS first.',
          );
        }
        throw StateError('Could not complete login. Please try again later.');
      }

      if (response.status == 401) {
        throw const AuthException('Invalid PIN');
      }
      if (response.status == 404) {
        throw const AuthException(
          'No account found. Please register via SMS first.',
        );
      }
      if (response.status != 200 || response.data is! Map) {
        throw StateError('Could not complete login. Please try again later.');
      }
      final Map<String, dynamic> sessionData = Map<String, dynamic>.from(
        response.data as Map,
      );
      final dynamic accessToken = sessionData['access_token'];
      final dynamic refreshToken = sessionData['refresh_token'];
      if (accessToken is! String ||
          accessToken.isEmpty ||
          refreshToken is! String ||
          refreshToken.isEmpty) {
        throw StateError('The login service returned an invalid session.');
      }

      await _supabase.auth.setSession(refreshToken);
      sessionEstablished = true;
      final User? authUser = _supabase.auth.currentUser;
      final String? verifiedPhone = UserSession.getCurrentUserPhone();
      if (authUser == null ||
          verifiedPhone == null ||
          normalizePhone(verifiedPhone) != normalizedPhone) {
        throw const AuthException(
          'The authenticated session does not match this phone number.',
        );
      }

      final Map<String, dynamic>? profile = await _supabase
          .from(_usersTable)
          .select('user_id, phone, name, location, role')
          .eq('phone', verifiedPhone)
          .eq('user_id', authUser.id)
          .maybeSingle();
      if (profile == null) {
        throw const AuthException(
          'No account found. Please register via SMS first.',
        );
      }

      final AppUser appUser = AppUser.fromRow(profile);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      _user = appUser.copyWith(
        avatarBase64: prefs.getString('$_profileAvatarKeyPrefix${appUser.id}'),
      );
      await _persistSession(_user!);
      _startInactivityTimer();
      _errorMessage = null;
    } catch (error) {
      debugPrint('Phone and PIN login failed: $error');
      _errorMessage = _friendlyLoginMessage(error);
      if (sessionEstablished) {
        try {
          await _supabase.auth.signOut();
        } catch (signOutError) {
          debugPrint(
            'Could not clear the incomplete auth session: $signOutError',
          );
        }
        _user = null;
        await _clearSession();
      }
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  String _friendlyLoginMessage(Object error) {
    if (error is AuthException) return error.message;
    if (error is FormatException) return error.message;
    if (error is StateError) return error.message;
    if (error is PostgrestException) return _friendlyDbMessage(error);
    return 'Could not complete login. Please try again.';
  }

  Future<void> signOut() async {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    _setLoading(true);
    try {
      await _supabase.auth.signOut();
      _user = null;
      await _clearSession();
      _errorMessage = null;
    } catch (error) {
      debugPrint('Could not sign out from Supabase: $error');
      _errorMessage = 'Unable to sign out right now. Please try again.';
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> manageAccount({required String action}) async {
    if (action != 'disable' && action != 'delete') return false;
    _setLoading(true);
    try {
      final FunctionResponse response = await _supabase.functions.invoke(
        'account-management',
        body: <String, String>{'action': action},
      );
      if (response.status != 200) {
        throw StateError(
          action == 'disable'
              ? 'We could not disable your account. Please try again.'
              : 'We could not delete your account. Please try again.',
        );
      }
      await signOut();
      _errorMessage = null;
      return true;
    } catch (error) {
      debugPrint('Account management failed: $error');
      _errorMessage = friendlyErrorMessage(
        error,
        fallback: 'We could not update your account. Please try again.',
      );
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> updateProfile({
    required String name,
    String? location,
    Uint8List? avatarBytes,
    bool removeAvatar = false,
  }) async {
    final AppUser? currentUser = _user;
    final String cleanName = name.trim();
    final String cleanLocation =
        location?.trim() ?? currentUser?.location ?? '';
    if (currentUser == null || cleanName.isEmpty) {
      _errorMessage = 'Enter a name before saving your profile.';
      notifyListeners();
      return false;
    }

    _setLoading(true);
    try {
      if (cleanName != currentUser.name ||
          cleanLocation != currentUser.location) {
        final String? authUserId = _supabase.auth.currentUser?.id;
        if (authUserId == null) {
          throw StateError('The verified authentication session has expired.');
        }
        final Map<String, dynamic>? updated = await _supabase
            .from(_usersTable)
            .update(<String, dynamic>{
              'name': cleanName,
              'location': cleanLocation,
            })
            .eq('user_id', authUserId)
            .select('user_id')
            .maybeSingle();
        if (updated == null) {
          throw StateError('The account profile could not be updated.');
        }
      }

      final String? avatarBase64 = avatarBytes == null
          ? currentUser.avatarBase64
          : base64Encode(avatarBytes);
      final AppUser updatedUser = currentUser.copyWith(
        name: cleanName,
        location: cleanLocation,
        avatarBase64: avatarBase64,
        clearAvatar: removeAvatar,
      );
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_profileNameKeyPrefix${currentUser.id}',
        cleanName,
      );
      if (removeAvatar) {
        await prefs.remove('$_profileAvatarKeyPrefix${currentUser.id}');
      } else if (avatarBase64 != null) {
        await prefs.setString(
          '$_profileAvatarKeyPrefix${currentUser.id}',
          avatarBase64,
        );
      }
      _user = updatedUser;
      await _persistSession(updatedUser);
      _errorMessage = null;
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = friendlyErrorMessage(
        e,
        fallback: 'We could not update your profile. Please try again.',
      );
      _setLoading(false);
      return false;
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
