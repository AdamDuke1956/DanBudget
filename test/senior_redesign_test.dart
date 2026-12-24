import 'dart:math' as math;

import 'package:danbudget/core/theme/app_colors.dart';
import 'package:danbudget/core/theme/app_theme.dart';
import 'package:danbudget/core/widgets/motion.dart';
import 'package:danbudget/data/providers/automation_providers.dart';
import 'package:danbudget/data/services/notification_capture_service.dart';
import 'package:danbudget/presentation/more/widgets/notification_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAndroidNotificationService extends NotificationCaptureService {
  @override
  bool get isSupportedPlatform => true;

  @override
  Future<bool> isCaptureEnabled() async => true;

  @override
  Future<bool> isPermissionGranted() async => true;

  @override
  Future<bool> isListenerConnected() async => true;

  @override
  Future<bool> isBatteryOptimizationIgnored() async => true;
}

double _relativeLuminance(Color color) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

void main() {
  group('Senior-friendly Warm Clarity design system', () {
    test('defaults to Warm light mode and meets WCAG AAA text contrast', () {
      FlutterSecureStorage.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(themeModeProvider), AppThemeMode.whiteRed);
      expect(container.read(textSizeProvider), AppTextSize.standard);

      // Light mode contrast checks (WCAG AAA >= 7:1 for primary/secondary text)
      expect(
        _contrastRatio(AppPalette.light.textPrimary, AppPalette.light.surface),
        greaterThanOrEqualTo(12.0),
      );
      expect(
        _contrastRatio(
          AppPalette.light.textSecondary,
          AppPalette.light.surface,
        ),
        greaterThanOrEqualTo(7.0),
      );
      expect(
        _contrastRatio(AppPalette.light.onPrimary, AppPalette.light.primary),
        greaterThanOrEqualTo(7.0),
      );

      // Dark mode contrast checks (WCAG AAA >= 7:1 for primary/secondary text)
      expect(
        _contrastRatio(AppPalette.dark.textPrimary, AppPalette.dark.surface),
        greaterThanOrEqualTo(12.0),
      );
      expect(
        _contrastRatio(AppPalette.dark.textSecondary, AppPalette.dark.surface),
        greaterThanOrEqualTo(7.0),
      );
      expect(
        _contrastRatio(AppPalette.dark.onPrimary, AppPalette.dark.primary),
        greaterThanOrEqualTo(7.0),
      );
    });

    test('AppTextSize provider updates scale factor cleanly', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container
          .read(textSizeProvider.notifier)
          .setTextSize(AppTextSize.large);
      expect(container.read(textSizeProvider), AppTextSize.large);
      expect(container.read(textSizeProvider).scaleFactor, 1.15);

      await container
          .read(textSizeProvider.notifier)
          .setTextSize(AppTextSize.extraLarge);
      expect(container.read(textSizeProvider), AppTextSize.extraLarge);
      expect(container.read(textSizeProvider).scaleFactor, 1.28);
    });

    testWidgets(
      'AnimatedStatusPill and SoftPulseHalo animate smoothly and settle',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Column(
                children: [
                  SoftPulseHalo(
                    color: AppPalette.light.primary,
                    child: const Icon(Icons.notifications_active_rounded),
                  ),
                  AnimatedStatusPill(
                    icon: Icons.check_circle_outline_rounded,
                    label: 'Healthy pace',
                    color: AppPalette.light.success,
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('Healthy pace'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NotificationSettings omits removed test notification detector sample row',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              notificationCaptureServiceProvider.overrideWithValue(
                _FakeAndroidNotificationService(),
              ),
              merchantRulesStreamProvider.overrideWith(
                (ref) => Stream.value(const []),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const Scaffold(
                body: SingleChildScrollView(child: NotificationSettings()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Detect bank & e-wallet alerts'), findsOneWidget);
        expect(find.text('Live currency rates (MYR)'), findsOneWidget);
        expect(find.text('Test notification detector'), findsNothing);
        expect(find.text('Try sample'), findsNothing);
      },
    );
  });
}
