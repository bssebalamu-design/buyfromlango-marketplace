import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../utils/constants.dart';
import '../home/home_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _startedLogoLoad = false;
  bool _logoLoaded = false;
  Timer? _navigationTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_startedLogoLoad) return;
    _startedLogoLoad = true;
    _loadLogo();
  }

  Future<void> _loadLogo() async {
    try {
      await precacheImage(
        const AssetImage('assets/branding/buy_from_lango_logo.png'),
        context,
        onError: (Object exception, StackTrace? stackTrace) {
          debugPrint('Could not load splash logo: $exception');
        },
      );
    } catch (e) {
      debugPrint('Could not load splash logo: $e');
    }

    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(() => _logoLoaded = true);
    _navigationTimer = Timer(const Duration(seconds: 10), () {
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              AppColors.deepForestGreen,
              AppColors.primaryGreen,
              AppColors.darkGreen,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/branding/buy_from_lango_logo.png',
                  width: MediaQuery.sizeOf(context).width * 0.42,
                  height: MediaQuery.sizeOf(context).width * 0.34,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.storefront,
                    color: Colors.white,
                    size: 72,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Buy From Lango',
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Market • Connect • Grow',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.harvestYellow,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: 180,
                  child: _logoLoaded
                      ? const LinearProgressIndicator(
                          value: 1,
                          color: AppColors.harvestYellow,
                          backgroundColor: Colors.white24,
                        )
                      : const LinearProgressIndicator(
                          color: AppColors.harvestYellow,
                          backgroundColor: Colors.white24,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
