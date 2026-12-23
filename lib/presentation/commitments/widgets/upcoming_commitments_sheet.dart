import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/commitment_labels.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../data/providers/database_providers.dart';
import '../../../domain/engine/commitment_forecast.dart';

class UpcomingCommitmentsSheet extends ConsumerStatefulWidget {
  const UpcomingCommitmentsSheet({
    super.key,
    this.initialFilter = CommitmentForecastFilter.all,
    this.referenceDate,
  });

  final CommitmentForecastFilter initialFilter;
  final DateTime? referenceDate;

  static Future<void> show(
    BuildContext context, {
    CommitmentForecastFilter initialFilter = CommitmentForecastFilter.all,
    DateTime? referenceDate,
  }) {
    return showGlassSheet<void>(
      context,
      builder:
          (_) => UpcomingCommitmentsSheet(
            initialFilter: initialFilter,
            referenceDate: referenceDate,
          ),
    );
  }

  @override
  ConsumerState<UpcomingCommitmentsSheet> createState() =>
      _UpcomingCommitmentsSheetState();
}

class _UpcomingCommitmentsSheetState
    extends ConsumerState<UpcomingCommitmentsSheet> {
  late CommitmentForecastFilter _filter;
  DateTime? _focusedMonth;
  final Set<DateTime> _toggledMonths = {};
  int? _horizonOverride;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
  }

  String _filterNoun(CommitmentForecastFilter filter) => switch (filter) {
    CommitmentForecastFilter.all => 'commitments',
    CommitmentForecastFilter.spayLater => 'SPayLater',
    CommitmentForecastFilter.loans => 'loans',
    CommitmentForecastFilter.bills => 'bills',
  };

  String _compactMoney(int sen) {
    if (sen <= 0) return 'RM 0';
    final rm = sen / 100.0;
    if (rm >= 10000) {
      return '${(rm / 1000).toStringAsFixed(0)}k';
    }
    if (rm >= 1000) {
      final k = rm / 1000;
      return '${k.toStringAsFixed(k == k.truncateToDouble() ? 0 : 1)}k';
    }
    return rm == rm.truncateToDouble()
        ? rm.toStringAsFixed(0)
        : rm.toStringAsFixed(0);
  }

  bool _isMonthExpanded(
    MonthlyCommitmentForecast month,
    int index,
    int firstNonEmptyIndex,
  ) {
    if (_focusedMonth != null && month.month == _focusedMonth) return true;
    final defaultExpanded =
        month.payments.isNotEmpty &&
        index >= firstNonEmptyIndex &&
        index < firstNonEmptyIndex + 3;
    return _toggledMonths.contains(month.month)
        ? !defaultExpanded
        : defaultExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final dashAsync = ref.watch(dashboardStateProvider);
    final allCommitmentsAsync = ref.watch(commitmentsProvider);

    return dashAsync.when(
      loading:
          () => const GlassSheetScaffold(
            title: 'Upcoming commitments',
            leadingIcon: Icons.calendar_month_rounded,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
      error:
          (_, __) => GlassSheetScaffold(
            title: 'Upcoming commitments',
            leadingIcon: Icons.calendar_month_rounded,
            children: [
              LoadFailure(
                'Couldn’t load your commitment forecast.',
                retry: () => ref.invalidate(dashboardStateProvider),
              ),
            ],
          ),
      data: (dash) {
        final now = widget.referenceDate ?? DateTime.now();
        final currentMonth = DateTime(now.year, now.month, 1);
        final nextMonthDate = DateTime(now.year, now.month + 1, 1);
        final allCommitments =
            allCommitmentsAsync.value ?? dash.activeCommitments;

        final result = CommitmentForecast.build(
          now: now,
          cycle: dash.cycle,
          budget: dash.budget,
          commitments: allCommitments,
          filter: _filter,
          horizonMonths: _horizonOverride,
          includeCurrentMonth: true,
        );

        final nextMonthSummary =
            result.months
                .where((m) => m.month == nextMonthDate)
                .firstOrNull;
        final currentMonthSummary =
            result.months.where((m) => m.month == currentMonth).firstOrNull;

        final activeFocused =
            _focusedMonth != null &&
                    result.months.any((m) => m.month == _focusedMonth)
                ? _focusedMonth
                : null;

        final visibleMonths =
            activeFocused == null
                ? result.months
                : result.months
                    .where((m) => m.month == activeFocused)
                    .toList();

        final firstNonEmptyIdx = result.months.indexWhere(
          (m) => m.payments.isNotEmpty,
        );
        final maxMonthlyDue = result.months.fold<int>(
          0,
          (acc, m) => math.max(acc, m.totalRemainingDueSen),
        );

        final subtitle = switch (_filter) {
          CommitmentForecastFilter.spayLater =>
            'See how much SPayLater you owe in each upcoming month',
          CommitmentForecastFilter.loans =>
            'Monthly instalment outlook for active loans',
          CommitmentForecastFilter.bills =>
            'Recurring monthly bills across upcoming months',
          CommitmentForecastFilter.all =>
            'SPayLater, loans, and bills scheduled over the next months',
        };

        return GlassSheetScaffold(
          title: 'Upcoming commitments',
          subtitle: subtitle,
          leadingIcon: Icons.calendar_month_rounded,
          children: [
            LedgerFilters<CommitmentForecastFilter>(
              options: const {
                CommitmentForecastFilter.all: 'All',
                CommitmentForecastFilter.spayLater: 'SPayLater',
                CommitmentForecastFilter.loans: 'Loans',
                CommitmentForecastFilter.bills: 'Bills',
              },
              selected: _filter,
              onChanged: (next) {
                setState(() {
                  _filter = next;
                  _focusedMonth = null;
                  _toggledMonths.clear();
                });
              },
            ),
            const SizedBox(height: 14),
            _buildHeroSummary(
              context,
              result: result,
              currentMonthSummary: currentMonthSummary,
              nextMonthSummary: nextMonthSummary,
              now: now,
            ),
            const SizedBox(height: 14),
            if (result.months.isNotEmpty && maxMonthlyDue > 0) ...[
              _buildTimelineChart(
                context,
                months: result.months,
                maxMonthlyDue: maxMonthlyDue,
                activeFocused: activeFocused,
                currentMonth: currentMonth,
              ),
              const SizedBox(height: 14),
            ],
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Text(
                  activeFocused != null
                      ? DateFormat('MMMM yyyy').format(activeFocused)
                      : 'Month-by-month breakdown',
                  style: text.titleMedium,
                ),
                if (activeFocused != null)
                  TextButton(
                    onPressed: () {
                      SoundFx.play(Sfx.select);
                      setState(() => _focusedMonth = null);
                    },
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Show all months'),
                  )
                else
                  _buildHorizonSelector(context, result.months.length),
              ],
            ),
            const SizedBox(height: 8),
            if (result.totalRemainingFiniteBalanceSen == 0 &&
                (_filter != CommitmentForecastFilter.bills &&
                    (_filter != CommitmentForecastFilter.all ||
                        result.monthlyRecurringBillsSen == 0)) &&
                result.months.every((m) => m.payments.isEmpty))
              GlassPanel(
                radius: 20,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 24,
                ),
                child: Column(
                  children: [
                    AppIcons.badge(
                      icon: Icons.check_circle_outline_rounded,
                      color: colors.success,
                      size: 24,
                      containerSize: 48,
                      borderRadius: 16,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No upcoming ${_filterNoun(_filter)}',
                      style: text.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _filter == CommitmentForecastFilter.spayLater
                          ? 'You have RM 0.00 in active SPayLater instalments.'
                          : 'Nothing scheduled in this category.',
                      style: text.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              for (final month in visibleMonths) ...[
                () {
                  final fullIndex = result.months.indexOf(month);
                  final prevMonth =
                      fullIndex > 0 ? result.months[fullIndex - 1] : null;
                  final expanded = _isMonthExpanded(
                    month,
                    fullIndex,
                    firstNonEmptyIdx < 0 ? 0 : firstNonEmptyIdx,
                  );
                  return _buildMonthCard(
                    context,
                    month: month,
                    prevMonth: prevMonth,
                    isCurrentMonth: month.month == currentMonth,
                    isFocused: activeFocused == month.month,
                    expanded: expanded,
                    showRemainingFinite:
                        _filter != CommitmentForecastFilter.bills &&
                        result.totalRemainingFiniteBalanceSen > 0,
                  );
                }(),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }

  Widget _buildHorizonSelector(BuildContext context, int activeMonths) {
    final colors = AppColors.of(context);
    final options = <(int?, String)>[
      (null, 'Auto'),
      (6, '6m'),
      (12, '12m'),
      (24, '24m'),
    ];
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final (value, label) in options)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              if (_horizonOverride == value) return;
              SoundFx.play(Sfx.select);
              setState(() => _horizonOverride = value);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color:
                    _horizonOverride == value
                        ? colors.primary.withValues(alpha: 0.16)
                        : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      _horizonOverride == value
                          ? colors.primary.withValues(alpha: 0.45)
                          : colors.glassBorder,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight:
                      _horizonOverride == value
                          ? FontWeight.w700
                          : FontWeight.w500,
                  color:
                      _horizonOverride == value
                          ? colors.primary
                          : colors.textSecondary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildHeroSummary(
    BuildContext context, {
    required CommitmentForecastResult result,
    required MonthlyCommitmentForecast? currentMonthSummary,
    required MonthlyCommitmentForecast? nextMonthSummary,
    required DateTime now,
  }) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final isBillsOnly = _filter == CommitmentForecastFilter.bills;
    final heroAmountSen =
        isBillsOnly
            ? result.monthlyRecurringBillsSen
            : result.totalRemainingFiniteBalanceSen;

    final heroEyebrow = switch (_filter) {
      CommitmentForecastFilter.spayLater =>
        'SPayLater left (${result.activeSpayLaterCount} ${result.activeSpayLaterCount == 1 ? 'item' : 'items'})',
      CommitmentForecastFilter.loans =>
        'Loans remaining (${result.activeFiniteCount} ${result.activeFiniteCount == 1 ? 'item' : 'items'})',
      CommitmentForecastFilter.bills => 'Recurring bills per month',
      CommitmentForecastFilter.all =>
        'Total finite commitments left',
    };

    final nextMonthLabel = DateFormat(
      'MMM',
    ).format(DateTime(now.year, now.month + 1, 1));

    final remainingMonthsWithDue =
        result.months.where((m) => m.totalRemainingDueSen > 0).length;

    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.all(18),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.primary.withValues(alpha: colors.isDark ? 0.14 : 0.10),
          colors.accent.withValues(alpha: colors.isDark ? 0.09 : 0.06),
          colors.glassFill,
        ],
      ),
      borderColor: colors.primary.withValues(alpha: 0.28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(heroEyebrow, style: text.bodySmall),
          const SizedBox(height: 4),
          LedgerAmount(heroAmountSen, primary: true),
          if (!isBillsOnly && result.clearMonth != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.event_available_rounded,
                  size: 15,
                  color: colors.success,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${_filter == CommitmentForecastFilter.spayLater ? 'SPayLater' : 'Finite debts'} clear in ${DateFormat('MMM yyyy').format(result.clearMonth!)} · $remainingMonthsWithDue ${remainingMonthsWithDue == 1 ? 'month' : 'months'} of payments',
                    style: text.bodySmall?.copyWith(
                      color: colors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_filter == CommitmentForecastFilter.all &&
              result.spayLaterRemainingBalanceSen > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Includes ${Money(result.spayLaterRemainingBalanceSen).formatted} SPayLater${result.monthlyRecurringBillsSen > 0 ? ' · +${Money(result.monthlyRecurringBillsSen).formatted}/mo recurring bills' : ''}',
              style: text.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (currentMonthSummary != null)
                _statPill(
                  context,
                  label: 'Rest of ${DateFormat('MMM').format(now)}',
                  value:
                      Money(currentMonthSummary.totalRemainingDueSen).formatted,
                  tone:
                      currentMonthSummary.totalRemainingDueSen > 0
                          ? colors.primary
                          : colors.success,
                ),
              if (nextMonthSummary != null)
                _statPill(
                  context,
                  label: '$nextMonthLabel due',
                  value: Money(nextMonthSummary.totalRemainingDueSen).formatted,
                  tone: colors.accent,
                ),
              if (result.peakMonth != null)
                _statPill(
                  context,
                  label:
                      'Peak (${DateFormat('MMM').format(result.peakMonth!.month)})',
                  value:
                      Money(result.peakMonth!.totalRemainingDueSen).formatted,
                  tone: colors.warning,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statPill(
    BuildContext context, {
    required String label,
    required String value,
    required Color tone,
  }) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: colors.isDark ? 0.13 : 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: colors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            style: AppTypography.moneyAmount(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineChart(
    BuildContext context, {
    required List<MonthlyCommitmentForecast> months,
    required int maxMonthlyDue,
    required DateTime? activeFocused,
    required DateTime currentMonth,
  }) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 240);

    return GlassPanel(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'Monthly payment curve',
                style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                'Tap a month to inspect',
                style: text.bodySmall?.copyWith(fontSize: 11.5),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (idx, m) in months.indexed) ...[
                  () {
                    final selected = activeFocused == m.month;
                    final ratio =
                        maxMonthlyDue > 0
                            ? (m.totalRemainingDueSen / maxMonthlyDue).clamp(
                              0.0,
                              1.0,
                            )
                            : 0.0;
                    final isClear =
                        m.totalRemainingDueSen == 0 &&
                        m.remainingFiniteBalanceAfterMonthSen == 0;
                    final showYear =
                        idx == 0 || m.month.month == 1;
                    final monthLabel =
                        showYear
                            ? DateFormat("MMM ''yy").format(m.month)
                            : DateFormat('MMM').format(m.month);

                    return Semantics(
                      button: true,
                      selected: selected,
                      label:
                          '${DateFormat('MMMM yyyy').format(m.month)}, ${Money(m.totalRemainingDueSen).formatted} due',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          SoundFx.play(Sfx.select);
                          setState(() {
                            _focusedMonth =
                                _focusedMonth == m.month ? null : m.month;
                          });
                        },
                        child: AnimatedContainer(
                          duration: animDuration,
                          width: 60,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color:
                                selected
                                    ? colors.primary.withValues(alpha: 0.16)
                                    : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                                  selected
                                      ? colors.primary.withValues(alpha: 0.55)
                                      : Colors.transparent,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  isClear
                                      ? 'Clear'
                                      : _compactMoney(m.totalRemainingDueSen),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight:
                                        selected || m.month == currentMonth
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                    color:
                                        isClear
                                            ? colors.success
                                            : selected
                                            ? colors.primary
                                            : colors.textSecondary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                height: 64,
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: AnimatedContainer(
                                    duration: animDuration,
                                    curve: Curves.easeOutCubic,
                                    width: 24,
                                    height:
                                        m.totalRemainingDueSen == 0
                                            ? 6
                                            : (10 + (ratio * 54)).clamp(
                                              10.0,
                                              64.0,
                                            ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      color:
                                          isClear
                                              ? colors.success.withValues(
                                                alpha: 0.55,
                                              )
                                              : selected
                                              ? colors.primary
                                              : m.finishingCount > 0
                                              ? colors.accent.withValues(
                                                alpha: 0.78,
                                              )
                                              : colors.primary.withValues(
                                                alpha:
                                                    colors.isDark ? 0.55 : 0.48,
                                              ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                monthLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight:
                                      selected || m.month == currentMonth
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                  color:
                                      selected
                                          ? colors.primary
                                          : colors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }(),
                  if (idx < months.length - 1) const SizedBox(width: 4),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthCard(
    BuildContext context, {
    required MonthlyCommitmentForecast month,
    required MonthlyCommitmentForecast? prevMonth,
    required bool isCurrentMonth,
    required bool isFocused,
    required bool expanded,
    required bool showRemainingFinite,
  }) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 220);

    final deltaSen =
        prevMonth != null && !isCurrentMonth
            ? month.totalRemainingDueSen - prevMonth.totalRemainingDueSen
            : 0;

    final unpaidCount =
        month.payments.where((p) => p.remainingAmountSen > 0).length;
    final paidCount = month.payments.where((p) => p.isPaid).length;

    final statusSummary = () {
      if (month.payments.isEmpty) {
        return showRemainingFinite &&
                month.remainingFiniteBalanceAfterMonthSen == 0
            ? 'All paid off'
            : 'No payments due';
      }
      final parts = <String>[];
      if (unpaidCount > 0) {
        parts.add('$unpaidCount due');
      }
      if (paidCount > 0) {
        parts.add('$paidCount paid');
      }
      if (month.finishingCount > 0) {
        parts.add(
          '${month.finishingCount} ${month.finishingCount == 1 ? 'finishes' : 'finish'}',
        );
      }
      return parts.join(' · ');
    }();

    final finiteLabel =
        _filter == CommitmentForecastFilter.spayLater
            ? 'SPayLater'
            : _filter == CommitmentForecastFilter.loans
            ? 'loans'
            : 'finite debt';

    return GlassPanel(
      radius: 20,
      padding: EdgeInsets.zero,
      borderColor:
          isFocused
              ? colors.primary.withValues(alpha: 0.55)
              : month.totalRemainingDueSen == 0 && showRemainingFinite
              ? colors.success.withValues(alpha: 0.30)
              : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap:
                month.payments.isEmpty
                    ? null
                    : () {
                      SoundFx.play(Sfx.select);
                      setState(() {
                        if (!_toggledMonths.add(month.month)) {
                          _toggledMonths.remove(month.month);
                        }
                      });
                    },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  DateFormat('MMMM yyyy').format(month.month),
                                  style: text.titleMedium,
                                ),
                                if (isCurrentMonth)
                                  _tagPill(
                                    'This month',
                                    colors.primary,
                                    colors,
                                  ),
                                if (month.finishingCount > 0)
                                  _tagPill(
                                    '${month.finishingCount} final',
                                    colors.success,
                                    colors,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(statusSummary, style: text.bodySmall),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            Money(month.totalRemainingDueSen).formatted,
                            style: AppTypography.moneyAmount(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color:
                                  month.totalRemainingDueSen == 0
                                      ? colors.success
                                      : colors.textPrimary,
                            ),
                          ),
                          if (deltaSen != 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              '${deltaSen < 0 ? '−' : '+'}${Money(deltaSen.abs()).formatted}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color:
                                    deltaSen < 0
                                        ? colors.success
                                        : colors.warning,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (month.payments.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        AnimatedRotation(
                          turns: expanded ? 0.5 : 0.0,
                          duration: animDuration,
                          child: Icon(
                            Icons.expand_more_rounded,
                            size: 20,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (_filter == CommitmentForecastFilter.all &&
                      month.totalRemainingDueSen > 0 &&
                      [
                        month.spayLaterRemainingDueSen,
                        month.loansRemainingDueSen,
                        month.billsRemainingDueSen,
                      ].where((v) => v > 0).length >
                          1) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (month.spayLaterRemainingDueSen > 0)
                          _tagPill(
                            'SPayLater ${Money(month.spayLaterRemainingDueSen).formatted}',
                            colors.accent,
                            colors,
                          ),
                        if (month.loansRemainingDueSen > 0)
                          _tagPill(
                            'Loans ${Money(month.loansRemainingDueSen).formatted}',
                            colors.primary,
                            colors,
                          ),
                        if (month.billsRemainingDueSen > 0)
                          _tagPill(
                            'Bills ${Money(month.billsRemainingDueSen).formatted}',
                            colors.wants,
                            colors,
                          ),
                      ],
                    ),
                  ],
                  if (showRemainingFinite) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          month.remainingFiniteBalanceAfterMonthSen == 0
                              ? Icons.verified_rounded
                              : Icons.trending_down_rounded,
                          size: 14,
                          color:
                              month.remainingFiniteBalanceAfterMonthSen == 0
                                  ? colors.success
                                  : colors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            month.remainingFiniteBalanceAfterMonthSen == 0
                                ? (month.totalRemainingDueSen > 0
                                    ? 'All $finiteLabel paid off after ${DateFormat('MMM').format(month.month)}'
                                    : 'RM 0.00 $finiteLabel remaining')
                                : '${Money(month.remainingFiniteBalanceAfterMonthSen).formatted} $finiteLabel left after ${DateFormat('MMM').format(month.month)}',
                            style: text.bodySmall?.copyWith(
                              fontSize: 12,
                              color:
                                  month.remainingFiniteBalanceAfterMonthSen == 0
                                      ? colors.success
                                      : colors.textSecondary,
                              fontWeight:
                                  month.remainingFiniteBalanceAfterMonthSen == 0
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: animDuration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child:
                expanded && month.payments.isNotEmpty
                    ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Column(
                        children: [
                          const Divider(height: 1),
                          for (final (i, p) in month.payments.indexed) ...[
                            _paymentRow(context, p),
                            if (i < month.payments.length - 1)
                              const Divider(height: 1),
                          ],
                        ],
                      ),
                    )
                    : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _paymentRow(BuildContext context, ScheduledCommitmentPayment p) {
    final colors = AppColors.of(context);
    final parsedSpay =
        p.isSpayLater ? SpayLaterTitle.parse(p.commitment.title) : null;
    final iconData =
        parsedSpay?.tag != null
            ? AppIcons.getSpayLaterTagIcon(parsedSpay!.tag!)
            : AppIcons.getCommitmentIcon(p.commitment.type);
    final badgeColor =
        p.isPaid
            ? colors.success
            : p.isSpayLater
            ? colors.accent
            : p.isBill
            ? colors.wants
            : colors.primary;

    final detailParts = <String>[
      if (p.isCarriedForward)
        'Carried forward'
      else
        'Due ${DateFormat('d MMM').format(p.dueDate)}',
      if (p.isPaid)
        'Paid'
      else if (p.isPartPaid)
        'Part paid (${Money(p.paidAmountSen).formatted} paid)'
      else if (p.isBill)
        'Recurring bill'
      else if (p.isFinalInstalment)
        'Final instalment${p.totalInstalments != null ? ' (${p.instalmentNumber}/${p.totalInstalments})' : ''}'
      else if (p.instalmentNumber != null && p.totalInstalments != null)
        'Instalment ${p.instalmentNumber} of ${p.totalInstalments}',
    ];

    final displayAmount =
        p.isPaid
            ? Money(p.scheduledAmountSen).formatted
            : Money(p.remainingAmountSen).formatted;

    return LedgerRow(
      CommitmentLabels.display(p.commitment),
      displayAmount,
      detail: detailParts.join(' · '),
      color:
          p.isPaid
              ? colors.success
              : p.isFinalInstalment && !p.isBill
              ? colors.primary
              : null,
      icon: AppIcons.badge(
        icon: iconData,
        color: badgeColor,
        size: 16,
        containerSize: 34,
        borderRadius: 10,
      ),
    );
  }

  Widget _tagPill(String label, Color color, AppPalette colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: colors.isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
