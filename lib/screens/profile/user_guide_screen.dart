import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../providers/app_settings_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';

class UserGuideScreen extends StatelessWidget {
  const UserGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppSettingsProvider settings = context.watch<AppSettingsProvider>();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('User Guide'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.android), text: 'Android users'),
              Tab(icon: Icon(Icons.sms_outlined), text: 'SMS users'),
            ],
          ),
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: AppColors.backgroundGradient,
          ),
          child: TabBarView(
            children: [
              _AndroidGuide(settings: settings),
              _SmsGuide(settings: settings),
            ],
          ),
        ),
      ),
    );
  }
}

class _AndroidGuide extends StatelessWidget {
  const _AndroidGuide({required this.settings});

  final AppSettingsProvider settings;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Using the Android app',
          style: GoogleFonts.poppins(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          settings.androidGuideIntro ??
              'Android guide information is not available right now.',
          style: GoogleFonts.inter(color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 14),
        _GuideFaqList(faqs: settings.androidGuideFaqs),
      ],
    );
  }
}

class _SmsGuide extends StatelessWidget {
  const _SmsGuide({required this.settings});

  final AppSettingsProvider settings;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Using SMS',
          style: GoogleFonts.poppins(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          settings.smsGuideIntro ??
              'SMS guide instructions are not available right now.',
          style: GoogleFonts.inter(color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 14),
        GlassContainer(
          borderRadius: 16,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.sms_outlined, color: AppColors.primaryGreen),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SMS gateway number',
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      settings.smsGatewayNumber ??
                          (settings.isLoading
                              ? 'Loading contact settings…'
                              : 'Currently unavailable'),
                      style: GoogleFonts.poppins(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (settings.errorMessage != null) ...[
          const SizedBox(height: 10),
          Text(
            settings.errorMessage!,
            style: GoogleFonts.inter(color: AppColors.errorRed, fontSize: 12),
          ),
        ],
        const SizedBox(height: 14),
        _GuideFaqList(faqs: settings.smsGuideFaqs),
        const SizedBox(height: 6),
        Text(
          settings.smsGuideNotice ??
              'SMS availability information is not available right now.',
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _GuideFaqList extends StatelessWidget {
  const _GuideFaqList({required this.faqs});

  final List<GuideFaq> faqs;

  @override
  Widget build(BuildContext context) {
    if (faqs.isEmpty) {
      return Text(
        'Guide questions are not configured yet.',
        style: GoogleFonts.inter(color: AppColors.textSecondary),
      );
    }

    return Column(
      children: [
        for (final GuideFaq faq in faqs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassContainer(
              borderRadius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                iconColor: AppColors.primaryGreen,
                collapsedIconColor: AppColors.secondaryText,
                title: Text(
                  faq.question,
                  style: GoogleFonts.poppins(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SelectableText(
                      faq.answer,
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        height: 1.45,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
