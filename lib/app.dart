import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/feedback/sound_fx.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/glass.dart';
import 'data/providers/automation_providers.dart';
import 'data/providers/dashboard_provider.dart';
import 'data/providers/database_providers.dart';
import 'data/services/notification_capture_service.dart';
import 'presentation/commitments/commitments_screen.dart';
import 'presentation/expenses/expenses_screen.dart';
import 'presentation/home/home_screen.dart';
import 'presentation/more/more_screen.dart';
import 'presentation/more/widgets/biometric_guard.dart';
import 'presentation/onboarding/onboarding_screen.dart';
import 'presentation/plan/plan_screen.dart';

class DanBudgetApp extends ConsumerWidget {
  const DanBudgetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    AppColors.current = themeMode.isDark ? AppPalette.dark : AppPalette.light;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return MaterialApp(
      title: 'DanBudget',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode.isDark ? ThemeMode.dark : ThemeMode.light,
      themeAnimationDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
      themeAnimationCurve: Curves.easeOutCubic,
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
          (err, _) => AuroraBackground(
            key: const ValueKey('error'),
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(
                child: GlassPanel(
                  padding: const EdgeInsets.all(24),
                  child: FilledButton.icon(
                    onPressed: () => ref.invalidate(userProfileStreamProvider),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry loading profile'),
                  ),
                ),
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
              : const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      child: screen,
    );
  }
}

class _SplashScreen extends StatefulWidget {
  const _SplashScreen({super.key});

  @override
  State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    _pulse = CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final emblemCore = GlassPanel(
      blur: true,
      radius: 26,
      padding: const EdgeInsets.all(22),
      borderColor: colors.primary.withValues(alpha: 0.34),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.primary.withValues(alpha: colors.isDark ? 0.22 : 0.16),
          colors.accent.withValues(alpha: colors.isDark ? 0.14 : 0.10),
          colors.glassFill,
        ],
      ),
      child: Icon(
        Icons.account_balance_wallet_rounded,
        size: 36,
        color: colors.primary,
      ),
    );

    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Semantics(
            label: 'Loading DanBudget',
            excludeSemantics: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
                  child:
                      reduceMotion
                          ? emblemCore
                          : AnimatedBuilder(
                            animation: _pulse,
                            child: emblemCore,
                            builder: (context, child) {
                              final t = _pulse.value;
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  Opacity(
                                    opacity: (0.14 + 0.24 * t).clamp(0.0, 1.0),
                                    child: Transform.scale(
                                      scale: 0.94 + 0.18 * t,
                                      child: Container(
                                        width: 96,
                                        height: 96,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            32,
                                          ),
                                          border: Border.all(
                                            color: colors.primary.withValues(
                                              alpha: 0.55,
                                            ),
                                            width: 1.5,
                                          ),
                                          color: colors.primary.withValues(
                                            alpha: 0.12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Transform.scale(
                                    scale: 0.97 + 0.04 * t,
                                    child: child,
                                  ),
                                ],
                              );
                            },
                          ),
                ),
                const SizedBox(height: 18),
                Text(
                  'DanBudget',
                  style: text.titleLarge?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating glass bottom-navigation shell.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  int _index = 0;
  int _previousIndex = 0;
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
    ref.read(feedbackSettingsProvider);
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

  void _select(int index) {
    if (_index == index) return;
    SoundFx.play(Sfx.select);
    setState(() {
      _previousIndex = _index;
      _index = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 840;
    final colors = AppColors.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 220);
    final tabDirection =
        _index == _previousIndex ? 0 : (_index > _previousIndex ? 1 : -1);

    return AuroraBackground(
      child: Scaffold(
        extendBody: true,
        backgroundColor: Colors.transparent,
        body: Row(
          children: [
            if (wide)
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
                  child: GlassPanel(
                    blur: true,
                    radius: 26,
                    tint: colors.sheetFill,
                    padding: EdgeInsets.zero,
                    child: SizedBox(
                      width: scale > 1.4 ? 226 : 196,
                      child: ListView(
                        padding: const EdgeInsets.symmetric(
                          vertical: 20,
                          horizontal: 10,
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 0, 28),
                            child: Text(
                              'DanBudget',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          for (final (i, item) in destinations.indexed)
                            () {
                              final selected = i == _index;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Semantics(
                                  selected: selected,
                                  button: true,
                                  label: item.$1,
                                  onTap: () => _select(i),
                                  excludeSemantics: true,
                                  child: Material(
                                    type: MaterialType.transparency,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () => _select(i),
                                      child: AnimatedContainer(
                                        duration: animDuration,
                                        curve: Curves.easeOutCubic,
                                        constraints: const BoxConstraints(
                                          minHeight: 48,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          gradient:
                                              selected
                                                  ? LinearGradient(
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                    colors: [
                                                      colors.primary.withValues(
                                                        alpha:
                                                            colors.isDark
                                                                ? 0.22
                                                                : 0.16,
                                                      ),
                                                      colors.primary.withValues(
                                                        alpha:
                                                            colors.isDark
                                                                ? 0.10
                                                                : 0.08,
                                                      ),
                                                    ],
                                                  )
                                                  : null,
                                          border: Border.all(
                                            color:
                                                selected
                                                    ? colors.primary.withValues(
                                                      alpha:
                                                          colors.isDark
                                                              ? 0.34
                                                              : 0.26,
                                                    )
                                                    : Colors.transparent,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            AnimatedContainer(
                                              duration: animDuration,
                                              curve: Curves.easeOutCubic,
                                              width: 3,
                                              height: selected ? 18 : 0,
                                              margin: const EdgeInsets.only(
                                                right: 9,
                                              ),
                                              decoration: BoxDecoration(
                                                color: colors.primary,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                            ),
                                            AnimatedScale(
                                              scale:
                                                  selected && !reduceMotion
                                                      ? 1.12
                                                      : 1.0,
                                              duration:
                                                  reduceMotion
                                                      ? Duration.zero
                                                      : (selected
                                                          ? const Duration(
                                                            milliseconds: 260,
                                                          )
                                                          : const Duration(
                                                            milliseconds: 160,
                                                          )),
                                              curve:
                                                  selected
                                                      ? Curves.easeOutBack
                                                      : Curves.easeOutCubic,
                                              child: Icon(
                                                selected ? item.$4 : item.$3,
                                                size: 21,
                                                color:
                                                    selected
                                                        ? colors.primary
                                                        : colors.textSecondary,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: AnimatedDefaultTextStyle(
                                                duration: animDuration,
                                                curve: Curves.easeOutCubic,
                                                style: TextStyle(
                                                  fontFamily:
                                                      Theme.of(context)
                                                          .textTheme
                                                          .bodyMedium
                                                          ?.fontFamily,
                                                  fontSize: 14,
                                                  fontWeight:
                                                      selected
                                                          ? FontWeight.w700
                                                          : FontWeight.w600,
                                                  color:
                                                      selected
                                                          ? colors.primary
                                                          : colors
                                                              .textSecondary,
                                                ),
                                                child: Text(
                                                  item.$1,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }(),
                        ],
                      ),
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
                      _TabTransition(
                        active: _index == 0,
                        direction: tabDirection,
                        child: HomeScreen(onNavigateToTab: _select),
                      ),
                      _TabTransition(
                        active: _index == 1,
                        direction: tabDirection,
                        child: const ExpensesScreen(),
                      ),
                      _TabTransition(
                        active: _index == 2,
                        direction: tabDirection,
                        child: const PlanScreen(),
                      ),
                      _TabTransition(
                        active: _index == 3,
                        direction: tabDirection,
                        child: const CommitmentsScreen(),
                      ),
                      _TabTransition(
                        active: _index == 4,
                        direction: tabDirection,
                        child: const MoreScreen(),
                      ),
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
                : SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: GlassPanel(
                      blur: true,
                      radius: 28,
                      tint: colors.sheetFill,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxWidth / scale < 480;
                          final columns =
                              constraints.maxWidth / scale < 255 ? 3 : 5;
                          final singleRow = columns == destinations.length;

                          Widget buildNavItem(
                            int i,
                            (String, String, IconData, IconData) item, {
                            required bool showPerItemPill,
                          }) {
                            final selected = _index == i;
                            return Semantics(
                              selected: selected,
                              button: true,
                              label: item.$1,
                              onTap: () => _select(i),
                              excludeSemantics: true,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(22),
                                onTap: () => _select(i),
                                child: AnimatedContainer(
                                  duration: animDuration,
                                  curve: Curves.easeOutCubic,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        showPerItemPill && selected
                                            ? colors.primary.withValues(
                                              alpha:
                                                  colors.isDark ? 0.16 : 0.13,
                                            )
                                            : Colors.transparent,
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AnimatedScale(
                                        scale:
                                            selected && !reduceMotion
                                                ? 1.12
                                                : 1.0,
                                        duration:
                                            reduceMotion
                                                ? Duration.zero
                                                : (selected
                                                    ? const Duration(
                                                      milliseconds: 260,
                                                    )
                                                    : const Duration(
                                                      milliseconds: 160,
                                                    )),
                                        curve:
                                            selected
                                                ? Curves.easeOutBack
                                                : Curves.easeOutCubic,
                                        child: Icon(
                                          selected ? item.$4 : item.$3,
                                          size: 22,
                                          color:
                                              selected
                                                  ? colors.primary
                                                  : colors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      AnimatedDefaultTextStyle(
                                        duration: animDuration,
                                        curve: Curves.easeOutCubic,
                                        style: TextStyle(
                                          fontFamily:
                                              Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.fontFamily,
                                          fontSize: 11.5,
                                          fontWeight:
                                              selected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                          color:
                                              selected
                                                  ? colors.primary
                                                  : colors.textSecondary,
                                        ),
                                        child: Text(
                                          compact ? item.$2 : item.$1,
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }

                          if (!singleRow) {
                            return Wrap(
                              alignment: WrapAlignment.center,
                              children: [
                                for (final (i, item) in destinations.indexed)
                                  SizedBox(
                                    width: constraints.maxWidth / columns,
                                    child: buildNavItem(
                                      i,
                                      item,
                                      showPerItemPill: true,
                                    ),
                                  ),
                              ],
                            );
                          }

                          final alignX =
                              -1.0 +
                              (_index / (destinations.length - 1)) * 2.0;

                          return Stack(
                            children: [
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: AnimatedAlign(
                                    alignment: Alignment(alignX, 0),
                                    duration: animDuration,
                                    curve: Curves.easeOutCubic,
                                    child: FractionallySizedBox(
                                      widthFactor: 1 / destinations.length,
                                      heightFactor: 1,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            22,
                                          ),
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              colors.primary.withValues(
                                                alpha:
                                                    colors.isDark ? 0.22 : 0.16,
                                              ),
                                              colors.primary.withValues(
                                                alpha:
                                                    colors.isDark ? 0.11 : 0.08,
                                              ),
                                            ],
                                          ),
                                          border: Border.all(
                                            color: colors.primary.withValues(
                                              alpha:
                                                  colors.isDark ? 0.34 : 0.26,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  for (final (i, item) in destinations.indexed)
                                    Expanded(
                                      child: buildNavItem(
                                        i,
                                        item,
                                        showPerItemPill: false,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
      ),
    );
  }
}

class _TabTransition extends StatefulWidget {
  const _TabTransition({
    required this.active,
    required this.direction,
    required this.child,
  });

  final bool active;
  final int direction;
  final Widget child;

  @override
  State<_TabTransition> createState() => _TabTransitionState();
}

class _TabTransitionState extends State<_TabTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;
  int _enterDirection = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _curved = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    if (widget.active) {
      _controller.value = 1.0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) && widget.active) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(_TabTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (widget.active && !oldWidget.active) {
      _enterDirection = widget.direction.sign;
      if (reduceMotion) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    } else if (!widget.active && oldWidget.active) {
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return TabVisibilityScope(
      isVisible: widget.active,
      child:
          reduceMotion
              ? widget.child
              : AnimatedBuilder(
                animation: _curved,
                child: widget.child,
                builder: (context, child) {
                  final t = _curved.value;
                  final dx = _enterDirection * 0.035 * (1.0 - t);
                  return Opacity(
                    opacity: t,
                    child: FractionalTranslation(
                      translation: Offset(dx, 0),
                      child: Transform.scale(
                        scale: 0.985 + 0.015 * t,
                        child: child,
                      ),
                    ),
                  );
                },
              ),
    );
  }
}
