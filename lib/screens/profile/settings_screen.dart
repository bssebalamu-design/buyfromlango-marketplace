import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../providers/market_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/scroll_edge_buttons.dart';
import 'privacy_policy_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notifications = true;
  bool _messageAlerts = true;
  bool _showPhoneToBuyers = false;
  bool _locationSuggestions = true;
  String _language = 'English';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: ScrollEdgeButtons.builder(
          bottomOffset: 20,
          builder: (ScrollController controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _section('Notifications', [
                _switch(
                  'Marketplace notifications',
                  'Get updates about listings and activity',
                  _notifications,
                  (v) => setState(() => _notifications = v),
                ),
                _switch(
                  'Message alerts',
                  'Alert me when buyers or sellers send messages',
                  _messageAlerts,
                  (v) => setState(() => _messageAlerts = v),
                ),
              ]),
              const SizedBox(height: 14),
              _section('Privacy & listings', [
                _switch(
                  'Show phone number',
                  'Preference for sharing your contact on listings where this option is supported. Review each listing before publishing.',
                  _showPhoneToBuyers,
                  (v) => setState(() => _showPhoneToBuyers = v),
                ),
                _switch(
                  'Location suggestions',
                  'Suggest district/ward information when posting',
                  _locationSuggestions,
                  (v) => setState(() => _locationSuggestions = v),
                ),
              ]),
              const SizedBox(height: 14),
              GlassContainer(
                padding: const EdgeInsets.all(8),
                child: ListTile(
                  leading: const Icon(
                    Icons.language,
                    color: AppColors.primaryGreen,
                  ),
                  title: Text(
                    'Language',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryText,
                    ),
                  ),
                  subtitle: Text(
                    _language,
                    style: GoogleFonts.inter(color: AppColors.secondaryText),
                  ),
                  trailing: DropdownButton<String>(
                    value: _language,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(
                        value: 'English',
                        child: Text('English'),
                      ),
                      DropdownMenuItem(value: 'Luo', child: Text('Luo')),
                    ],
                    onChanged: (v) =>
                        setState(() => _language = v ?? _language),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              GlassContainer(
                padding: const EdgeInsets.all(8),
                child: ListTile(
                  leading: const Icon(
                    Icons.privacy_tip_outlined,
                    color: AppColors.primaryGreen,
                  ),
                  title: Text(
                    'Privacy & Data',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryText,
                    ),
                  ),
                  subtitle: Text(
                    'Review data use, safety, and account request guidance',
                    style: GoogleFonts.inter(color: AppColors.secondaryText),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: AppColors.secondaryText,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PrivacyPolicyScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              GlassContainer(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: AppColors.primaryGreen,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Some preferences are stored on this device for now. Account-level privacy and contact settings depend on listing options and backend support.',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GlassContainer(
                padding: const EdgeInsets.all(14),
                child: ListTile(
                  leading: const Icon(
                    Icons.privacy_tip,
                    color: AppColors.primaryGreen,
                  ),
                  title: Text(
                    'Privacy Policy',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryText,
                    ),
                  ),
                  subtitle: Text(
                    'Learn about how we handle your data',
                    style: GoogleFonts.inter(color: AppColors.secondaryText),
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: AppColors.primaryText,
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const PrivacyPolicyScreen(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              _buildSafetyControlsSection(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
        ),
        GlassContainer(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _switch(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile.adaptive(
      value: value,
      onChanged: onChanged,
      activeThumbColor: AppColors.primaryGreen,
      activeTrackColor: AppColors.primaryGreen.withValues(alpha: 0.35),
      title: Text(
        title,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w600,
          color: AppColors.primaryText,
          fontSize: 14,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.inter(color: AppColors.secondaryText, fontSize: 12),
      ),
    );
  }

  Widget _buildSafetyControlsSection(BuildContext context) {
    final MarketProvider market = context.watch<MarketProvider>();
    final int hiddenCount = market.hiddenProductIds.length;
    final List<String> blockedKeys = market.blockedSellerKeys.toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Safety & content controls',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
        ),
        GlassContainer(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.visibility_off_outlined,
                  color: AppColors.primaryGreen,
                ),
                title: Text(
                  'Hidden listings',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  '$hiddenCount hidden on this device',
                  style: GoogleFonts.inter(color: AppColors.secondaryText),
                ),
                trailing: TextButton(
                  onPressed: hiddenCount == 0
                      ? null
                      : () async {
                          await context
                              .read<MarketProvider>()
                              .clearHiddenListings();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Hidden listings restored.'),
                            ),
                          );
                        },
                  child: const Text('Restore all'),
                ),
              ),
              if (market.hiddenProducts.isNotEmpty) ...[
                const Divider(color: AppColors.glassBorder, height: 1),
                ...market.hiddenProducts
                    .take(5)
                    .map(
                      (product) => ListTile(
                        dense: true,
                        title: Text(
                          product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: AppColors.primaryText,
                          ),
                        ),
                        subtitle: Text(
                          product.category,
                          style: GoogleFonts.inter(
                            color: AppColors.secondaryText,
                            fontSize: 12,
                          ),
                        ),
                        trailing: TextButton(
                          onPressed: () => context
                              .read<MarketProvider>()
                              .unhideListing(product.id),
                          child: const Text('Unhide'),
                        ),
                      ),
                    ),
                if (market.hiddenProducts.length > 5)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '+${market.hiddenProducts.length - 5} more hidden listings',
                        style: GoogleFonts.inter(
                          color: AppColors.secondaryText,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
              ],
              const Divider(color: AppColors.glassBorder, height: 1),
              ListTile(
                leading: const Icon(
                  Icons.block_outlined,
                  color: AppColors.primaryGreen,
                ),
                title: Text(
                  'Blocked sellers',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  '${blockedKeys.length} blocked on this device',
                  style: GoogleFonts.inter(color: AppColors.secondaryText),
                ),
                trailing: TextButton(
                  onPressed: blockedKeys.isEmpty
                      ? null
                      : () async {
                          await context
                              .read<MarketProvider>()
                              .clearBlockedSellers();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Blocked sellers cleared.'),
                            ),
                          );
                        },
                  child: const Text('Unblock all'),
                ),
              ),
              if (blockedKeys.isNotEmpty) ...[
                const Divider(color: AppColors.glassBorder, height: 1),
                ...blockedKeys
                    .take(5)
                    .map(
                      (key) => ListTile(
                        dense: true,
                        title: Text(
                          market.blockedSellerLabel(key),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: AppColors.primaryText,
                          ),
                        ),
                        subtitle: Text(
                          'Seller hidden from your feed',
                          style: GoogleFonts.inter(
                            color: AppColors.secondaryText,
                            fontSize: 12,
                          ),
                        ),
                        trailing: TextButton(
                          onPressed: () => context
                              .read<MarketProvider>()
                              .unblockSellerKey(key),
                          child: const Text('Unblock'),
                        ),
                      ),
                    ),
                if (blockedKeys.length > 5)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '+${blockedKeys.length - 5} more blocked sellers',
                        style: GoogleFonts.inter(
                          color: AppColors.secondaryText,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'These controls apply on this device. Report urgent or illegal content to support/admin for review.',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.secondaryText,
            ),
          ),
        ),
      ],
    );
  }
}
