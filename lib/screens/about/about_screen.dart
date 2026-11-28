import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/scroll_edge_buttons.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const List<_SponsorInfo> _sponsors = <_SponsorInfo>[
    _SponsorInfo(
      name: 'Spotlight Initiative',
      description:
          'A global initiative to eliminate violence against women and girls.',
      assetPath: 'assets/partners/spotlight-initiative.png',
    ),
    _SponsorInfo(
      name: 'United Nations',
      description: 'The United Nations emblem.',
      assetPath: 'assets/partners/un_logo.png',
    ),
    _SponsorInfo(
      name: 'European Union',
      description:
          'The European Union supports partnerships that strengthen communities and inclusive growth.',
      assetPath: 'assets/partners/eu-logo.png',
    ),
    _SponsorInfo(
      name: 'United Nations Development Programme (UNDP)',
      description:
          'The United Nations Development Programme supports sustainable development and inclusive livelihoods.',
      assetPath: 'assets/partners/undp.png',
    ),
    _SponsorInfo(
      name: 'Sustainable Development Goals (SDGs)',
      description:
          'The SDG wheel represents the United Nations Sustainable Development Goals.',
      assetPath: 'assets/partners/sdg-wheel.png',
    ),
    _SponsorInfo(
      name: 'SDG 5: Gender Equality',
      description:
          'Sustainable Development Goal 5 promotes gender equality and the empowerment of women and girls.',
      assetPath: 'assets/partners/sdg-gender-equality.png',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'About & Sponsors',
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ScrollEdgeButtons.builder(
                  bottomOffset: 104,
                  builder: (ScrollController controller) => ListView(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      const _AboutSlideshow(),
                      const SizedBox(height: 16),
                      GlassContainer(
                        borderRadius: 24,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Buy From Lango',
                              style: GoogleFonts.poppins(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Main developer organization',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                            const SizedBox(height: 8),
                            
                            // --- FASBEC LOGO + TEXT ROW START ---
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // REMOVED fixed height/width. 
                                // Using a SizedBox with a generous width to allow the logo to scale properly.
                                SizedBox(
                                  width: 60, // Adjust this value if you want the logo bigger/smaller
                                  child: Image.asset(
                                    'assets/partners/fasbec.png',
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'FAMILY STRENGTH FOR A BETTER CHILD',
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            // --- FASBEC LOGO + TEXT ROW END ---

                            const SizedBox(height: 8),
                            Text.rich(
                              TextSpan(
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  height: 1.5,
                                  color: AppColors.textSecondary,
                                ),
                                children: const [
                                  TextSpan(text: 'The '),
                                  TextSpan(
                                    text: 'Buy From Lango app',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  TextSpan(
                                    text:
                                        ' advances rural economic empowerment across Lango. Developed by FAMILY STRENGTH FOR A BETTER CHILD as the SPOTLIGHT INITIATIVE JOINT PROGRAMME OF THE GENDER FOR DEVELOPMENT - UGANDA, it connects farmers and buyers through ',
                                  ),
                                  TextSpan(
                                    text: 'Android and SMS',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  TextSpan(
                                    text:
                                        ', including in areas with limited internet access. Farmers can post products and buyers can contact sellers directly through chat or phone, without an intermediary.',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryGreen.withValues(
                                  alpha: 0.10,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.primaryGreen.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Text(
                                'SPOTLIGHT INITIATIVE JOINT PROGRAMME OF THE GENDER FOR DEVELOPMENT - UGANDA.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  height: 1.35,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Sponsors & Partners',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._sponsors.map(
                        (_SponsorInfo sponsor) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: GlassContainer(
                            borderRadius: 22,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _SponsorLogo(sponsor: sponsor),
                                const SizedBox(height: 12),
                                Text(
                                  sponsor.name,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.poppins(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  sponsor.description,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    height: 1.45,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _SponsorLogo extends StatelessWidget {
  const _SponsorLogo({required this.sponsor});

  final _SponsorInfo sponsor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 132,
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        color: Colors.white,
        child: Image.asset(
          sponsor.assetPath,
          fit: BoxFit.contain,
          semanticLabel: sponsor.name,
        ),
      ),
    );
  }
}

class _SponsorInfo {
  const _SponsorInfo({
    required this.name,
    required this.description,
    required this.assetPath,
  });

  final String name;
  final String description;
  final String assetPath;
}

class _AboutSlideshow extends StatefulWidget {
  const _AboutSlideshow();

  @override
  State<_AboutSlideshow> createState() => _AboutSlideshowState();
}

class _AboutSlideshowState extends State<_AboutSlideshow> {
  static const Duration _slideTransitionDuration = Duration(milliseconds: 600);

  static const List<String> _slides = <String>[
    'assets/about_slideshow/buy_from_lango_logo.png',
    'assets/about_slideshow/farm_opportunities.png',
    'assets/about_slideshow/market_connect_grow.png',
    'assets/about_slideshow/post_and_connect.png',
    'assets/about_slideshow/sms_access.png',
    'assets/about_slideshow/marketplace_opportunities.png',
  ];

  static const List<String> _labels = <String>[
    'Buy From Lango logo',
    'Farm opportunities',
    'Market, connect, and grow',
    'Post and connect',
    'Access the marketplace by SMS',
    'Marketplace opportunities',
  ];

  final PageController _pageController = PageController();
  late final Timer _timer;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (Timer timer) {
      if (!_pageController.hasClients) return;
      final int nextIndex = (_currentIndex + 1) % _slides.length;
      _pageController.animateToPage(
        nextIndex,
        duration: _slideTransitionDuration,
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: ColoredBox(
                color: Colors.white,
                child: AspectRatio(
                  aspectRatio: 3 / 2,
                  child: LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          final int cacheWidth =
                              (constraints.maxWidth *
                                      MediaQuery.devicePixelRatioOf(context))
                                  .round();
                          return PageView.builder(
                            controller: _pageController,
                            itemCount: _slides.length,
                            onPageChanged: (int index) {
                              setState(() => _currentIndex = index);
                            },
                            itemBuilder: (BuildContext context, int index) =>
                                Image.asset(
                                  _slides[index],
                                  key: ValueKey<String>(
                                    'about-slide-image-$index',
                                  ),
                                  cacheWidth: cacheWidth,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.medium,
                                  frameBuilder:
                                      (
                                        BuildContext context,
                                        Widget child,
                                        int? frame,
                                        bool wasSynchronouslyLoaded,
                                      ) {
                                        if (wasSynchronouslyLoaded) {
                                          return child;
                                        }
                                        return AnimatedOpacity(
                                          opacity: frame == null ? 0 : 1,
                                          duration: const Duration(
                                            milliseconds: 220,
                                          ),
                                          curve: Curves.easeOut,
                                          child: child,
                                        );
                                      },
                                  semanticLabel: _labels[index],
                                ),
                          );
                        },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List<Widget>.generate(_slides.length, (int index) {
                final bool isSelected = index == _currentIndex;
                return Semantics(
                  button: true,
                  label: 'Show slide ${index + 1}',
                  child: InkWell(
                    onTap: () => _pageController.animateToPage(
                      index,
                      duration: _slideTransitionDuration,
                      curve: Curves.easeInOutCubic,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: isSelected ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryGreen
                              : AppColors.primaryGreen.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}