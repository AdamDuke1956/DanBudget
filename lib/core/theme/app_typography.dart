import 'package:flutter/material.dart';

abstract final class AppTypography {
  static const family = 'Plus Jakarta Sans';

  static TextTheme textTheme(TextTheme base, Color ink, Color muted) => base
      .apply(fontFamily: family, bodyColor: ink, displayColor: ink)
      .copyWith(
        headlineSmall: TextStyle(
          fontFamily: family,
          fontSize: 30,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.0,
          height: 1.15,
          color: ink,
        ),
        titleLarge: TextStyle(
          fontFamily: family,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: ink,
        ),
        titleMedium: TextStyle(
          fontFamily: family,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
        bodyMedium: TextStyle(
          fontFamily: family,
          fontSize: 14,
          height: 1.45,
          color: ink,
        ),
        bodySmall: TextStyle(
          fontFamily: family,
          fontSize: 13,
          height: 1.45,
          color: muted,
        ),
        labelLarge: TextStyle(
          fontFamily: family,
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      );

  static TextStyle moneyAmount({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
  }) => TextStyle(
    fontFamily: family,
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: fontSize >= 32 ? -1.5 : -0.25,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}
