import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/constants.dart';

class SmsFallbackButton extends StatelessWidget {
  const SmsFallbackButton({
    super.key,
    required this.gatewayNumber,
    required this.command,
    this.compact = false,
  });

  final String gatewayNumber;
  final String command;
  final bool compact;

  Future<void> _launchSms(BuildContext context) async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('SMS is not available in a browser. Use a phone.'),
        ),
      );
      return;
    }

    final Uri smsUri = Uri(
      scheme: 'sms',
      path: gatewayNumber,
      queryParameters: <String, String>{'body': command},
    );

    try {
      final bool launched = await launchUrl(smsUri);
      if (!launched && context.mounted) {
        _showLaunchError(context);
      }
    } catch (error) {
      debugPrint('Could not open the SMS app: $error');
      if (context.mounted) _showLaunchError(context);
    }
  }

  void _showLaunchError(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not open the SMS app on this device.'),
        backgroundColor: AppColors.errorRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => _launchSms(context),
        style: compact
            ? ElevatedButton.styleFrom(
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(fontSize: 12),
              )
            : null,
        icon: Icon(Icons.sms_outlined, size: compact ? 16 : 24),
        label: const Text('Use SMS (No Internet)'),
      ),
    );
  }
}
