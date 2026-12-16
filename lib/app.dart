import 'dart:async';
import 'data/providers/dashboard_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/providers/automation_providers.dart';
import 'data/providers/database_providers.dart';
import 'data/services/notification_capture_service.dart';
import 'presentation/home/home_screen.dart';
import 'presentation/expenses/expenses_screen.dart';
import 'presentation/onboarding/onboarding_screen.dart';
import 'presentation/plan/plan_screen.dart';
import 'presentation/commitments/commitments_screen.dart';
import 'presentation/more/more_screen.dart';
import 'presentation/more/widgets/biometric_guard.dart';

class DanBudgetApp extends ConsumerWidget {
  const DanBudgetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    AppColors.current = themeMode.isDark ? AppPalette.dark : AppPalette.light;

    return MaterialApp(
      title: 'DanBudget',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode.isDark ? ThemeMode.dark : ThemeMode.light,
      themeAnimationDuration: Duration.zero,
      home: const AppRoot(),
    );
  }
}

/// Launch gate: shows the onboarding wizard until the profile is onboarded,
/// then the (optionally biometric-locked) main app shell.
class AppRoot extends ConsumerWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileStreamProvider);

    final Widget screen = profileAsync.when(
      loading: () => const _SplashScreen(key: ValueKey('splash')),
      error:
          (err, _) => Scaffold(
            key: const ValueKey('error'),
            backgroundColor: AppColors.background,
            body: Center(
              child: FilledButton.icon(
                onPressed: () => ref.invalidate(userProfileStreamProvider),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry loading profile'),
              ),
            ),
          ),
      data:
          (profile) =>
              profile.isOnboarded
                  ? const BiometricGuard(
                    key: ValueKey('app'),
                    child: AppShell(),
                  )
                  : const OnboardingScreen(key: ValueKey('onboarding')),
    );

    return AnimatedSwitcher(
      duration:
          MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: screen,
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
    );
  }
}

/// Bottom-navigation shell.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  int _index = 0;
  Timer? _midnight;
  void _refreshDay() {
    _midnight?.cancel();
    final now = DateTime.now();
    _midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      _refreshDay,
    );
    ref.invalidate(todayPlanStreamProvider);
    ref.invalidate(dashboardStateProvider);
  }

  late final NotificationCaptureService _capture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshDay();
    _capture = ref.read(notificationCaptureServiceProvider);
    _capture.setChangeHandler(() {
      if (mounted &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        ref.read(notificationSyncControllerProvider.notifier).syncNow();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(notificationSyncControllerProvider.notifier).syncNow();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshDay();
      ref.read(notificationSyncControllerProvider.notifier).syncNow();
    }
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _capture.setChangeHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static const destinations = [
    ('Home', 'Home', Icons.home_outlined, Icons.home_rounded),
    (
      'Expenses',
      'Spend',
      Icons.receipt_long_outlined,
      Icons.receipt_long_rounded,
    ),
    ('Plan', 'Plan', Icons.pie_chart_outline_rounded, Icons.pie_chart_rounded),
    (
      'Commitments',
      'Debts',
      Icons.account_balance_outlined,
      Icons.account_balance_rounded,
    ),
    ('More', 'More', Icons.grid_view_outlined, Icons.grid_view_rounded),
  ];

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 840;
    final colors = AppColors.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    return Scaffold(
      body: Row(
        children: [
          if (wide)
            Material(
              color: colors.surface,
              child: SafeArea(
                child: SizedBox(
                  width: scale > 1.4 ? 226 : 190,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      vertical: 24,
                      horizontal: 12,
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 0, 32),
                        child: Text(
                          'DanBudget',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      for (final (i, item) in destinations.indexed)
                        ListTile(
                          selected: i == _index,
                          selectedTileColor: colors.primary.withValues(
                            alpha: 0.10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          leading: Icon(
                            i == _index ? item.$4 : item.$3,
                            size: 21,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                          ),
                          title: Text(
                            item.$1,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onTap: () => _select(i),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            key: const ValueKey('content'),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 1200 : 720),
                child: IndexedStack(
                  index: _index,
                  children: [
                    HomeScreen(onNavigateToTab: _select),
                    ExpensesScreen(),
                    PlanScreen(),
                    CommitmentsScreen(),
                    MoreScreen(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar:
          wide
              ? null
              : Material(
                color: colors.surface,
                child: SafeArea(
                  top: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth / scale < 480;
                      final columns =
                          constraints.maxWidth / scale < 255 ? 3 : 5;
                      return Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          for (final (i, item) in destinations.indexed)
                            SizedBox(
                              width: constraints.maxWidth / columns,
                              child: Semantics(
                                selected: _index == i,
                                button: true,
                                label: item.$1,
                                onTap: () => _select(i),
                                excludeSemantics: true,
                                child: InkWell(
                                  onTap: () => _select(i),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          i == _index ? item.$4 : item.$3,
                                          size: 23,
                                          color:
                                              i == _index
                                                  ? colors.primary
                                                  : colors.textSecondary,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          compact ? item.$2 : item.$1,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight:
                                                i == _index
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                            color:
                                                i == _index
                                                    ? colors.primary
                                                    : colors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
    );
  }
}
