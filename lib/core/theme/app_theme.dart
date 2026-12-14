import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'app_typography.dart';

import 'app_colors.dart';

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
        palette.primary.withValues(alpha: 0.14),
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
      dividerColor: palette.outline,
      extensions: [AppThemeExtension(palette: palette)],
    );
    final text = AppTypography.textTheme(
      base.textTheme,
      palette.textPrimary,
      palette.textSecondary,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    final input = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: palette.controlOutline),
    );
    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.headlineSmall,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
          textStyle: text.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
          elevation: 0,
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
          side: BorderSide(color: palette.controlOutline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
        ),
      ),
      cardTheme: CardTheme(
        color: palette.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(
        color: palette.outline,
        space: 1,
        thickness: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        modalBackgroundColor: palette.surface,
        constraints: const BoxConstraints(maxWidth: 640),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.surfaceHigh,
        contentTextStyle: text.bodyMedium,
        actionTextColor: palette.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceHigh,
        border: input,
        enabledBorder: input,
        focusedBorder: input.copyWith(
          borderSide: BorderSide(color: palette.primary, width: 2),
        ),
        labelStyle: TextStyle(color: palette.textSecondary),
        hintStyle: TextStyle(color: palette.textSecondary),
      ),
    );
  }
}
