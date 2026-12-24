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
    final textSize = ref.watch(textSizeProvider);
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
      builder: (context, child) {
        if (child == null || textSize == AppTextSize.standard) {
          return child ?? const SizedBox.shrink();
        }
        final media = MediaQuery.of(context);
        final combinedScale =
            (media.textScaler.scale(16) / 16) * textSize.scaleFactor;
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(combinedScale.clamp(0.85, 2.5)),
          ),
          child: child,
        );
      },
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
              : const Duration(milliseconds: 260),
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
      duration: const Duration(milliseconds: 1500),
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
      radius: 28,
      padding: const EdgeInsets.all(24),
      borderColor: colors.primary.withValues(alpha: 0.45),
      tint: colors.surface,
      child: Icon(
        Icons.account_balance_wallet_rounded,
        size: 40,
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
                                    opacity: (0.14 + 0.22 * t).clamp(0.0, 1.0),
                                    child: Transform.scale(
                                      scale: 0.94 + 0.16 * t,
                                      child: Container(
                                        width: 104,
                                        height: 104,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            34,
                                          ),
                                          border: Border.all(
                                            color: colors.primary.withValues(
                                              alpha: 0.5,
                                            ),
                                            width: 2,
                                          ),
                                          color: colors.primary.withValues(
                                            alpha: 0.12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Transform.scale(
                                    scale: 0.98 + 0.03 * t,
                                    child: child,
                                  ),
                                ],
                              );
                            },
                          ),
                ),
                const SizedBox(height: 20),
                Text(
                  'DanBudget',
                  style: text.headlineSmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Simple, clear daily budgeting',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// High-contrast, senior-friendly navigation shell with large tactile tabs
/// and smooth directional transitions.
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
    ('More', 'More', Icons.tune_outlined, Icons.tune_rounded),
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
        reduceMotion ? Duration.zero : const Duration(milliseconds: 240);
    final tabDirection =
        _index == _previousIndex ? 0 : (_index > _previousIndex ? 1 : -1);

    return AuroraBackground(
      child: Scaffold(
        extendBody: false,
        backgroundColor: Colors.transparent,
        body: Row(
          children: [
            if (wide)
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
                  child: GlassPanel(
                    radius: 26,
                    tint: colors.sheetFill,
                    borderColor: colors.outline,
                    padding: EdgeInsets.zero,
                    child: SizedBox(
                      width: scale > 1.4 ? 248 : 216,
                      child: ListView(
                        padding: const EdgeInsets.symmetric(
                          vertical: 20,
                          horizontal: 12,
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 6, 8, 24),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: colors.primary,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.account_balance_wallet_rounded,
                                    size: 20,
                                    color: colors.onPrimary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'DanBudget',
                                    style:
                                        Theme.of(context).textTheme.titleLarge,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (final (i, item) in destinations.indexed)
                            () {
                              final selected = i == _index;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Semantics(
                                  selected: selected,
                                  button: true,
                                  label: item.$1,
                                  onTap: () => _select(i),
                                  excludeSemantics: true,
                                  child: PressableScale(
                                    scale: 0.97,
                                    child: Material(
                                      type: MaterialType.transparency,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(18),
                                        onTap: () => _select(i),
                                        child: AnimatedContainer(
                                          duration: animDuration,
                                          curve: Curves.easeOutCubic,
                                          constraints: const BoxConstraints(
                                            minHeight: 54,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 12,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                            color:
                                                selected
                                                    ? colors.primary
                                                    : Colors.transparent,
                                            border: Border.all(
                                              color:
                                                  selected
                                                      ? colors.primary
                                                      : Colors.transparent,
                                              width: 1.5,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              AnimatedScale(
                                                scale:
                                                    selected && !reduceMotion
                                                        ? 1.10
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
                                                  size: 24,
                                                  color:
                                                      selected
                                                          ? colors.onPrimary
                                                          : colors
                                                              .textSecondary,
                                                ),
                                              ),
                                              const SizedBox(width: 14),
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
                                                    fontSize: 15.5,
                                                    fontWeight:
                                                        selected
                                                            ? FontWeight.w700
                                                            : FontWeight.w600,
                                                    color:
                                                        selected
                                                            ? colors.onPrimary
                                                            : colors
                                                                .textPrimary,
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
                : Container(
                  decoration: BoxDecoration(
                    color: colors.sheetFill,
                    border: Border(
                      top: BorderSide(color: colors.outline, width: 1.4),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: colors.isDark ? 0.30 : 0.07,
                        ),
                        blurRadius: 16,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxWidth / scale < 480;
                          final columns =
                              constraints.maxWidth / scale < 260 ? 3 : 5;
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
                                borderRadius: BorderRadius.circular(18),
                                onTap: () => _select(i),
                                child: AnimatedContainer(
                                  duration: animDuration,
                                  curve: Curves.easeOutCubic,
                                  constraints: const BoxConstraints(
                                    minHeight: 56,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        showPerItemPill && selected
                                            ? colors.primary
                                            : Colors.transparent,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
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
                                          size: 24,
                                          color:
                                              selected
                                                  ? (showPerItemPill
                                                      ? colors.onPrimary
                                                      : colors.primary)
                                                  : colors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      AnimatedDefaultTextStyle(
                                        duration: animDuration,
                                        curve: Curves.easeOutCubic,
                                        style: TextStyle(
                                          fontFamily:
                                              Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.fontFamily,
                                          fontSize: 12.5,
                                          fontWeight:
                                              selected
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                          color:
                                              selected
                                                  ? (showPerItemPill
                                                      ? colors.onPrimary
                                                      : colors.primary)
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
                              runSpacing: 4,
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
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          color: colors.primary.withValues(
                                            alpha: colors.isDark ? 0.22 : 0.13,
                                          ),
                                          border: Border.all(
                                            color: colors.primary.withValues(
                                              alpha:
                                                  colors.isDark ? 0.55 : 0.45,
                                            ),
                                            width: 1.5,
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
      duration: const Duration(milliseconds: 260),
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
                  final dx = _enterDirection * 0.03 * (1.0 - t);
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
