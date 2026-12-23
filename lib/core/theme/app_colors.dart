import 'package:flutter/material.dart';

enum AppThemeMode {
  darkGreen,
  whiteRed;

  bool get isDark => this == AppThemeMode.darkGreen;
  String get displayName =>
      this == AppThemeMode.darkGreen ? 'Dark glass' : 'Light glass';
}

/// Palette tokens for a specific theme mode.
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

  // Glass & Aurora tokens
  final Color auroraA;
  final Color auroraB;
  final Color auroraC;
  final Color glassFill;
  final Color glassBorder;
  final Color glassHighlight;
  final Color sheetFill;

  final BoxShadow? cardShadow;

  bool get isDark => mode.isDark;

  // Semantic aliases used by v1.6.0 Tax Optimizer widgets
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

  static const dark = AppPalette(
    mode: AppThemeMode.darkGreen,
    background: Color(0xFF0B0F1A),
    surface: Color(0xFF141A28),
    surfaceHigh: Color(0xFF1C2436),
    outline: Color(0xFF2A3449),
    controlOutline: Color(0xFF4A5878),
    primary: Color(0xFF6EE7C8),
    primaryDark: Color(0xFF34C6A3),
    onPrimary: Color(0xFF052019),
    accent: Color(0xFF8AB4FF),
    textPrimary: Color(0xFFF3F6FC),
    textSecondary: Color(0xFF9AA6BF),
    success: Color(0xFF6EE7A0),
    warning: Color(0xFFFFD27A),
    danger: Color(0xFFFF8A8A),
    needs: Color(0xFF8AB4FF),
    wants: Color(0xFFC4A1FF),
    savings: Color(0xFF6EE7C8),
    giving: Color(0xFFFFC48A),
    auroraA: Color(0x593B82F6),
    auroraB: Color(0x4D14B8A6),
    auroraC: Color(0x47A855F7),
    glassFill: Color(0x12FFFFFF),
    glassBorder: Color(0x1FFFFFFF),
    glassHighlight: Color(0x1AFFFFFF),
    sheetFill: Color(0xD6141A28),
  );

  static const light = AppPalette(
    mode: AppThemeMode.whiteRed,
    background: Color(0xFFEEF2F8),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFF3F5FA),
    outline: Color(0xFFDCE2EC),
    controlOutline: Color(0xFF8592A8),
    primary: Color(0xFF0F766E),
    primaryDark: Color(0xFF115E59),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF3355D1),
    textPrimary: Color(0xFF0E1525),
    textSecondary: Color(0xFF556179),
    success: Color(0xFF15803D),
    warning: Color(0xFF92600A),
    danger: Color(0xFFC2262E),
    needs: Color(0xFF3355D1),
    wants: Color(0xFF7444C9),
    savings: Color(0xFF0F766E),
    giving: Color(0xFFA2580F),
    auroraA: Color(0x8C93C5FD),
    auroraB: Color(0x8099F6E4),
    auroraC: Color(0x8CDDD6FE),
    glassFill: Color(0x9EFFFFFF),
    glassBorder: Color(0xD9FFFFFF),
    glassHighlight: Color(0xCCFFFFFF),
    sheetFill: Color(0xD1FFFFFF),
    cardShadow: BoxShadow(
      color: Color(0x0D0E1525),
      blurRadius: 20,
      offset: Offset(0, 8),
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
  /// The currently active palette across the app.
  static AppPalette current = AppPalette.dark;

  static bool get isDark => current.mode.isDark;

  // Surfaces
  static Color get background => current.background;
  static Color get surface => current.surface;
  static Color get surfaceHigh => current.surfaceHigh;
  static Color get outline => current.outline;

  // Glass & Aurora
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

  // Modern border and elevation tokens
  static Color get cardBorder => current.glassBorder;

  static Color get subtleBorder =>
      isDark
          ? current.glassBorder.withValues(alpha: 0.08)
          : current.outline.withValues(alpha: 0.55);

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
