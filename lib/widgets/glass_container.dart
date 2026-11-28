import 'dart:ui';

import 'package:flutter/material.dart';

import '../utils/constants.dart';

class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    this.child,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.borderRadius = 20,
    this.blurSigma = 14,
    this.color,
    this.borderColor,
    this.onTap,
  });

  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final double borderRadius;
  final double blurSigma;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(borderRadius);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color effectiveColor =
        color ?? (isDark ? const Color(0xD9102418) : AppColors.glassBackground);
    final Color effectiveBorder =
        borderColor ??
        (isDark ? const Color(0x4DD5F1DC) : AppColors.glassBorder);

    Widget content = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: effectiveBorder, width: 1),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                effectiveColor,
                effectiveColor.withValues(alpha: isDark ? 0.78 : 0.88),
              ],
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: isDark
                    ? const Color(0x44000000)
                    : const Color(0x140F2B1D),
                blurRadius: 22,
                spreadRadius: -6,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: isDark
                    ? const Color(0x183D7054)
                    : const Color(0x80FFFFFF),
                blurRadius: 10,
                offset: const Offset(-2, -3),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );

    if (margin != null) {
      content = Padding(padding: margin!, child: content);
    }

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(borderRadius: radius, onTap: onTap, child: content),
      );
    }

    return content;
  }
}
