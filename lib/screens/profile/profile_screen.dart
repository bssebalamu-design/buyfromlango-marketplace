import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/scroll_edge_buttons.dart';
import '../../providers/auth_provider.dart';
import '../about/about_screen.dart';
import '../auth/sign_in_screen.dart';
import 'help_support_screen.dart';
import 'my_listings_screen.dart';
import '../market/marketplace_requests_screen.dart';
import 'privacy_policy_screen.dart';
import 'saved_items_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final bool signedIn = auth.isSignedIn;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        top: false,
        child: ScrollEdgeButtons.builder(
          bottomOffset: 112,
          builder: (ScrollController controller) => SingleChildScrollView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlassContainer(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              AppColors.primaryGreen.withValues(alpha: 0.2),
                              AppColors.harvestYellow.withValues(alpha: 0.15),
                            ],
                          ),
                        ),
                        child: _ProfileAvatar(
                          avatarBase64: signedIn
                              ? auth.user?.avatarBase64
                              : null,
                          radius: 36,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              signedIn ? auth.displayName : 'Guest User',
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              signedIn
                                  ? (auth.displayPhone.isNotEmpty
                                        ? auth.displayPhone
                                        : 'Signed in')
                                  : 'Sign in to post listings and chat with sellers.',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _InfoChip(
                                  icon: Icons.location_on_outlined,
                                  label: 'Lango',
                                ),
                                _InfoChip(
                                  icon: signedIn
                                      ? Icons.verified_user
                                      : Icons.verified_user_outlined,
                                  label: signedIn ? 'Signed In' : 'Guest',
                                ),
                                if (signedIn)
                                  _InfoChip(
                                    icon: Icons.storefront_outlined,
                                    label: auth.displayMarketRole,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                GlassContainer(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      _ProfileActionTile(
                        icon: Icons.inventory_2_outlined,
                        title: 'My Listings',
                        subtitle: 'View and manage your posted items',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const MyListingsScreen(),
                          ),
                        ),
                      ),
                      if (signedIn) ...[
                        const Divider(color: AppColors.borderGreen, height: 1),
                        _ProfileActionTile(
                          icon: Icons.local_mall_outlined,
                          title: 'Orders & Offers',
                          subtitle: 'Review requests you send or receive',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const MarketplaceRequestsScreen(),
                            ),
                          ),
                        ),
                      ],
                      const Divider(color: AppColors.borderGreen, height: 1),
                      _ProfileActionTile(
                        icon: Icons.favorite_border,
                        title: 'Saved Items',
                        subtitle: 'Keep track of products you like',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SavedItemsScreen(),
                          ),
                        ),
                      ),
                      const Divider(color: AppColors.borderGreen, height: 1),
                      _ProfileActionTile(
                        icon: Icons.settings_outlined,
                        title: 'Settings',
                        subtitle: 'Preferences and app options',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SettingsScreen(),
                          ),
                        ),
                      ),
                      const Divider(color: AppColors.borderGreen, height: 1),
                      _ProfileActionTile(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Privacy & Data',
                        subtitle: 'How data is used and your choices',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PrivacyPolicyScreen(),
                          ),
                        ),
                      ),
                      const Divider(color: AppColors.borderGreen, height: 1),
                      _ProfileActionTile(
                        icon: Icons.info_outline,
                        title: 'About & Sponsors',
                        subtitle: 'Learn about the app and supporting partners',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AboutScreen(),
                          ),
                        ),
                      ),
                      const Divider(color: AppColors.borderGreen, height: 1),
                      _ProfileActionTile(
                        icon: Icons.help_outline,
                        title: 'Help & Support',
                        subtitle: 'Get assistance and contact support',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const HelpSupportScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (signedIn)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: auth.isLoading
                            ? null
                            : () async {
                                await context.read<AuthProvider>().signOut();
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Signed out.')),
                                );
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.errorRed,
                          side: const BorderSide(color: AppColors.errorRed),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.logout),
                        label: Text(
                          'Sign Out',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: auth.isLoading
                            ? null
                            : () => _confirmAccountAction(
                                context,
                                action: 'disable',
                              ),
                        icon: const Icon(Icons.pause_circle_outline),
                        label: const Text('Disable account'),
                      ),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        onPressed: auth.isLoading
                            ? null
                            : () => _confirmAccountAction(
                                context,
                                action: 'delete',
                              ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.errorRed,
                        ),
                        icon: const Icon(Icons.delete_forever_outlined),
                        label: const Text('Delete account permanently'),
                      ),
                    ],
                  )
                else ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SignInScreen(),
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.darkGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.login),
                      label: Text(
                        'Sign In or Create Account',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmAccountAction(
    BuildContext context, {
    required String action,
  }) async {
    final bool isDelete = action == 'delete';
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isDelete ? 'Delete account permanently?' : 'Disable account?',
        ),
        content: Text(
          isDelete
              ? 'Your account and profile will be permanently deleted. This cannot be undone.'
              : 'You will not be able to sign in until an administrator restores the account.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
            child: Text(isDelete ? 'Delete account' : 'Disable account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final bool success = await context.read<AuthProvider>().manageAccount(
      action: action,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? (isDelete
                    ? 'Account deleted.'
                    : 'Account disabled. Sign-out required.')
              : context.read<AuthProvider>().errorMessage ??
                    'We could not update your account. Please try again.',
        ),
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({required this.avatarBase64, required this.radius});

  final String? avatarBase64;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (avatarBase64 == null || avatarBase64!.isEmpty) {
      return Icon(Icons.person, color: AppColors.primaryGreen, size: radius);
    }

    try {
      return CircleAvatar(
        radius: radius,
        backgroundImage: MemoryImage(base64Decode(avatarBase64!)),
      );
    } catch (_) {
      return Icon(Icons.person, color: AppColors.primaryGreen, size: radius);
    }
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.lightGreen,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.borderGreen),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primaryGreen),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.secondaryText,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileActionTile extends StatelessWidget {
  const _ProfileActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.lightGreen,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppColors.primaryGreen),
      ),
      title: Text(
        title,
        style: GoogleFonts.poppins(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.inter(color: AppColors.secondaryText, fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
    );
  }
}
