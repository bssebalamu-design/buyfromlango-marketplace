import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/scroll_edge_buttons.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & Data')),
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
                      'Buy From Lango — Privacy & Data Notice',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This notice explains what information the app may collect or store, how it is used, and the choices available to you. '
                      'It is provided to support transparency and safe use of the marketplace.',
                      style: GoogleFonts.inter(
                        color: AppColors.secondaryText,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const _PolicySection(
                title: 'Information you provide',
                bullets: <String>[
                  'Account details such as your name and phone number when you create or use an account.',
                  'Listings you publish, including title, description, category, price, quantity, location details, and photos you choose to upload.',
                  'Contact preferences for a listing (for example, whether your phone number is shown to interested buyers, where supported).',
                  'For listings posted by SMS, your phone number is shown to buyers by default.',
                  'Messages or enquiry text you enter in the app. Depending on the app version/backend configuration, chats may be stored locally on your device or handled by connected services.',
                ],
              ),
              const SizedBox(height: 12),
              const _PolicySection(
                title: 'Information stored on your device',
                bullets: <String>[
                  'Basic session/preferences such as sign-in state and marketplace preferences.',
                  'Saved/bookmarked listings and recently viewed items stored locally for convenience.',
                  'Local safety controls such as hidden listings or blocked sellers you choose in the app (if available).',
                ],
              ),
              const SizedBox(height: 12),
              const _PolicySection(
                title: 'How information is used',
                bullets: <String>[
                  'To create and manage your account and display your listings in the marketplace.',
                  'To help buyers and sellers connect (for example by chat or, if you choose, by phone).',
                  'To improve safety and usability, including reporting/hiding content and remembering your preferences.',
                  'To operate app features such as search, filtering, image uploads, and listing management.',
                ],
              ),
              const SizedBox(height: 12),
              const _PolicySection(
                title: 'Sharing and third-party services',
                bullets: <String>[
                  'Listing information you publish may be visible to other users of the marketplace.',
                  'The app may use third-party services (such as Supabase) to store account/listing data and images, and platform services provided by your device/Google Play.',
                  'Do not post sensitive personal information in public listings. Only share contact details you are comfortable making available according to your listing settings.',
                ],
              ),
              const SizedBox(height: 12),
              const _PolicySection(
                title: 'User-generated content and safety',
                bullets: <String>[
                  'Users are responsible for the accuracy and legality of listings and messages they submit.',
                  'Use in-app reporting or hiding controls when available to flag or remove unwanted content from your view.',
                  'Meet in safe public places, verify items/services, and avoid sending money in advance to unknown parties.',
                ],
              ),
              const SizedBox(height: 12),
              const _PolicySection(
                title: 'Your choices and requests',
                bullets: <String>[
                  'You can choose what information to include in listings and whether to show contact details where the feature is supported.',
                  'You can sign out, clear saved items/preferences on your device, and remove listings you control where supported.',
                  'To request account or data deletion, or to ask privacy questions, contact the app support/admin team using the support details provided in Help & Support or by your marketplace administrator.',
                ],
              ),
              const SizedBox(height: 12),
              GlassContainer(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Important: This in-app notice is a general summary for transparency and may need to be updated to match your published Play Store privacy policy, backend configuration, and legal requirements. '
                  'Keep your store listing privacy policy accurate and consistent with actual app behavior.',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.secondaryText,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  const _PolicySection({required this.title, required this.bullets});

  final String title;
  final List<String> bullets;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
          const SizedBox(height: 10),
          ...bullets.map(
            (String text) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Icon(
                      Icons.circle,
                      size: 6,
                      color: AppColors.primaryGreen,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      text,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        color: AppColors.secondaryText,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
