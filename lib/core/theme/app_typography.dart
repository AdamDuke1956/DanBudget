import 'package:flutter/material.dart';

/// High-legibility senior-friendly typography scale with open letter spacing,
/// generous line height, and tabular figures for monetary amounts.
abstract final class AppTypography {
  static const family = 'Plus Jakarta Sans';

  static TextTheme textTheme(TextTheme base, Color ink, Color muted) => base
      .apply(fontFamily: family, bodyColor: ink, displayColor: ink)
      .copyWith(
        headlineSmall: TextStyle(
          fontFamily: family,
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          height: 1.22,
          color: ink,
        ),
        titleLarge: TextStyle(
          fontFamily: family,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          height: 1.28,
          color: ink,
        ),
        titleMedium: TextStyle(
          fontFamily: family,
          fontSize: 16.5,
          fontWeight: FontWeight.w700,
          height: 1.32,
          color: ink,
        ),
        bodyLarge: TextStyle(
          fontFamily: family,
          fontSize: 16.5,
          fontWeight: FontWeight.w500,
          height: 1.5,
          color: ink,
        ),
        bodyMedium: TextStyle(
          fontFamily: family,
          fontSize: 15.5,
          fontWeight: FontWeight.w500,
          height: 1.5,
          color: ink,
        ),
        bodySmall: TextStyle(
          fontFamily: family,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          height: 1.45,
          color: muted,
        ),
        labelLarge: TextStyle(
          fontFamily: family,
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
          color: ink,
        ),
        labelMedium: TextStyle(
          fontFamily: family,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
        labelSmall: TextStyle(
          fontFamily: family,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: muted,
        ),
      );

  static TextStyle moneyAmount({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w800,
    Color? color,
  }) => TextStyle(
    fontFamily: family,
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: fontSize >= 32 ? -0.8 : -0.1,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}
