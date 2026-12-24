import 'package:flutter/material.dart';

enum AppThemeMode {
  darkGreen,
  whiteRed;

  bool get isDark => this == AppThemeMode.darkGreen;
  String get displayName =>
      this == AppThemeMode.darkGreen
          ? 'Dark mode (High contrast)'
          : 'Light mode (Warm paper)';
}

/// Palette tokens for a specific theme mode.
///
/// Built with high-contrast, senior-friendly surfaces (WCAG AAA text pairs,
/// unmistakable card borders, and calm non-glare backgrounds).
class AppPalette {
  final AppThemeMode mode;
  final Color background;
  final Color surface;
  final Color surfaceHigh;
  final Color outline;
  final Color controlOutline;

  final Color primary;
  final Color primaryDark;
  final Color onPrimary;
  final Color accent;

  final Color textPrimary;
  final Color textSecondary;

  final Color success;
  final Color warning;
  final Color danger;

  final Color needs;
  final Color wants;
  final Color savings;
  final Color giving;

  // Ambient wash & card surface tokens
  final Color auroraA;
  final Color auroraB;
  final Color auroraC;
  final Color glassFill;
  final Color glassBorder;
  final Color glassHighlight;
  final Color sheetFill;

  final BoxShadow? cardShadow;

  bool get isDark => mode.isDark;

  // Semantic aliases used by Tax Optimizer widgets
  Color get bgPrimary => background;
  Color get bgSecondary => surface;
  Color get bgElevated => surfaceHigh;
  Color get borderSubtle => outline;
  Color get accentPrimary => primary;
  Color get accentSecondary => success;
  Color get accentWarning => warning;
  Color get accentDanger => danger;
  Color get textMuted => textSecondary;

  const AppPalette({
    required this.mode,
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.outline,
    required this.controlOutline,
    required this.primary,
    required this.primaryDark,
    required this.onPrimary,
    required this.accent,
    required this.textPrimary,
    required this.textSecondary,
    required this.success,
    required this.warning,
    required this.danger,
    required this.needs,
    required this.wants,
    required this.savings,
    required this.giving,
    required this.auroraA,
    required this.auroraB,
    required this.auroraC,
    required this.glassFill,
    required this.glassBorder,
    required this.glassHighlight,
    required this.sheetFill,
    this.cardShadow,
  });

  /// High-contrast deep slate dark theme with clear card borders and bright,
  /// legible emerald and sky-blue accents.
  static const dark = AppPalette(
    mode: AppThemeMode.darkGreen,
    background: Color(0xFF10151C),
    surface: Color(0xFF19222C),
    surfaceHigh: Color(0xFF23303E),
    outline: Color(0xFF364556),
    controlOutline: Color(0xFF8395AB),
    primary: Color(0xFF5EEAD4),
    primaryDark: Color(0xFF2DD4BF),
    onPrimary: Color(0xFF042622),
    accent: Color(0xFF7CC4FA),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFFC2CCD8),
    success: Color(0xFF6EE7A8),
    warning: Color(0xFFFCD34D),
    danger: Color(0xFFFCA5A5),
    needs: Color(0xFF7CC4FA),
    wants: Color(0xFFD0B8FF),
    savings: Color(0xFF5EEAD4),
    giving: Color(0xFFFDBA74),
    auroraA: Color(0x281B4D47),
    auroraB: Color(0x221E3A5F),
    auroraC: Color(0x1E283446),
    glassFill: Color(0xFF19222C),
    glassBorder: Color(0xFF364556),
    glassHighlight: Color(0xFF243140),
    sheetFill: Color(0xFF161E27),
    cardShadow: BoxShadow(
      color: Color(0x33000000),
      blurRadius: 16,
      offset: Offset(0, 6),
    ),
  );

  /// Warm alabaster paper light theme — avoids harsh pure-white glare while
  /// delivering crisp, WCAG AAA text contrast and unmistakable card boundaries.
  static const light = AppPalette(
    mode: AppThemeMode.whiteRed,
    background: Color(0xFFF6F3EC),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFEDE8DF),
    outline: Color(0xFFD5CDC0),
    controlOutline: Color(0xFF647080),
    primary: Color(0xFF0E6251),
    primaryDark: Color(0xFF09473A),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF1D4ED8),
    textPrimary: Color(0xFF161B22),
    textSecondary: Color(0xFF4A5568),
    success: Color(0xFF157347),
    warning: Color(0xFF9A5500),
    danger: Color(0xFFB91C1C),
    needs: Color(0xFF1D4ED8),
    wants: Color(0xFF6D28D9),
    savings: Color(0xFF0E6251),
    giving: Color(0xFFB45309),
    auroraA: Color(0x38D6E7DF),
    auroraB: Color(0x34E8DFCA),
    auroraC: Color(0x2CDCE6F2),
    glassFill: Color(0xFFFFFFFF),
    glassBorder: Color(0xFFD5CDC0),
    glassHighlight: Color(0xFFFDFBF7),
    sheetFill: Color(0xFFFAF8F3),
    cardShadow: BoxShadow(
      color: Color(0x14161B22),
      blurRadius: 16,
      offset: Offset(0, 6),
    ),
  );

  static AppPalette lerp(AppPalette a, AppPalette b, double t) {
    return AppPalette(
      mode: t < 0.5 ? a.mode : b.mode,
      background: Color.lerp(a.background, b.background, t)!,
      surface: Color.lerp(a.surface, b.surface, t)!,
      surfaceHigh: Color.lerp(a.surfaceHigh, b.surfaceHigh, t)!,
      outline: Color.lerp(a.outline, b.outline, t)!,
      controlOutline: Color.lerp(a.controlOutline, b.controlOutline, t)!,
      primary: Color.lerp(a.primary, b.primary, t)!,
      primaryDark: Color.lerp(a.primaryDark, b.primaryDark, t)!,
      onPrimary: Color.lerp(a.onPrimary, b.onPrimary, t)!,
      accent: Color.lerp(a.accent, b.accent, t)!,
      textPrimary: Color.lerp(a.textPrimary, b.textPrimary, t)!,
      textSecondary: Color.lerp(a.textSecondary, b.textSecondary, t)!,
      success: Color.lerp(a.success, b.success, t)!,
      warning: Color.lerp(a.warning, b.warning, t)!,
      danger: Color.lerp(a.danger, b.danger, t)!,
      needs: Color.lerp(a.needs, b.needs, t)!,
      wants: Color.lerp(a.wants, b.wants, t)!,
      savings: Color.lerp(a.savings, b.savings, t)!,
      giving: Color.lerp(a.giving, b.giving, t)!,
      auroraA: Color.lerp(a.auroraA, b.auroraA, t)!,
      auroraB: Color.lerp(a.auroraB, b.auroraB, t)!,
      auroraC: Color.lerp(a.auroraC, b.auroraC, t)!,
      glassFill: Color.lerp(a.glassFill, b.glassFill, t)!,
      glassBorder: Color.lerp(a.glassBorder, b.glassBorder, t)!,
      glassHighlight: Color.lerp(a.glassHighlight, b.glassHighlight, t)!,
      sheetFill: Color.lerp(a.sheetFill, b.sheetFill, t)!,
      cardShadow: BoxShadow.lerp(a.cardShadow, b.cardShadow, t),
    );
  }
}

/// Central color facade for DanBudget.
/// Dispatches dynamically to active theme palette while retaining seamless compatibility.
abstract final class AppColors {
  /// The currently active palette across the app (Warm light by default).
  static AppPalette current = AppPalette.light;

  static bool get isDark => current.mode.isDark;

  // Surfaces
  static Color get background => current.background;
  static Color get surface => current.surface;
  static Color get surfaceHigh => current.surfaceHigh;
  static Color get outline => current.outline;

  // Ambient & card surfaces
  static Color get auroraA => current.auroraA;
  static Color get auroraB => current.auroraB;
  static Color get auroraC => current.auroraC;
  static Color get glassFill => current.glassFill;
  static Color get glassBorder => current.glassBorder;
  static Color get glassHighlight => current.glassHighlight;
  static Color get sheetFill => current.sheetFill;

  // Brand
  static Color get primary => current.primary;
  static Color get primaryDark => current.primaryDark;
  static Color get onPrimary => current.onPrimary;
  static Color get accent => current.accent;

  // Text
  static Color get textPrimary => current.textPrimary;
  static Color get textSecondary => current.textSecondary;

  // Status
  static Color get success => current.success;
  static Color get warning => current.warning;
  static Color get danger => current.danger;

  // 40 / 30 / 20 / 10 buckets
  static Color get needs => current.needs;
  static Color get wants => current.wants;
  static Color get savings => current.savings;
  static Color get giving => current.giving;

  // Border and elevation tokens
  static Color get cardBorder => current.glassBorder;

  static Color get subtleBorder =>
      isDark
          ? current.outline.withValues(alpha: 0.72)
          : current.outline.withValues(alpha: 0.85);

  static Color get surfaceElevated => current.surfaceHigh;

  static BoxShadow? get cardShadow => current.cardShadow;

  /// Retrieves the palette attached to [context] or falls back to [current].
  static AppPalette of(BuildContext context) {
    final ext = Theme.of(context).extension<AppThemeExtension>();
    return ext?.palette ?? current;
  }
}

/// ThemeExtension to pass palette through Flutter's Theme tree.
class AppThemeExtension extends ThemeExtension<AppThemeExtension> {
  final AppPalette palette;

  const AppThemeExtension({required this.palette});

  @override
  ThemeExtension<AppThemeExtension> copyWith({AppPalette? palette}) {
    return AppThemeExtension(palette: palette ?? this.palette);
  }

  @override
  ThemeExtension<AppThemeExtension> lerp(
    covariant ThemeExtension<AppThemeExtension>? other,
    double t,
  ) {
    if (other is! AppThemeExtension) return this;
    return AppThemeExtension(
      palette: AppPalette.lerp(palette, other.palette, t),
    );
  }
}
