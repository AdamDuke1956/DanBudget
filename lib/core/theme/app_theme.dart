import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// User-adjustable in-app text size preset so older adults can enlarge text
/// right inside Settings without digging into system menus.
enum AppTextSize {
  standard,
  large,
  extraLarge;

  double get scaleFactor => switch (this) {
    AppTextSize.standard => 1.0,
    AppTextSize.large => 1.15,
    AppTextSize.extraLarge => 1.28,
  };

  String get displayName => switch (this) {
    AppTextSize.standard => 'Standard',
    AppTextSize.large => 'Large',
    AppTextSize.extraLarge => 'Extra large',
  };

  String get storageValue => name;

  static AppTextSize fromStorage(String? value) => switch (value) {
    'large' => AppTextSize.large,
    'extraLarge' => AppTextSize.extraLarge,
    _ => AppTextSize.standard,
  };
}

final textSizeProvider = NotifierProvider<TextSizeNotifier, AppTextSize>(() {
  return TextSizeNotifier();
});

class TextSizeNotifier extends Notifier<AppTextSize> {
  static const _storageKey = 'danbudget_text_size';
  final _storage = const FlutterSecureStorage();

  @override
  AppTextSize build() {
    _loadPersistedSize();
    return AppTextSize.standard;
  }

  Future<void> _loadPersistedSize() async {
    try {
      final saved = await _storage.read(key: _storageKey);
      if (saved != null) {
        state = AppTextSize.fromStorage(saved);
      }
    } catch (_) {}
  }

  Future<void> setTextSize(AppTextSize size) async {
    state = size;
    try {
      await _storage.write(key: _storageKey, value: size.storageValue);
    } catch (_) {}
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, AppThemeMode>(() {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends Notifier<AppThemeMode> {
  static const _storageKey = 'danbudget_theme_mode';
  final _storage = const FlutterSecureStorage();

  @override
  AppThemeMode build() {
    _loadPersistedTheme();
    return AppThemeMode.whiteRed;
  }

  Future<void> _loadPersistedTheme() async {
    try {
      final saved = await _storage.read(key: _storageKey);
      if (saved == 'darkGreen') {
        state = AppThemeMode.darkGreen;
        AppColors.current = AppPalette.dark;
      } else {
        state = AppThemeMode.whiteRed;
        AppColors.current = AppPalette.light;
      }
    } catch (_) {
      // Default to Warm Light mode for optimal legibility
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
        palette.primary.withValues(alpha: isDark ? 0.22 : 0.14),
        palette.surface,
      ),
      onPrimaryContainer: palette.primary,
      secondary: palette.accent,
      onSecondary: isDark ? const Color(0xFF061B2E) : Colors.white,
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
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    );
    final chipShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: palette.outline, width: 1.5),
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
        iconTheme: IconThemeData(color: palette.textPrimary, size: 26),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(52, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: buttonShape,
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(52, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: buttonShape,
          elevation: 0,
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: buttonShape,
          foregroundColor: palette.textPrimary,
          side: BorderSide(color: palette.controlOutline, width: 1.5),
          backgroundColor: palette.surface,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: chipShape,
          foregroundColor: palette.primary,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.onPrimary;
          }
          return palette.controlOutline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.primary;
          }
          return palette.surfaceHigh;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.primary;
          }
          return palette.controlOutline;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: palette.controlOutline, width: 2),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(palette.onPrimary),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.primary;
          return palette.controlOutline;
        }),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: chipShape,
        backgroundColor: palette.surface,
        selectedColor: palette.primary.withValues(alpha: isDark ? 0.24 : 0.14),
        disabledColor: palette.surfaceHigh,
        showCheckmark: true,
        checkmarkColor: palette.primary,
        side: BorderSide(color: palette.outline, width: 1.4),
        labelStyle: TextStyle(
          fontFamily: AppTypography.family,
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: AppTypography.family,
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: palette.primary,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      cardTheme: CardTheme(
        color: palette.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: palette.outline, width: 1.3),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.outline.withValues(alpha: isDark ? 0.72 : 0.85),
        space: 1,
        thickness: 1.1,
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
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: palette.outline, width: 1.4),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: palette.outline, width: 1.4),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.surfaceHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.outline, width: 1.4),
        ),
        contentTextStyle: text.bodyMedium,
        actionTextColor: palette.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceHigh.withValues(alpha: isDark ? 0.75 : 0.65),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.primary, width: 2.2),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.danger, width: 1.8),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.danger, width: 2.2),
        ),
        labelStyle: TextStyle(
          color: palette.textSecondary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: TextStyle(
          color: palette.textSecondary.withValues(alpha: 0.85),
          fontSize: 15,
        ),
      ),
    );
  }
}
