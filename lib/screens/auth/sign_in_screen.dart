import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/friendly_error.dart';
import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/scroll_edge_buttons.dart';
import 'google_profile_setup_screen.dart';
import 'pin_reset_screen.dart';
import 'sign_up_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();
  bool _obscurePin = true;
  AuthProvider? _auth;
  bool _openingSetup = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AuthProvider auth = context.read<AuthProvider>();
    if (identical(_auth, auth)) return;
    _auth?.removeListener(_handleAuthChange);
    _auth = auth..addListener(_handleAuthChange);
    _handleAuthChange();
  }

  @override
  void dispose() {
    _auth?.removeListener(_handleAuthChange);
    _phoneController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _handleAuthChange() {
    final AuthProvider? auth = _auth;
    if (!mounted || auth == null || _openingSetup) return;
    if (auth.needsPhoneSetup) {
      _openingSetup = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => const GoogleProfileSetupScreen(),
          ),
        );
      });
    } else if (auth.isSignedIn && auth.consumeGoogleSignInCompleted()) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _signInWithGoogle() async {
    final AuthProvider auth = context.read<AuthProvider>();
    final bool started = await auth.signInWithGoogle();
    if (!mounted || started) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(auth.errorMessage ?? 'Google sign-in failed.')),
    );
  }

  Future<void> _openPinReset() async {
    final bool? reset = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const PinResetScreen()),
    );
    if (!mounted || reset != true) return;
    _pinController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('PIN reset. You can now sign in.')),
    );
  }

  Future<void> _openSignUp() async {
    final String? action = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const SignUpScreen()),
    );
    if (!mounted || action != 'google') return;
    await _signInWithGoogle();
  }

  Future<void> _submit() async {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final AuthProvider auth = context.read<AuthProvider>();
    try {
      final bool ok = await auth.signIn(
        phone: _phoneController.text,
        pin: _pinController.text,
      );

      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Signed in successfully.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(auth.errorMessage ?? 'Sign in failed.')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.errorMessage ??
                friendlyErrorMessage(
                  error,
                  fallback: 'We could not sign you in. Please try again.',
                ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: Center(
            child: ScrollEdgeButtons.builder(
              bottomOffset: 16,
              builder: (ScrollController controller) => SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: GlassContainer(
                    borderRadius: 28,
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                                icon: const Icon(
                                  Icons.arrow_back,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Sign In',
                                style: GoogleFonts.poppins(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Use your phone and PIN, or continue with Google. New Google accounts set up their phone and PIN once.',
                            style: GoogleFonts.inter(
                              color: AppColors.secondaryText,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [
                              AutofillHints.telephoneNumber,
                            ],
                            style: const TextStyle(
                              color: AppColors.primaryText,
                            ),
                            validator: (value) {
                              final String normalized = context
                                  .read<AuthProvider>()
                                  .normalizePhone(value ?? '');
                              final String digits = normalized.replaceAll(
                                RegExp(r'\D'),
                                '',
                              );
                              if (!normalized.startsWith('+') ||
                                  digits.length < 10) {
                                return 'Enter phone in international format (e.g. +256700000000)';
                              }
                              return null;
                            },
                            decoration: _inputDecoration(
                              label: 'Phone number (international)',
                              hint: 'e.g. +256 700 000 000',
                              icon: Icons.phone_outlined,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _pinController,
                            obscureText: _obscurePin,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) =>
                                auth.isLoading ? null : _submit(),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            style: const TextStyle(
                              color: AppColors.primaryText,
                            ),
                            validator: (value) {
                              final String pin = (value ?? '').trim();
                              if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
                                return 'Enter your 4-digit PIN.';
                              }
                              return null;
                            },
                            decoration:
                                _inputDecoration(
                                  label: 'PIN',
                                  hint: '4-digit PIN',
                                  icon: Icons.lock_outline,
                                ).copyWith(
                                  suffixIcon: IconButton(
                                    onPressed: () {
                                      setState(
                                        () => _obscurePin = !_obscurePin,
                                      );
                                    },
                                    icon: Icon(
                                      _obscurePin
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      color: AppColors.secondaryText,
                                    ),
                                  ),
                                ),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: auth.isLoading ? null : _submit,
                              child: auth.isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      'Sign In',
                                      style: GoogleFonts.inter(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: auth.isLoading ? null : _openPinReset,
                              child: const Text('Forgot PIN?'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: auth.isLoading
                                  ? null
                                  : _signInWithGoogle,
                              icon: const Icon(Icons.account_circle_outlined),
                              label: const Text('Continue with Google'),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Center(
                            child: TextButton(
                              onPressed: auth.isLoading ? null : _openSignUp,
                              child: Text(
                                'Need an account? Register by SMS',
                                style: GoogleFonts.inter(
                                  color: AppColors.primaryGreen,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: AppColors.primaryGreen),
      labelStyle: const TextStyle(color: AppColors.secondaryText),
      hintStyle: TextStyle(
        color: AppColors.secondaryText.withValues(alpha: 0.7),
      ),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.8),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.borderGreen),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.errorRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.errorRed),
      ),
    );
  }
}
