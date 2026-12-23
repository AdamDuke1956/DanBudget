import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/feedback/sound_fx.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/commitment_labels.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/form_kit.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/ledger.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/surface_card.dart';
import '../../data/local/app_database.dart';
import '../../data/models/cycle_budget.dart';
import '../../data/providers/dashboard_provider.dart';
import '../../data/providers/database_providers.dart';
import '../../domain/engine/commitment_forecast.dart';
import '../../domain/engine/pay_cycle.dart';
import 'widgets/add_commitment_sheet.dart';
import 'widgets/add_spaylater_sheet.dart';
import 'widgets/affordability_simulator_sheet.dart';
import 'widgets/debt_payoff_sheet.dart';
import 'widgets/upcoming_commitments_sheet.dart';

class CommitmentsScreen extends ConsumerStatefulWidget {
  const CommitmentsScreen({super.key});

  @override
  ConsumerState<CommitmentsScreen> createState() => _CommitmentsScreenState();
}

enum _AddCommitmentChoice { spayLater, necessity, loan }

class _CommitmentsScreenState extends ConsumerState<CommitmentsScreen> {
  String _filterTab = 'all'; // 'all', 'necessities', 'spaylater', 'loans'
  bool _isCompactView = false;

  final _busy = <int>{};

  Future<void> _showAddChoice() async {
    final choice = await showGlassSheet<_AddCommitmentChoice>(
      context,
      builder: (context) {
        final colors = AppColors.of(context);
        final text = Theme.of(context).textTheme;
        return GlassSheetScaffold(
          title: 'Add commitment',
          subtitle: 'Pick a payment type',
          leadingIcon: Icons.add_card_rounded,
          children: [
            GlassPanel(
              radius: 20,
              padding: const EdgeInsets.all(16),
              tint: colors.primary.withValues(
                alpha: colors.isDark ? 0.12 : 0.08,
              ),
              borderColor: colors.primary.withValues(alpha: 0.30),
              onTap: () => Navigator.pop(context, _AddCommitmentChoice.spayLater),
              child: Row(
                children: [
                  AppIcons.badge(
                    icon: Icons.shopping_bag_rounded,
                    color: colors.primary,
                    size: 22,
                    containerSize: 44,
                    borderRadius: 14,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('SPayLater purchase', style: text.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          'Shopee billing cycle & instalments',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassPanel(
              radius: 20,
              padding: const EdgeInsets.all(16),
              tint: colors.success.withValues(
                alpha: colors.isDark ? 0.10 : 0.07,
              ),
              borderColor: colors.success.withValues(alpha: 0.28),
              onTap: () => Navigator.pop(context, _AddCommitmentChoice.necessity),
              child: Row(
                children: [
                  AppIcons.badge(
                    icon: Icons.receipt_long_rounded,
                    color: colors.success,
                    size: 22,
                    containerSize: 44,
                    borderRadius: 14,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Monthly necessity or bill',
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'My50 Pass, Internet, Rent — not counted as debt',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassPanel(
              radius: 20,
              padding: const EdgeInsets.all(16),
              onTap: () => Navigator.pop(context, _AddCommitmentChoice.loan),
              child: Row(
                children: [
                  AppIcons.badge(
                    icon: Icons.account_balance_rounded,
                    color: colors.accent,
                    size: 22,
                    containerSize: 44,
                    borderRadius: 14,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Loan or instalment',
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Car loan, PTPTN, credit card, personal loan',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case _AddCommitmentChoice.spayLater:
        await AddSpayLaterSheet.show(context);
      case _AddCommitmentChoice.necessity:
        await AddCommitmentSheet.show(context, initialType: 'bill');
      case _AddCommitmentChoice.loan:
        await AddCommitmentSheet.show(context, initialType: 'other');
    }
  }

  Future<void> _changeFirstPayment(CommitmentsTableData item) async {
    final initial =
        item.firstDue ??
        CommitmentSchedule.firstSpayLaterDue(
          DateTime.now(),
          item.dueDayOfMonth,
        );
    var selected = PayCycle.dayInMonth(
      initial.year,
      initial.month,
      item.dueDayOfMonth,
    );

    final saved = await showGlassSheet<DateTime>(
      context,
      builder: (context) {
        final colors = AppColors.of(context);
        final text = Theme.of(context).textTheme;
        return StatefulBuilder(
          builder: (context, refresh) {
            final preview = CommitmentSchedule.schedule(
              selected,
              item.dueDayOfMonth,
              item.remainingTenureMonths.clamp(1, 60),
            );
            return GlassSheetScaffold(
              title: 'Change first payment',
              subtitle: CommitmentLabels.display(item),
              leadingIcon: Icons.event_repeat_rounded,
              bottom: PressableScale(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, selected),
                  child: const Text('Save'),
                ),
              ),
              children: [
                GlassPanel(
                  radius: 20,
                  padding: const EdgeInsets.all(16),
                  tint: colors.primary.withValues(
                    alpha: colors.isDark ? 0.10 : 0.08,
                  ),
                  borderColor: colors.primary.withValues(alpha: 0.30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'First due date',
                        textAlign: TextAlign.center,
                        style: text.bodySmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      MonthStepper(
                        date: selected,
                        dueDay: item.dueDayOfMonth,
                        onChanged: (d) => refresh(() => selected = d),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Months before this are not reserved from Safe to Spend.',
                        textAlign: TextAlign.center,
                        style: text.bodySmall?.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (preview.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  FormSection(
                    title: 'Updated schedule',
                    children: [
                      SchedulePreview(
                        dates: preview,
                        totalCount: item.remainingTenureMonths,
                      ),
                    ],
                  ),
                ],
              ],
            );
          },
        );
      },
    );

    if (!mounted || saved == null) return;
    await ref
        .read(commitmentRepositoryProvider)
        .setFirstDueDate(item.id, DateTime(saved.year, saved.month, 1));
    SoundFx.play(Sfx.success);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'First payment set to ${DateFormat('d MMM yyyy').format(saved)}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final paused = (ref.watch(commitmentsProvider).value ?? []).where(
      (c) => c.type == 'bill' && !c.isActive,
    );
    final gutter = pageGutter(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: LedgerAction(
        'Add commitment',
        onPressed: _showAddChoice,
      ),
      body: SafeArea(
        bottom: false,
        child: ref
            .watch(dashboardStateProvider)
            .when(
              loading: () => const ListSkeleton(),
              error:
                  (_, __) => LoadFailure(
                    'Couldn’t load commitments.',
                    retry: () => ref.invalidate(dashboardStateProvider),
                  ),
              data: (state) {
                final commitments =
                    state.activeCommitments
                        .where((c) => c.type != 'bill')
                        .toList();
                final bills =
                    state.activeCommitments
                        .where((c) => c.type == 'bill')
                        .toList();
                final spay =
                    commitments
                        .where((c) => c.type.toLowerCase() == 'spaylater')
                        .toList();
                final loans =
                    commitments
                        .where((c) => c.type.toLowerCase() != 'spaylater')
                        .toList();
                final outstanding = Money(
                  commitments.fold<int>(
                    0,
                    (sum, c) => sum + c.remainingAmountSen,
                  ),
                );
                final ratio = state.allocation.dsrRatio;
                final (status, color) =
                    ratio <= .35
                        ? ('Healthy', colors.success)
                        : ratio <= .50
                        ? ('Moderate', colors.warning)
                        : ('Critical', colors.danger);
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    16,
                    gutter,
                    16 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    FadeSlideIn(
                      index: 0,
                      child: const LedgerHeading('Commitments', page: true),
                    ),
                    const SizedBox(height: 6),
                    FadeSlideIn(
                      index: 1,
                      child: GlassSheenOverlay(
                        radius: 24,
                        child: GlassPanel(
                          radius: 24,
                          padding: const EdgeInsets.all(20),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              colors.primary.withValues(
                                alpha: colors.isDark ? 0.14 : 0.10,
                              ),
                              colors.accent.withValues(
                                alpha: colors.isDark ? 0.08 : 0.06,
                              ),
                              colors.glassFill,
                            ],
                          ),
                          borderColor: colors.primary.withValues(alpha: 0.28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('Planned this cycle', style: text.bodySmall),
                              const SizedBox(height: 4),
                              LedgerAmount(
                                state.allocation.totalCommitments.sen,
                                primary: true,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${outstanding.formatted} outstanding',
                                style: text.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FadeSlideIn(
                      index: 2,
                      child: SurfaceCard(
                        child: TweenAnimationBuilder<Color?>(
                          tween: ColorTween(end: color),
                          duration:
                              MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          builder: (context, animatedColor, _) {
                            final toneColor = animatedColor ?? color;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  spacing: 8,
                                  children: [
                                    Text(
                                      'Debt service ratio',
                                      style: text.titleMedium,
                                    ),
                                    AnimatedCountText(
                                      value: ratio * 100,
                                      builder:
                                          (v) =>
                                              '${v.toStringAsFixed(1)}% · $status',
                                      style: text.titleMedium?.copyWith(
                                        color: toneColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(
                                      begin: 0,
                                      end: ratio.clamp(0.0, 1.0),
                                    ),
                                    duration:
                                        MediaQuery.disableAnimationsOf(context)
                                            ? Duration.zero
                                            : const Duration(milliseconds: 350),
                                    curve: Curves.easeOutCubic,
                                    builder:
                                        (_, value, __) =>
                                            LinearProgressIndicator(
                                              value: value,
                                              minHeight: 7,
                                              backgroundColor: colors.outline
                                                  .withValues(alpha: 0.45),
                                              color: toneColor,
                                            ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Of ${state.netSalary.netSalary.formatted} net pay',
                                  style: text.bodySmall,
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FadeSlideIn(
                      index: 3,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed:
                                () => UpcomingCommitmentsSheet.show(
                                  context,
                                  initialFilter: switch (_filterTab) {
                                    'necessities' =>
                                      CommitmentForecastFilter.bills,
                                    'spaylater' =>
                                      CommitmentForecastFilter.spayLater,
                                    'loans' => CommitmentForecastFilter.loans,
                                    _ => CommitmentForecastFilter.all,
                                  },
                                ),
                            icon: const Icon(
                              Icons.calendar_month_outlined,
                              size: 18,
                            ),
                            label: const Text('Upcoming'),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                () => AffordabilitySimulatorSheet.show(context),
                            icon: const Icon(
                              Icons.calculate_outlined,
                              size: 18,
                            ),
                            label: const Text('Simulator'),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                () => DebtPayoffSheet.show(context, commitments),
                            icon: const Icon(Icons.timeline_outlined, size: 18),
                            label: const Text('Payoff plan'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      index: 4,
                      child: LedgerHeading(
                        'Payments',
                        action: TextButton.icon(
                          onPressed: () {
                            SoundFx.play(Sfx.select);
                            setState(() => _isCompactView = !_isCompactView);
                          },
                          icon: AnimatedSwitcher(
                            duration:
                                MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 180),
                            child: Icon(
                              _isCompactView
                                  ? Icons.view_agenda_outlined
                                  : Icons.view_list_outlined,
                              key: ValueKey(_isCompactView),
                              size: 18,
                            ),
                          ),
                          label: AnimatedSwitcher(
                            duration:
                                MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 180),
                            child: Text(
                              _isCompactView ? 'Detailed' : 'Compact',
                              key: ValueKey(_isCompactView),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: LedgerFilters(
                        options: {
                          'all': 'All',
                          'necessities': 'Necessities (${bills.length})',
                          'spaylater': 'SPayLater (${spay.length})',
                          'loans': 'Loans (${loans.length})',
                        },
                        selected: _filterTab,
                        onChanged:
                            (value) => setState(() => _filterTab = value),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration:
                          MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder:
                          (currentChild, previousChildren) => Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              ...previousChildren,
                              if (currentChild != null) currentChild,
                            ],
                          ),
                      transitionBuilder: (child, animation) {
                        if (MediaQuery.disableAnimationsOf(context)) {
                          return child;
                        }
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.025),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: Column(
                        key: ValueKey(_filterTab),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if ((_filterTab == 'all' ||
                                  _filterTab == 'necessities') &&
                              (bills.isNotEmpty || paused.isNotEmpty)) ...[
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(
                                    header: true,
                                    child: Text(
                                      'Monthly necessities',
                                      style: text.titleLarge,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Reserved monthly · Not counted as debt',
                                    style: text.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            for (final c in bills)
                              _payment(c, false, state.budget),
                            for (final c in paused)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: GlassPanel(
                                  radius: 18,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(CommitmentLabels.display(c)),
                                    subtitle: const Text('Paused'),
                                    trailing: TextButton(
                                      onPressed: () {
                                        SoundFx.play(Sfx.select);
                                        ref
                                            .read(commitmentRepositoryProvider)
                                            .setBillActive(c.id, true);
                                      },
                                      child: const Text('Resume'),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                          if (_filterTab == 'necessities' &&
                              bills.isEmpty &&
                              paused.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: GlassPanel(
                                radius: 20,
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  children: [
                                    Text(
                                      'No monthly necessities yet',
                                      style: text.titleMedium,
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Add recurring costs like My50 Pass, internet, or rent without counting them as debt.',
                                      style: text.bodySmall,
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if ((_filterTab == 'all' &&
                                  commitments.isEmpty &&
                                  bills.isEmpty &&
                                  paused.isEmpty) ||
                              (_filterTab == 'loans' && loans.isEmpty) ||
                              (_filterTab == 'spaylater' && spay.isEmpty))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: GlassPanel(
                                radius: 20,
                                padding: const EdgeInsets.all(20),
                                child: Text(
                                  commitments.isEmpty && _filterTab == 'all'
                                      ? 'No active commitments'
                                      : 'No payments in this group',
                                  style: text.bodySmall,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          if ((_filterTab == 'all' ||
                                  _filterTab == 'spaylater') &&
                              spay.isNotEmpty) ...[
                            _spaySummary(spay, state),
                            const SizedBox(height: 10),
                            for (final item in spay)
                              _payment(item, true, state.budget),
                          ],
                          if ((_filterTab == 'all' || _filterTab == 'loans') &&
                              loans.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 4,
                                bottom: 8,
                              ),
                              child: Text(
                                'Loans & instalments',
                                style: text.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            for (final item in loans)
                              _payment(item, false, state.budget),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
      ),
    );
  }

  Widget _spaySummary(
    List<CommitmentsTableData> items,
    DashboardState state,
  ) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final salary = state.netSalary.netSalary;
    final intern = state.employmentType.isIntern;
    final monthly = Money(
      items.fold<int>(0, (sum, c) => sum + c.monthlyPaymentSen),
    );
    final balance = Money(
      items.fold<int>(0, (sum, c) => sum + c.remainingAmountSen),
    );
    final ratio = salary.sen > 0 ? monthly.sen * 100 / salary.sen : 0.0;
    final (status, tone) =
        ratio <= 10
            ? ('Manageable', colors.success)
            : ratio <= 20
            ? ('Moderate', colors.warning)
            : ('High burden', colors.danger);

    final forecast = CommitmentForecast.build(
      now: DateTime.now(),
      cycle: state.cycle,
      budget: state.budget,
      commitments: items,
      filter: CommitmentForecastFilter.spayLater,
      includeCurrentMonth: false,
      horizonMonths: 4,
    );
    final upcomingPreview = forecast.months.take(3).toList();

    return GlassPanel(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      tint: tone.withValues(alpha: colors.isDark ? 0.10 : 0.07),
      borderColor: tone.withValues(alpha: 0.28),
      onTap:
          () => UpcomingCommitmentsSheet.show(
            context,
            initialFilter: CommitmentForecastFilter.spayLater,
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('SPayLater', style: text.titleMedium),
                    _metricPill(context, status, tone),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${monthly.formatted}/mo',
                style: text.titleMedium?.copyWith(
                  color: tone,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _metricPill(
                context,
                '${ratio.toStringAsFixed(1)}% of ${intern ? "allowance" : "pay"}',
                colors.textSecondary,
                filled: false,
              ),
              _metricPill(
                context,
                '${balance.formatted} left',
                colors.accent,
              ),
            ],
          ),
          if (upcomingPreview.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final m in upcomingPreview)
                        _metricPill(
                          context,
                          '${DateFormat('MMM').format(m.month)} ${Money(m.totalRemainingDueSen).formatted}',
                          m.totalRemainingDueSen == 0
                              ? colors.success
                              : colors.textPrimary,
                          filled: false,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: colors.textSecondary,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _metricPill(
    BuildContext context,
    String label,
    Color color, {
    bool filled = true,
    IconData? icon,
    VoidCallback? onTap,
  }) {
    final colors = AppColors.of(context);
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color:
            filled
                ? color.withValues(alpha: colors.isDark ? 0.16 : 0.10)
                : colors.glassFill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: filled ? color.withValues(alpha: 0.30) : colors.glassBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return pill;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: pill,
    );
  }

  Widget _payment(CommitmentsTableData item, bool spay, CycleBudget budget) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bill = item.type == 'bill';
    final dues = budget.due.where((d) => d.item.id == item.id).toList();
    final first = item.firstDue;
    final upcoming = first != null && !first.isBefore(budget.cycle.end);
    final displayTitle = CommitmentLabels.display(item);
    final parsedSpay = spay ? SpayLaterTitle.parse(item.title) : null;
    final iconData =
        parsedSpay?.tag != null
            ? AppIcons.getSpayLaterTagIcon(parsedSpay!.tag!)
            : AppIcons.getCommitmentIcon(item.type);
    final badgeColor = spay ? colors.accent : colors.primary;

    final actions = [
      if (!bill) 'Settle early',
      if (dues.any((d) => d.left > 0)) 'Record payment',
      if (bill) 'Pause',
    ];
    final busy = _busy.contains(item.id);
    final progress =
        item.totalAmountSen > 0
            ? (1 - item.remainingAmountSen / item.totalAmountSen).clamp(
              0.0,
              1.0,
            )
            : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassPanel(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: AppIcons.badge(
                    icon: iconData,
                    color: badgeColor,
                    size: 18,
                    containerSize: 38,
                    borderRadius: 12,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Text(
                                displayTitle,
                                style: text.titleMedium,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${Money(item.monthlyPaymentSen).formatted}/mo',
                              style: text.titleMedium?.copyWith(
                                color: colors.textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (upcoming && !bill)
                              _metricPill(
                                context,
                                'Starts ${DateFormat('d MMM y').format(first)}',
                                colors.primary,
                                icon: Icons.edit_calendar_rounded,
                                onTap:
                                    busy
                                        ? null
                                        : () => _changeFirstPayment(item),
                              )
                            else if (dues.isEmpty)
                              _metricPill(
                                context,
                                'None due this cycle',
                                colors.textSecondary,
                                filled: false,
                              )
                            else
                              for (final d in dues)
                                _metricPill(
                                  context,
                                  '${d.status} · ${d.date.isBefore(budget.cycle.start) ? "Carried" : DateFormat('d MMM').format(d.date)}${d.left > 0 ? " · ${Money(d.left).formatted}" : ""}',
                                  d.left == 0
                                      ? colors.success
                                      : d.date.isBefore(budget.cycle.start)
                                      ? colors.warning
                                      : colors.accent,
                                ),
                            if (!bill) ...[
                              _metricPill(
                                context,
                                '${Money(item.remainingAmountSen).formatted} left',
                                colors.textSecondary,
                                filled: false,
                              ),
                              _metricPill(
                                context,
                                '${item.remainingTenureMonths}m left',
                                colors.textSecondary,
                                filled: false,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  enabled: !busy,
                  tooltip: 'Payment actions',
                  onSelected: (action) {
                    if (action == 'Edit') {
                      spay
                          ? AddSpayLaterSheet.edit(context, item)
                          : AddCommitmentSheet.edit(context, item);
                    } else if (action == 'Move to necessities') {
                      _moveToNecessities(item);
                    } else if (action == 'Change first payment') {
                      _changeFirstPayment(item);
                    } else {
                      _confirm(item, action);
                    }
                  },
                  itemBuilder:
                      (_) => [
                        for (final action in [
                          'Edit',
                          if (!bill && !spay) 'Move to necessities',
                          if (!bill) 'Change first payment',
                          if (_isCompactView) ...actions,
                          if (!bill) 'Delete',
                        ])
                          PopupMenuItem(value: action, child: Text(action)),
                      ],
                ),
              ],
            ),
            AnimatedDisclosure(
              expanded: !_isCompactView,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!bill && item.totalAmountSen > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, right: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: progress),
                          duration:
                              reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                          builder:
                              (_, value, __) => LinearProgressIndicator(
                                value: value,
                                minHeight: 5,
                                backgroundColor: colors.outline.withValues(
                                  alpha: 0.45,
                                ),
                                color: badgeColor,
                              ),
                        ),
                      ),
                    ),
                  if (actions.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 4,
                        children: [
                          for (final a in actions)
                            TextButton(
                              onPressed: busy ? null : () => _confirm(item, a),
                              child: Text(a),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _moveToNecessities(CommitmentsTableData item) async {
    if (_busy.contains(item.id)) return;
    final displayTitle = CommitmentLabels.display(item);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            scrollable: true,
            title: Text('Move $displayTitle to necessities?'),
            content: const Text(
              'Removes the loan balance and 12-month tenure from debt totals while keeping past payments and reserving the monthly amount each cycle.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Move'),
              ),
            ],
          ),
    );
    if (!mounted || confirmed != true || _busy.contains(item.id)) return;
    setState(() => _busy.add(item.id));
    try {
      await ref
          .read(commitmentRepositoryProvider)
          .convertToRecurringNecessity(item.id);
      SoundFx.play(Sfx.success);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Moved $displayTitle to monthly necessities'),
          ),
        );
      }
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t update the commitment. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
    }
  }

  Future<void> _confirm(CommitmentsTableData item, String action) async {
    if (_busy.contains(item.id)) return;
    final state = ref.read(dashboardStateProvider).requireValue;
    final accounts = state.accounts.where((a) => a.isLiquidOnHand).toList();
    int? accountId =
        accounts.where((a) => a.isDefault).firstOrNull?.id ??
        accounts.firstOrNull?.id;
    final settling = action == 'Settle early';
    final paying = settling || action == 'Record payment';
    final due =
        state.budget.due
            .where((d) => d.item.id == item.id && d.left > 0)
            .firstOrNull;
    final limit = settling ? item.remainingAmountSen : due?.left ?? 0;
    var amount = limit;
    final extra = limit - state.budget.outstanding(item.id);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, refresh) => AlertDialog(
                  scrollable: true,
                  title: Text(CommitmentLabels.display(item)),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!paying)
                        Text(
                          action == 'Pause'
                              ? 'Pause this bill until you resume it?'
                              : 'Remove from your plan? Past payments will be kept.',
                        ),
                      if (paying && accounts.isEmpty)
                        const Text(
                          'Add an available cash account on Home first.',
                        ),
                      if (paying && accounts.isNotEmpty) ...[
                        if (settling)
                          Text(
                            'Pay ${Money(limit).formatted} in full. ${Money(extra).formatted} comes from flexible spending.',
                          ),
                        if (!settling && due != null)
                          Text(
                            '${due.date.isBefore(state.cycle.start) ? 'Carried forward' : 'Due ${DateFormat('d MMM').format(due.date)}'} · ${Money(limit).formatted} remaining',
                          ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          isExpanded: true,
                          value: accountId,
                          decoration: const InputDecoration(
                            labelText: 'Paid from',
                          ),
                          items: [
                            for (final a in accounts)
                              DropdownMenuItem(
                                value: a.id,
                                child: Text(
                                  a.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => refresh(() => accountId = v),
                        ),
                        if (!settling) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            initialValue: (amount / 100).toStringAsFixed(2),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Amount (RM)',
                              errorText:
                                  amount <= 0 || amount > limit
                                      ? 'Enter up to ${Money(limit).formatted}'
                                      : null,
                            ),
                            onChanged:
                                (v) => refresh(
                                  () => amount = Money.tryParse(v)?.sen ?? 0,
                                ),
                          ),
                        ],
                        if (accountId != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Balance after payment · ${Money(accounts.firstWhere((a) => a.id == accountId).balanceSen - amount).formatted}',
                          ),
                        ],
                      ],
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed:
                          paying &&
                                  (amount <= 0 ||
                                      amount > limit ||
                                      accountId == null)
                              ? null
                              : () => Navigator.pop(context, true),
                      child: Text(action),
                    ),
                  ],
                ),
          ),
    );
    if (!mounted || confirmed != true || _busy.contains(item.id)) return;
    setState(() => _busy.add(item.id));
    final repo = ref.read(commitmentRepositoryProvider);
    try {
      if (paying) {
        await repo.recordPayment(
          commitmentId: item.id,
          accountId: accountId!,
          paymentAmountSen: amount,
          date: DateTime.now(),
          settle: settling,
        );
        SoundFx.play(Sfx.success);
      } else if (action == 'Pause') {
        await repo.setBillActive(item.id, false);
        SoundFx.play(Sfx.select);
      } else {
        await repo.deleteCommitment(item.id);
        SoundFx.play(Sfx.delete);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              paying
                  ? 'Payment recorded'
                  : action == 'Pause'
                  ? 'Bill paused'
                  : 'Commitment removed',
            ),
          ),
        );
      }
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t update the commitment. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
    }
  }
}
