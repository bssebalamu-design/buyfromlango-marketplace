import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_settings_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/scroll_edge_buttons.dart';
import 'user_guide_screen.dart';
import 'privacy_policy_screen.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  Future<void> _launch(Uri uri) async {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final AppSettingsProvider settings = context.watch<AppSettingsProvider>();
    final faqs = const [
      (
        'How do I post a listing?',
        'Sign in, open the Post tab, add details and a photo, then publish. Your listing appears in the Market.',
      ),
      (
        'How do I contact a seller?',
        'Open a product and use the chat or call option when the seller has shared a phone number.',
      ),
      (
        'Why can\'t I see my listing?',
        'Check your internet connection and sign-in account. Some listings may require approval or valid location details depending on backend rules.',
      ),
      (
        'How are prices shown?',
        'Prices are displayed in UGX. Confirm quantity, units and negotiation terms directly with the seller.',
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: ScrollEdgeButtons.builder(
          bottomOffset: 20,
          builder: (ScrollController controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              GlassContainer(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Need help?',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Support for buying, selling and connecting across the Lango marketplace.',
                      style: GoogleFonts.inter(color: AppColors.secondaryText),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const UserGuideScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.menu_book_outlined),
                          label: const Text('User Guide'),
                        ),
                        if (settings.supportPhone != null)
                          OutlinedButton.icon(
                            onPressed: () => _launch(
                              Uri(scheme: 'tel', path: settings.supportPhone),
                            ),
                            icon: const Icon(Icons.call_outlined),
                            label: Text('Call ${settings.supportPhone}'),
                          ),
                        if (settings.errorMessage != null)
                          Text(
                            'Support phone unavailable. Please email support@fasbec.org.',
                            style: GoogleFonts.inter(
                              color: AppColors.errorRed,
                              fontSize: 12,
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => _launch(
                            Uri(scheme: 'mailto', path: 'support@fasbec.org'),
                          ),
                          icon: const Icon(Icons.email_outlined),
                          label: const Text('support@fasbec.org'),
                        ),
                        if (settings.appWebsiteUrl != null)
                          OutlinedButton.icon(
                            onPressed: () =>
                                _launch(Uri.parse(settings.appWebsiteUrl!)),
                            icon: const Icon(Icons.language_outlined),
                            label: const Text('Visit app website'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PrivacyPolicyScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.privacy_tip_outlined),
                          label: const Text('Privacy & Data'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Frequently asked questions',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
              const SizedBox(height: 10),
              ...faqs.map(
                (f) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassContainer(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      iconColor: AppColors.primaryGreen,
                      collapsedIconColor: AppColors.secondaryText,
                      title: Text(
                        f.$1,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText,
                          fontSize: 14,
                        ),
                      ),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            f.$2,
                            style: GoogleFonts.inter(
                              color: AppColors.secondaryText,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              GlassContainer(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      color: AppColors.primaryGreen,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Safety tip: meet in public places, verify products/services, and agree on payment terms before completing a transaction.',
                        style: GoogleFonts.inter(
                          color: AppColors.secondaryText,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GlassContainer(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.manage_accounts_outlined,
                          color: AppColors.primaryGreen,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Account & data requests',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'To request account deletion, data deletion, or correction of your information, contact marketplace support or your administrator with your registered phone number and request details. '
                      'You can also review the in-app Privacy & Data notice for what is collected and how it is used.',
                      style: GoogleFonts.inter(
                        color: AppColors.secondaryText,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PrivacyPolicyScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.open_in_new, size: 18),
                        label: const Text('View Privacy & Data'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
