import 'package:flutter/material.dart';

enum AppThemeMode {
  darkGreen,
  whiteRed;

  bool get isDark => this == AppThemeMode.darkGreen;
  String get displayName =>
      this == AppThemeMode.darkGreen ? 'Dark · Emerald' : 'Light · Crimson';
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
    this.cardShadow,
  });

  static const dark = AppPalette(
    mode: AppThemeMode.darkGreen,
    background: Color(0xFF101514),
    surface: Color(0xFF181E1B),
    surfaceHigh: Color(0xFF212925),
    outline: Color(0xFF34413A),
    controlOutline: Color(0xFF62766B),
    primary: Color(0xFF75E2B1),
    primaryDark: Color(0xFF49BD8A),
    onPrimary: Color(0xFF10241B),
    accent: Color(0xFF8BBBF4),
    textPrimary: Color(0xFFF1F6F2),
    textSecondary: Color(0xFFA9B8AE),
    success: Color(0xFF8ADAA9),
    warning: Color(0xFFF3CC76),
    danger: Color(0xFFFFA19A),
    needs: Color(0xFF8BBBF4),
    wants: Color(0xFFC5AEF3),
    savings: Color(0xFF83D5A1),
    giving: Color(0xFFE9BE77),
  );

  static const light = AppPalette(
    mode: AppThemeMode.whiteRed,
    background: Color(0xFFF5F5F0),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFECEFE9),
    outline: Color(0xFFD8DED6),
    controlOutline: Color(0xFF718076),
    primary: Color(0xFF9F2D46),
    primaryDark: Color(0xFF792138),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF285A96),
    textPrimary: Color(0xFF18221D),
    textSecondary: Color(0xFF506157),
    success: Color(0xFF216445),
    warning: Color(0xFF79520E),
    danger: Color(0xFFA52A27),
    needs: Color(0xFF285A96),
    wants: Color(0xFF684B9E),
    savings: Color(0xFF27694B),
    giving: Color(0xFF805412),
  );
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
  static Color get cardBorder =>
      isDark
          ? current.outline.withValues(alpha: 0.45)
          : current.outline.withValues(alpha: 0.7);

  static Color get subtleBorder =>
      isDark
          ? current.outline.withValues(alpha: 0.25)
          : current.outline.withValues(alpha: 0.4);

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
    return t < 0.5 ? this : other;
  }
}
