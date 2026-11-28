import 'package:flutter/material.dart';

/// Global design tokens for Buy From Lango.
/// Kept in utils/constants.dart for backward compatibility with existing imports.
class AppColors {
  AppColors._();

  // Brand palette
  static const Color primaryGreen = Color(0xFF178530);
  static const Color deepForestGreen = Color(0xFF064821);
  static const Color darkGreen = Color(0xFF0F672A);
  static const Color brightHarvestGreen = Color(0xFF43A824);
  static const Color harvestYellow = Color(0xFFFFD600);
  static const Color goldenYellow = Color(0xFFF2C400);
  static const Color white = Color(0xFFFFFFFF);
  static const Color softIvory = Color(0xFFF7F5EF);
  static const Color lightGreen = Color(0xFFEDF5E8);
  static const Color borderGreen = Color(0xFFD6E6D1);
  static const Color primaryText = Color(0xFF20352A);
  static const Color secondaryText = Color(0xFF707A72);
  static const Color errorRed = Color(0xFFD93025);

  // Legacy aliases kept for existing screens/widgets.
  static const Color primaryAccent = brightHarvestGreen;
  static const Color backgroundStart = deepForestGreen;
  static const Color backgroundMid = primaryGreen;
  static const Color backgroundEnd = darkGreen;
  static const Color backgroundDark = deepForestGreen;
  static const Color backgroundLight = darkGreen;
  static const Color gradientStart = deepForestGreen;
  static const Color gradientEnd = primaryGreen;
  static const Color accentTeal = brightHarvestGreen;

  static const Color glassBackground = Color(0xEFFFFFFF);
  static const Color glassBorder = Color(0xBFFFFFFF);

  static const Color navBarBackground = Color(0xF2FFFFFF);
  static const Color navActive = primaryGreen;
  static const Color navInactive = secondaryText;

  static const Color textPrimary = primaryText;
  static const Color textSecondary = secondaryText;
  static const Color iconColor = primaryGreen;

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      Color(0xFFFAF9F5),
      softIvory,
      Color(0xFFEEF2EC),
      Color(0xFFF6F8F0),
    ],
    stops: <double>[0.0, 0.42, 0.78, 1.0],
  );
}

class AppSupabaseConfig {
  AppSupabaseConfig._();

  // Existing project credentials (kept as-is).
  static const String url = 'https://zwnzllekdyhtuvdvyrje.supabase.co';
  static const String anonKey =
      'sb_publishable_r2b5AsykE4jvteke3irtUA_2QHQBITm';
}
