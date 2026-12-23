import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_colors.dart';
import 'app_typography.dart';

final themeModeProvider = NotifierProvider<ThemeModeNotifier, AppThemeMode>(() {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends Notifier<AppThemeMode> {
  static const _storageKey = 'danbudget_theme_mode';
  final _storage = const FlutterSecureStorage();

  @override
  AppThemeMode build() {
    _loadPersistedTheme();
    return AppThemeMode.darkGreen;
  }

  Future<void> _loadPersistedTheme() async {
    try {
      final saved = await _storage.read(key: _storageKey);
      if (saved == 'whiteRed') {
        state = AppThemeMode.whiteRed;
        AppColors.current = AppPalette.light;
      } else {
        state = AppThemeMode.darkGreen;
        AppColors.current = AppPalette.dark;
      }
    } catch (_) {
      // Default to darkGreen
    }
  }

  Future<void> setTheme(AppThemeMode mode) async {
    state = mode;
    AppColors.current = mode.isDark ? AppPalette.dark : AppPalette.light;
    try {
      await _storage.write(
        key: _storageKey,
        value: mode == AppThemeMode.whiteRed ? 'whiteRed' : 'darkGreen',
      );
    } catch (_) {}
  }

  Future<void> toggle() async {
    final next =
        state == AppThemeMode.darkGreen
            ? AppThemeMode.whiteRed
            : AppThemeMode.darkGreen;
    await setTheme(next);
  }
}

abstract final class AppTheme {
  static ThemeData dark() => _buildTheme(AppPalette.dark);
  static ThemeData light() => _buildTheme(AppPalette.light);

  static ThemeData _buildTheme(AppPalette palette) {
    final isDark = palette.mode.isDark;
    final scheme = ColorScheme.fromSeed(
      seedColor: palette.primary,
      brightness: isDark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: palette.primary,
      onPrimary: palette.onPrimary,
      primaryContainer: Color.alphaBlend(
        palette.primary.withValues(alpha: 0.16),
        palette.surface,
      ),
      onPrimaryContainer: palette.primary,
      secondary: palette.accent,
      surface: palette.surface,
      surfaceContainerHigh: palette.surfaceHigh,
      onSurface: palette.textPrimary,
      onSurfaceVariant: palette.textSecondary,
      error: palette.danger,
      outline: palette.controlOutline,
      outlineVariant: palette.outline,
    );
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: AppTypography.family,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.background,
      cardColor: palette.surface,
      dividerColor: palette.glassBorder,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.fuchsia: CupertinoPageTransitionsBuilder(),
        },
      ),
      extensions: [AppThemeExtension(palette: palette)],
    );
    final text = AppTypography.textTheme(
      base.textTheme,
      palette.textPrimary,
      palette.textSecondary,
    );
    const pill = StadiumBorder();
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    );

    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.headlineSmall,
        iconTheme: IconThemeData(color: palette.textPrimary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: pill,
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: pill,
          elevation: 0,
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: pill,
          foregroundColor: palette.textPrimary,
          side: BorderSide(color: palette.glassBorder),
          backgroundColor: palette.glassFill,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          shape: pill,
          foregroundColor: palette.primary,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: pill,
        backgroundColor: palette.glassFill,
        selectedColor: palette.primary.withValues(alpha: 0.18),
        disabledColor: palette.glassFill.withValues(alpha: 0.5),
        showCheckmark: false,
        side: BorderSide(color: palette.glassBorder),
        labelStyle: TextStyle(
          fontFamily: AppTypography.family,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: palette.textPrimary,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: AppTypography.family,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: palette.primary,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      cardTheme: CardTheme(
        color: palette.glassFill,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.glassBorder),
        ),
      ),
      dividerTheme: DividerThemeData(
        color:
            isDark
                ? palette.glassBorder.withValues(alpha: 0.08)
                : palette.outline.withValues(alpha: 0.65),
        space: 1,
        thickness: 1,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        constraints: BoxConstraints(maxWidth: 640),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: palette.glassBorder),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surfaceHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: palette.glassBorder),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.surfaceHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.glassBorder),
        ),
        contentTextStyle: text.bodyMedium,
        actionTextColor: palette.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.glassFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.danger, width: 1.2),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.danger, width: 1.5),
        ),
        labelStyle: TextStyle(color: palette.textSecondary),
        hintStyle: TextStyle(color: palette.textSecondary),
      ),
    );
  }
}
