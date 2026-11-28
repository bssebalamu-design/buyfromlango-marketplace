import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTypography {
  AppTypography._();

  static TextTheme textTheme(Brightness brightness) {
    final Color primary = brightness == Brightness.dark
        ? const Color(0xFFF4F8F4)
        : AppColors.primaryText;
    final Color secondary = brightness == Brightness.dark
        ? const Color(0xFFB8C7BC)
        : AppColors.secondaryText;

    TextStyle poppins(
      double size,
      FontWeight weight, {
      Color? color,
      double? height,
    }) {
      return GoogleFonts.poppins(
        fontSize: size,
        fontWeight: weight,
        color: color ?? primary,
        height: height,
      );
    }

    TextStyle inter(
      double size,
      FontWeight weight, {
      Color? color,
      double? height,
    }) {
      return GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color ?? primary,
        height: height,
      );
    }

    return TextTheme(
      displayLarge: poppins(40, FontWeight.w700, height: 1.15),
      displayMedium: poppins(34, FontWeight.w700, height: 1.2),
      headlineLarge: poppins(30, FontWeight.w700, height: 1.2),
      headlineMedium: poppins(26, FontWeight.w600, height: 1.25),
      headlineSmall: poppins(22, FontWeight.w600, height: 1.25),
      titleLarge: poppins(20, FontWeight.w600, height: 1.3),
      titleMedium: poppins(16, FontWeight.w600, height: 1.3),
      titleSmall: poppins(14, FontWeight.w500, height: 1.3),
      bodyLarge: inter(16, FontWeight.w400, color: primary, height: 1.5),
      bodyMedium: inter(14, FontWeight.w400, color: primary, height: 1.5),
      bodySmall: inter(12, FontWeight.w400, color: secondary, height: 1.45),
      labelLarge: inter(14, FontWeight.w600, height: 1.2),
      labelMedium: inter(12, FontWeight.w500, color: secondary, height: 1.2),
      labelSmall: inter(11, FontWeight.w500, color: secondary, height: 1.2),
    );
  }
}
