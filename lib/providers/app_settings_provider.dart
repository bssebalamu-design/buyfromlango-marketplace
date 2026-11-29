import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class GuideFaq {
  const GuideFaq({required this.question, required this.answer});

  final String question;
  final String answer;
}

class AppSettingsProvider extends ChangeNotifier {
  AppSettingsProvider() {
    unawaited(load());
    _settingsChannel = _client
        .channel('public-app-settings')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'app_settings',
          callback: (_) => unawaited(load()),
        )
        .subscribe();
  }

  final SupabaseClient _client = Supabase.instance.client;

  RealtimeChannel? _settingsChannel;
  bool _isLoading = true;
  String? _errorMessage;
  String? _supportPhone;
  String? _supportEmail;
  String? _appWebsiteUrl;
  String? _smsGatewayNumber;
  String? _smsRegistrationCommand;
  String? _smsMarketplaceCommand;
  String? _smsProductDetailsCommand;
  String? _smsGuideIntro;
  String? _smsGuideStepOne;
  String? _smsGuideStepTwo;
  String? _smsGuideStepThree;
  String? _smsRegistrationHelp;
  String? _smsMarketplaceHelp;
  String? _smsProductDetailsHelp;
  String? _smsGuideNotice;
  String? _androidGuideIntro;
  List<GuideFaq> _androidGuideFaqs = <GuideFaq>[];
  List<GuideFaq> _smsGuideFaqs = <GuideFaq>[];

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get supportPhone => _supportPhone;
  String? get supportEmail => _supportEmail;
  String? get appWebsiteUrl => _appWebsiteUrl;
  String? get smsGatewayNumber => _smsGatewayNumber;
  String? get smsRegistrationCommand => _smsRegistrationCommand;
  String? get smsMarketplaceCommand => _smsMarketplaceCommand;
  String? get smsProductDetailsCommand => _smsProductDetailsCommand;
  String? get smsGuideIntro => _smsGuideIntro;
  String? get smsGuideStepOne => _smsGuideStepOne;
  String? get smsGuideStepTwo => _smsGuideStepTwo;
  String? get smsGuideStepThree => _smsGuideStepThree;
  String? get smsRegistrationHelp => _smsRegistrationHelp;
  String? get smsMarketplaceHelp => _smsMarketplaceHelp;
  String? get smsProductDetailsHelp => _smsProductDetailsHelp;
  String? get smsGuideNotice => _smsGuideNotice;
  String? get androidGuideIntro => _androidGuideIntro;
  List<GuideFaq> get androidGuideFaqs =>
      List<GuideFaq>.unmodifiable(_androidGuideFaqs);
  List<GuideFaq> get smsGuideFaqs => List<GuideFaq>.unmodifiable(_smsGuideFaqs);

  /// Public method to trigger a settings reload.
  /// This is called by the refresh button in market_screen.dart.
  Future<void> loadSettings() async {
    await load();
  }

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      final List<dynamic> rows = await _client
          .from('app_settings')
          .select('key, value');
      final Map<String, String> values = <String, String>{
        for (final dynamic row in rows)
          if (row is Map<String, dynamic> &&
              row['value']?.toString().trim().isNotEmpty == true)
            row['key'].toString(): row['value'].toString().trim(),
      };
      _supportPhone = _validatedPhone(values['support_phone']);
      _supportEmail = _validatedEmail(values['support_email']);
      _appWebsiteUrl = _validatedWebsiteUrl(values['app_website_url']);
      _smsGatewayNumber = _validatedPhone(values['sms_gateway_number']);
      _smsRegistrationCommand = _validatedCommand(
        values['sms_registration_command'],
      );
      _smsMarketplaceCommand = _validatedCommand(
        values['sms_marketplace_command'],
      );
      _smsProductDetailsCommand = _validatedCommand(
        values['sms_product_details_command'],
      );
      _smsGuideIntro = _validatedCommand(values['sms_guide_intro']);
      _smsGuideStepOne = _validatedCommand(values['sms_guide_step_one']);
      _smsGuideStepTwo = _validatedCommand(values['sms_guide_step_two']);
      _smsGuideStepThree = _validatedCommand(values['sms_guide_step_three']);
      _smsRegistrationHelp = _validatedCommand(values['sms_registration_help']);
      _smsMarketplaceHelp = _validatedCommand(values['sms_marketplace_help']);
      _smsProductDetailsHelp = _validatedCommand(
        values['sms_product_details_help'],
      );
      _smsGuideNotice = _validatedCommand(values['sms_guide_notice']);
      _androidGuideIntro = _validatedCommand(values['android_guide_intro']);
      _androidGuideFaqs = _parseGuideFaqs(values, prefix: 'android_faq_');
      _smsGuideFaqs = _parseGuideFaqs(values, prefix: 'sms_faq_');
      if (_smsGatewayNumber == null ||
          _smsRegistrationCommand == null ||
          _smsMarketplaceCommand == null ||
          _smsProductDetailsCommand == null) {
        throw StateError('SMS contact settings are incomplete or invalid.');
      }
      _errorMessage = null;
    } catch (error) {
      debugPrint('Could not load public app settings: $error');
      _supportPhone = null;
      _supportEmail = null;
      _smsGatewayNumber = null;
      _smsRegistrationCommand = null;
      _smsMarketplaceCommand = null;
      _smsProductDetailsCommand = null;
      _smsGuideIntro = null;
      _smsGuideStepOne = null;
      _smsGuideStepTwo = null;
      _smsGuideStepThree = null;
      _smsRegistrationHelp = null;
      _smsMarketplaceHelp = null;
      _smsProductDetailsHelp = null;
      _smsGuideNotice = null;
      _androidGuideIntro = null;
      _androidGuideFaqs = <GuideFaq>[];
      _smsGuideFaqs = <GuideFaq>[];
      _errorMessage = 'Contact details are unavailable right now.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    final RealtimeChannel? channel = _settingsChannel;
    if (channel != null) unawaited(_client.removeChannel(channel));
    super.dispose();
  }

  String? _validatedPhone(String? value) {
    if (value == null || !RegExp(r'^\+?[0-9\s().-]+$').hasMatch(value)) {
      return null;
    }
    return value;
  }

  String? _validatedEmail(String? value) {
    if (value == null ||
        !RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
      return null;
    }
    return value;
  }

  String? _validatedWebsiteUrl(String? value) {
    if (value == null) return null;
    final Uri? uri = Uri.tryParse(value);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        !uri.hasAuthority) {
      return null;
    }
    return uri.toString();
  }

  String? _validatedCommand(String? value) {
    final String? command = value?.trim();
    return command == null || command.isEmpty ? null : command;
  }

  List<GuideFaq> _parseGuideFaqs(
    Map<String, String> values, {
    required String prefix,
  }) {
    final RegExp keyPattern = RegExp(
      '^${RegExp.escape(prefix)}(\\d+)_(question|answer)\$',
    );
    final Map<int, Map<String, String>> entries = <int, Map<String, String>>{};
    for (final MapEntry<String, String> entry in values.entries) {
      final RegExpMatch? match = keyPattern.firstMatch(entry.key);
      if (match == null) continue;
      final int? order = int.tryParse(match.group(1)!);
      if (order == null) continue;
      entries.putIfAbsent(order, () => <String, String>{})[match.group(2)!] =
          entry.value;
    }

    final Map<String, String> replacements = <String, String>{
      'sms_gateway_number': values['sms_gateway_number'] ?? '',
      'sms_registration_command': values['sms_registration_command'] ?? '',
      'sms_marketplace_command': values['sms_marketplace_command'] ?? '',
      'sms_product_details_command':
          values['sms_product_details_command'] ?? '',
      'app_website_url': values['app_website_url'] ?? '',
      'support_email': values['support_email'] ?? '',
    };

    final List<int> sortedOrders = entries.keys.toList()..sort();
    return <GuideFaq>[
      for (final int order in sortedOrders)
        if (entries[order]?['question']?.trim().isNotEmpty == true &&
            entries[order]?['answer']?.trim().isNotEmpty == true)
          GuideFaq(
            question: _replacePlaceholders(
              entries[order]!['question']!,
              replacements,
            ),
            answer: _replacePlaceholders(
              entries[order]!['answer']!,
              replacements,
            ),
          ),
    ];
  }

  String _replacePlaceholders(String text, Map<String, String> replacements) {
    String result = text;
    for (final MapEntry<String, String> replacement in replacements.entries) {
      result = result.replaceAll('{${replacement.key}}', replacement.value);
    }
    return result;
  }
}