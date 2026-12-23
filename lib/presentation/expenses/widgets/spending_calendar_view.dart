import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/commitment_labels.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../data/local/app_database.dart';
import '../../../data/models/expense_with_category.dart';
import '../../../data/models/transfer_with_accounts.dart';
import '../../../data/providers/automation_providers.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../data/providers/database_providers.dart';
import '../../../data/repositories/pending_transaction_repository.dart';
import '../../../domain/engine/commitment_forecast.dart';
import '../../commitments/widgets/upcoming_commitments_sheet.dart';
import '../../home/widgets/daily_spending_calendar_sheet.dart';
import 'add_expense_sheet.dart';

/// Interactive month calendar that lets the user tap any date to inspect
/// expenses, debt/commitment payments, upcoming dues, transfers, and inflows.
class SpendingCalendarView extends ConsumerStatefulWidget {
  const SpendingCalendarView({
    super.key,
    this.initialDate,
    this.categoryFilterId,
    this.showUpcomingShortcut = true,
    this.onPlanDay,
  });

  final DateTime? initialDate;
  final String? categoryFilterId;
  final bool showUpcomingShortcut;
  final void Function(DateTime date)? onPlanDay;

  @override
  ConsumerState<SpendingCalendarView> createState() =>
      _SpendingCalendarViewState();
}

class _SpendingCalendarViewState extends ConsumerState<SpendingCalendarView> {
  late DateTime _focusedMonth;
  late DateTime _selectedDate;
  int _monthDirection = 0;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void initState() {
    super.initState();
    final init = widget.initialDate ?? DateTime.now();
    _selectedDate = DateTime(init.year, init.month, init.day);
    _focusedMonth = DateTime(init.year, init.month, 1);
  }

  DateTime get _today {
    final now = widget.initialDate ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void _changeMonth(int deltaMonths) {
    SoundFx.play(Sfx.select);
    final nextMonth = DateTime(
      _focusedMonth.year,
      _focusedMonth.month + deltaMonths,
      1,
    );
    final today = _today;
    setState(() {
      _monthDirection = deltaMonths.sign;
      _focusedMonth = nextMonth;
      if (nextMonth.year == today.year && nextMonth.month == today.month) {
        _selectedDate = today;
      } else {
        _selectedDate = nextMonth;
      }
    });
  }

  void _jumpToToday() {
    SoundFx.play(Sfx.select);
    final today = _today;
    final todayMonth = DateTime(today.year, today.month, 1);
    setState(() {
      _monthDirection =
          todayMonth.isAfter(_focusedMonth)
              ? 1
              : todayMonth.isBefore(_focusedMonth)
              ? -1
              : 0;
      _focusedMonth = todayMonth;
      _selectedDate = today;
    });
  }

  Future<void> _openPlanDay(BuildContext context, DateTime date) async {
    SoundFx.play(Sfx.select);
    if (widget.onPlanDay != null) {
      widget.onPlanDay!(date);
      return;
    }
    final existingPlan = await ref
        .read(dailyPlanRepositoryProvider)
        .getPlanForDate(date);
    if (!context.mounted) return;
    await DailySpendingCalendarSheet.showEditDaySheet(
      context,
      ref,
      date: date,
      existingPlan: existingPlan,
    );
  }

  void _selectDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized == _selectedDate) return;
    SoundFx.play(Sfx.select);
    setState(() => _selectedDate = normalized);
  }

  String _compactSen(int sen) {
    if (sen <= 0) return '';
    final rm = sen / 100.0;
    if (rm >= 10000) {
      return '${(rm / 1000).toStringAsFixed(0)}k';
    }
    if (rm >= 1000) {
      final k = rm / 1000;
      return '${k.toStringAsFixed(k == k.truncateToDouble() ? 0 : 1)}k';
    }
    if (rm >= 100 || rm == rm.truncateToDouble()) {
      return rm.toStringAsFixed(0);
    }
    return rm.toStringAsFixed(1);
  }

  String _expenseTitle(ExpenseWithCategory item) {
    final raw = item.expense.note;
    if (raw != null && raw.trim().isNotEmpty) {
      final cleaned = cleanLabel(raw);
      if (cleaned.isNotEmpty) return cleaned;
    }
    final cat = cleanLabel(item.category.name);
    return cat.isNotEmpty ? cat : item.category.name;
  }

  Color _bucketColor(AppPalette colors, String bucket) {
    switch (bucket.toLowerCase()) {
      case 'needs':
        return colors.needs;
      case 'wants':
        return colors.wants;
      case 'savings':
        return colors.savings;
      case 'giving':
        return colors.giving;
      default:
        return colors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final dashAsync = ref.watch(dashboardStateProvider);
    final expensesAsync = ref.watch(allExpensesStreamProvider);
    final transfersAsync = ref.watch(allTransfersStreamProvider);
    final inflowsAsync = ref.watch(allInflowsStreamProvider);
    final commitmentsAsync = ref.watch(commitmentsProvider);

    if (dashAsync.hasError || expensesAsync.hasError) {
      return LoadFailure(
        'Couldn’t load calendar activity.',
        retry: () {
          ref.invalidate(dashboardStateProvider);
          ref.invalidate(allExpensesStreamProvider);
        },
      );
    }
    if (!dashAsync.hasValue || !expensesAsync.hasValue) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final dash = dashAsync.requireValue;
    final now = widget.initialDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final currentMonth = DateTime(today.year, today.month, 1);
    final monthStart = _focusedMonth;
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final monthEnd = DateTime(
      _focusedMonth.year,
      _focusedMonth.month,
      daysInMonth,
    );
    final nextMonthStart = DateTime(
      _focusedMonth.year,
      _focusedMonth.month + 1,
      1,
    );

    final allExpenses = expensesAsync.requireValue;
    final allTransfers = transfersAsync.value ?? const <TransferWithAccounts>[];
    final allInflows = inflowsAsync.value ?? const <AccountInflowData>[];
    final allCommitments = commitmentsAsync.value ?? dash.activeCommitments;

    final expensesByDay = <DateTime, List<ExpenseWithCategory>>{};
    final spentByDaySen = <DateTime, int>{};
    var monthSpentSen = 0;

    for (final item in allExpenses) {
      if (widget.categoryFilterId != null &&
          widget.categoryFilterId != 'all' &&
          item.category.id != widget.categoryFilterId) {
        continue;
      }
      final d = item.expense.date;
      if (d.isBefore(monthStart) || !d.isBefore(nextMonthStart)) continue;
      final key = DateTime(d.year, d.month, d.day);
      (expensesByDay[key] ??= []).add(item);
      spentByDaySen.update(
        key,
        (v) => v + item.expense.amountSen,
        ifAbsent: () => item.expense.amountSen,
      );
      monthSpentSen += item.expense.amountSen;
    }

    final transfersByDay = <DateTime, List<TransferWithAccounts>>{};
    for (final t in allTransfers) {
      final d = t.transfer.date;
      if (d.isBefore(monthStart) || !d.isBefore(nextMonthStart)) continue;
      final key = DateTime(d.year, d.month, d.day);
      (transfersByDay[key] ??= []).add(t);
    }

    final inflowsByDay = <DateTime, List<AccountInflowData>>{};
    var monthInflowSen = 0;
    for (final i in allInflows) {
      final d = i.date;
      if (d.isBefore(monthStart) || !d.isBefore(nextMonthStart)) continue;
      final key = DateTime(d.year, d.month, d.day);
      (inflowsByDay[key] ??= []).add(i);
      monthInflowSen += i.amountSen;
    }

    final monthCommitments = CommitmentForecast.paymentsForMonth(
      month: _focusedMonth,
      now: now,
      cycle: dash.cycle,
      budget: dash.budget,
      commitments: allCommitments,
    );
    final commitmentsByDay = <DateTime, List<ScheduledCommitmentPayment>>{};
    final unpaidCommitmentByDaySen = <DateTime, int>{};
    var monthCommitmentDueSen = 0;

    for (final p in monthCommitments) {
      final key = DateTime(p.dueDate.year, p.dueDate.month, p.dueDate.day);
      (commitmentsByDay[key] ??= []).add(p);
      if (p.remainingAmountSen > 0) {
        unpaidCommitmentByDaySen.update(
          key,
          (v) => v + p.remainingAmountSen,
          ifAbsent: () => p.remainingAmountSen,
        );
        monthCommitmentDueSen += p.remainingAmountSen;
      }
    }

    final plans =
        ref
            .watch(
              dailyPlansRangeStreamProvider((
                startMs: monthStart.millisecondsSinceEpoch,
                endMs: monthEnd.millisecondsSinceEpoch,
              )),
            )
            .value ??
        const <DailySpendingPlansTableData>[];

    final accountNames = {
      for (final a in dash.accounts)
        a.id: cleanLabel(a.name).isNotEmpty ? cleanLabel(a.name) : a.name,
    };

    final showTodayButton =
        _focusedMonth != currentMonth || _selectedDate != today;

    final plansByDay = {
      for (final p in plans)
        DateTime(p.date.year, p.date.month, p.date.day): p,
    };

        final selectedExpenses = expensesByDay[_selectedDate] ?? const [];
        final selectedCommitments = commitmentsByDay[_selectedDate] ?? const [];
        final selectedTransfers = transfersByDay[_selectedDate] ?? const [];
        final selectedInflows = inflowsByDay[_selectedDate] ?? const [];
        final selectedPlan = plansByDay[_selectedDate];

        final selectedSpentSen = spentByDaySen[_selectedDate] ?? 0;
        final selectedDueSen = unpaidCommitmentByDaySen[_selectedDate] ?? 0;
        final selectedInflowSen = selectedInflows.fold<int>(
          0,
          (sum, i) => sum + i.amountSen,
        );
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        final monthAnimDuration =
            reduceMotion ? Duration.zero : const Duration(milliseconds: 220);
        final dayAnimDuration =
            reduceMotion ? Duration.zero : const Duration(milliseconds: 180);
        final monthKey = ValueKey(
          'month_${_focusedMonth.year}_${_focusedMonth.month}',
        );
        final dayKey = ValueKey(
          'day_${_selectedDate.year}_${_selectedDate.month}_${_selectedDate.day}',
        );

        Widget monthSlideTransition(Widget child, Animation<double> animation) {
          if (reduceMotion) return child;
          if (_monthDirection == 0) {
            return FadeTransition(opacity: animation, child: child);
          }
          final incoming = child.key == monthKey;
          final dx =
              incoming ? _monthDirection * 0.14 : -_monthDirection * 0.14;
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset(dx, 0),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragEnd: (details) {
                final v = details.primaryVelocity ?? 0;
                if (v < -250) {
                  _changeMonth(1);
                } else if (v > 250) {
                  _changeMonth(-1);
                }
              },
              child: GlassPanel(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _navButton(
                          context,
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Previous month',
                          onTap: () => _changeMonth(-1),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              AnimatedSwitcher(
                                duration: monthAnimDuration,
                                reverseDuration: monthAnimDuration,
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeIn,
                                transitionBuilder: monthSlideTransition,
                                child: Text(
                                  DateFormat('MMMM yyyy').format(_focusedMonth),
                                  key: monthKey,
                                  textAlign: TextAlign.center,
                                  style: text.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (showTodayButton) ...[
                                const SizedBox(height: 2),
                                InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: _jumpToToday,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    child: Text(
                                      'Today',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: colors.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        _navButton(
                          context,
                          icon: Icons.chevron_right_rounded,
                          tooltip: 'Next month',
                          onTap: () => _changeMonth(1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _monthMetric(
                            context,
                            label: 'Spent',
                            value: Money(monthSpentSen).formatted,
                            tone: colors.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _monthMetric(
                            context,
                            label: 'Due',
                            value: Money(monthCommitmentDueSen).formatted,
                            tone: colors.accent,
                            onTap:
                                widget.showUpcomingShortcut
                                    ? () => UpcomingCommitmentsSheet.show(
                                      context,
                                      referenceDate: widget.initialDate,
                                    )
                                    : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _monthMetric(
                            context,
                            label: 'Money in',
                            value: Money(monthInflowSen).formatted,
                            tone: colors.success,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        for (final day in _weekdays)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  day,
                                  textAlign: TextAlign.center,
                                  style: text.bodySmall?.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    ClipRect(
                      child: AnimatedSwitcher(
                        duration: monthAnimDuration,
                        reverseDuration: monthAnimDuration,
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeIn,
                        transitionBuilder: monthSlideTransition,
                        child: KeyedSubtree(
                          key: monthKey,
                          child: _buildMonthGrid(
                            context,
                            daysInMonth: daysInMonth,
                            today: today,
                            spentByDaySen: spentByDaySen,
                            unpaidCommitmentByDaySen: unpaidCommitmentByDaySen,
                            commitmentsByDay: commitmentsByDay,
                            inflowsByDay: inflowsByDay,
                            transfersByDay: transfersByDay,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          children: [
                            _legendDot(context, colors.primary, 'Spend'),
                            _legendDot(context, colors.accent, 'Due'),
                            _legendDot(context, colors.success, 'In'),
                            _legendDot(context, colors.wants, 'Transfer'),
                          ],
                        ),
                        if (widget.showUpcomingShortcut)
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              SoundFx.play(Sfx.select);
                              UpcomingCommitmentsSheet.show(
                                context,
                                referenceDate: widget.initialDate,
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Upcoming',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: colors.primary,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 16,
                                    color: colors.primary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            AnimatedSwitcher(
              duration: dayAnimDuration,
              reverseDuration: dayAnimDuration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeIn,
              layoutBuilder:
                  (currentChild, previousChildren) => Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  ),
              transitionBuilder: (child, animation) {
                if (reduceMotion) return child;
                final incoming = child.key == dayKey;
                if (!incoming) {
                  return FadeTransition(opacity: animation, child: child);
                }
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.03),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: KeyedSubtree(
                key: dayKey,
                child: _buildSelectedDayCard(
                  context,
                  today: today,
                  selectedExpenses: selectedExpenses,
                  selectedCommitments: selectedCommitments,
                  selectedTransfers: selectedTransfers,
                  selectedInflows: selectedInflows,
                  selectedPlan: selectedPlan,
                  selectedSpentSen: selectedSpentSen,
                  selectedDueSen: selectedDueSen,
                  selectedInflowSen: selectedInflowSen,
                  accountNames: accountNames,
                ),
              ),
            ),
          ],
        );
  }

  Widget _navButton(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primary.withValues(alpha: 0.12),
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.30),
              ),
            ),
            child: Icon(icon, size: 20, color: colors.primary),
          ),
        ),
      ),
    );
  }

  Widget _monthMetric(
    BuildContext context, {
    required String label,
    required String value,
    required Color tone,
    VoidCallback? onTap,
  }) {
    final colors = AppColors.of(context);
    final inner = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: colors.isDark ? 0.11 : 0.08),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: tone.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTypography.moneyAmount(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return inner;
    return InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: onTap,
      child: inner,
    );
  }

  Widget _buildMonthGrid(
    BuildContext context, {
    required int daysInMonth,
    required DateTime today,
    required Map<DateTime, int> spentByDaySen,
    required Map<DateTime, int> unpaidCommitmentByDaySen,
    required Map<DateTime, List<ScheduledCommitmentPayment>> commitmentsByDay,
    required Map<DateTime, List<AccountInflowData>> inflowsByDay,
    required Map<DateTime, List<TransferWithAccounts>> transfersByDay,
  }) {
    final colors = AppColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 160);

    final leadingBlanks = _focusedMonth.weekday - 1; // Mon = 0 .. Sun = 6
    final totalCells = leadingBlanks + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    return Column(
      children: [
        for (var row = 0; row < rowCount; row++)
          Padding(
            padding: EdgeInsets.only(bottom: row < rowCount - 1 ? 4 : 0),
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: () {
                      final cellIndex = row * 7 + col;
                      final dayNum = cellIndex - leadingBlanks + 1;
                      if (dayNum < 1 || dayNum > daysInMonth) {
                        return const SizedBox(height: 50);
                      }
                      final date = DateTime(
                        _focusedMonth.year,
                        _focusedMonth.month,
                        dayNum,
                      );
                      final isSelected = date == _selectedDate;
                      final isToday = date == today;
                      final spentSen = spentByDaySen[date] ?? 0;
                      final dueSen = unpaidCommitmentByDaySen[date] ?? 0;
                      final hasCommitments =
                          (commitmentsByDay[date]?.isNotEmpty ?? false);
                      final hasInflows =
                          (inflowsByDay[date]?.isNotEmpty ?? false);
                      final hasTransfers =
                          (transfersByDay[date]?.isNotEmpty ?? false);
                      final amountLabel =
                          spentSen > 0
                              ? _compactSen(spentSen)
                              : dueSen > 0
                              ? _compactSen(dueSen)
                              : '';

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: Semantics(
                          button: true,
                          selected: isSelected,
                          label: [
                            DateFormat('EEEE, d MMMM yyyy').format(date),
                            if (spentSen > 0)
                              '${Money(spentSen).formatted} spent',
                            if (dueSen > 0)
                              '${Money(dueSen).formatted} due',
                          ].join(', '),
                          child: InkWell(
                            key: ValueKey(
                              'calendar_day_${date.year}_${date.month}_${date.day}',
                            ),
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _selectDate(date),
                            child: AnimatedScale(
                              scale: isSelected && !reduceMotion ? 1.04 : 1.0,
                              duration: animDuration,
                              curve: Curves.easeOutBack,
                              child: AnimatedContainer(
                                duration: animDuration,
                                curve: Curves.easeOutCubic,
                                constraints: const BoxConstraints(minHeight: 50),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      isSelected
                                          ? colors.primary.withValues(
                                            alpha: colors.isDark ? 0.22 : 0.16,
                                          )
                                          : isToday
                                          ? colors.accent.withValues(
                                            alpha: colors.isDark ? 0.12 : 0.08,
                                          )
                                          : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color:
                                        isSelected
                                            ? colors.primary
                                            : isToday
                                            ? colors.accent.withValues(
                                              alpha: 0.55,
                                            )
                                            : Colors.transparent,
                                    width: isSelected ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '$dayNum',
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight:
                                              isSelected || isToday
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                          color:
                                              isSelected
                                                  ? colors.primary
                                                  : isToday
                                                  ? colors.accent
                                                  : colors.textPrimary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (amountLabel.isNotEmpty) ...[
                                      const SizedBox(height: 1),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          amountLabel,
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color:
                                                spentSen > 0
                                                    ? (isSelected
                                                        ? colors.primary
                                                        : colors.textSecondary)
                                                    : colors.accent,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ] else
                                      const SizedBox(height: 11),
                                    const SizedBox(height: 2),
                                    SizedBox(
                                      height: 5,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (spentSen > 0)
                                            _tinyDot(colors.primary),
                                          if (hasCommitments)
                                            _tinyDot(colors.accent),
                                          if (hasInflows)
                                            _tinyDot(colors.success),
                                          if (hasTransfers)
                                            _tinyDot(colors.wants),
                                        ],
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
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _tinyDot(Color color) {
    return Container(
      width: 4.5,
      height: 4.5,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget _legendDot(BuildContext context, Color color, String label) {
    final colors = AppColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: colors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedDayCard(
    BuildContext context, {
    required DateTime today,
    required List<ExpenseWithCategory> selectedExpenses,
    required List<ScheduledCommitmentPayment> selectedCommitments,
    required List<TransferWithAccounts> selectedTransfers,
    required List<AccountInflowData> selectedInflows,
    required DailySpendingPlansTableData? selectedPlan,
    required int selectedSpentSen,
    required int selectedDueSen,
    required int selectedInflowSen,
    required Map<int, String> accountNames,
  }) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final isToday = _selectedDate == today;
    final isFuture = _selectedDate.isAfter(today);
    final hasAnyActivity =
        selectedExpenses.isNotEmpty ||
        selectedCommitments.isNotEmpty ||
        selectedTransfers.isNotEmpty ||
        selectedInflows.isNotEmpty;
    final timeFormat = DateFormat('HH:mm');

    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      borderColor: colors.primary.withValues(alpha: 0.28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    DateFormat('EEE, d MMM yyyy').format(_selectedDate),
                    style: text.titleMedium,
                  ),
                  if (isToday)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Today',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ),
                ],
              ),
              if (isFuture)
                TextButton.icon(
                  onPressed: () => _openPlanDay(context, _selectedDate),
                  icon: const Icon(Icons.edit_calendar_rounded, size: 16),
                  label: const Text('Plan day'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                )
              else
                TextButton.icon(
                  onPressed:
                      () => AddExpenseSheet.show(
                        context,
                        initialDate: _selectedDate,
                      ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Log'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
          if (selectedSpentSen > 0 ||
              selectedDueSen > 0 ||
              selectedInflowSen > 0 ||
              selectedPlan != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (selectedSpentSen > 0)
                  _dayChip(
                    context,
                    'Spent · ${Money(selectedSpentSen).formatted}',
                    colors.primary,
                  ),
                if (selectedDueSen > 0)
                  _dayChip(
                    context,
                    'Due · ${Money(selectedDueSen).formatted}',
                    colors.accent,
                  ),
                if (selectedInflowSen > 0)
                  _dayChip(
                    context,
                    'In · +${Money(selectedInflowSen).formatted}',
                    colors.success,
                  ),
                if (selectedPlan != null)
                  _dayChip(
                    context,
                    'Target · ${Money(selectedPlan.targetAmountSen).formatted}',
                    colors.warning,
                  ),
              ],
            ),
          ],
          if (!hasAnyActivity) ...[
            const SizedBox(height: 14),
            Center(
              child: Column(
                children: [
                  AppIcons.badge(
                    icon: Icons.event_note_rounded,
                    color: colors.textSecondary,
                    size: 20,
                    containerSize: 40,
                    borderRadius: 13,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No activity on ${DateFormat('d MMM').format(_selectedDate)}',
                    style: text.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed:
                        isFuture
                            ? () => _openPlanDay(context, _selectedDate)
                            : () => AddExpenseSheet.show(
                              context,
                              initialDate: _selectedDate,
                            ),
                    child: Text(
                      isFuture
                          ? 'Plan ${DateFormat('d MMM').format(_selectedDate)}'
                          : 'Log expense for ${DateFormat('d MMM').format(_selectedDate)}',
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            if (selectedExpenses.isNotEmpty) ...[
              const SizedBox(height: 12),
              _sectionHeader(
                context,
                'Spends & payments',
                Money(selectedSpentSen).formatted,
              ),
              for (final (i, item) in selectedExpenses.indexed) ...[
                () {
                  final catName = cleanLabel(item.category.name);
                  final accountName =
                      item.account == null
                          ? null
                          : cleanLabel(item.account!.name).isNotEmpty
                          ? cleanLabel(item.account!.name)
                          : item.account!.name;
                  final detailParts = [
                    if (item.expense.isCommitmentPayment)
                      'Commitment payment'
                    else if (catName.isNotEmpty)
                      catName,
                    if (accountName != null) accountName,
                    timeFormat.format(item.expense.date),
                  ];
                  final badgeColor =
                      item.expense.isCommitmentPayment
                          ? colors.accent
                          : _bucketColor(colors, item.category.bucket);
                  return LedgerRow(
                    _expenseTitle(item),
                    '−${Money(item.expense.amountSen).formatted}',
                    detail: detailParts.join(' · '),
                    icon: AppIcons.badge(
                      icon:
                          item.expense.isCommitmentPayment
                              ? Icons.account_balance_rounded
                              : AppIcons.getCategoryIcon(item.category.id),
                      color: badgeColor,
                      size: 16,
                      containerSize: 34,
                      borderRadius: 10,
                    ),
                    onTap: () => AddExpenseSheet.edit(context, item),
                  );
                }(),
                if (i < selectedExpenses.length - 1) const Divider(height: 1),
              ],
            ],
            if (selectedCommitments.isNotEmpty) ...[
              const SizedBox(height: 12),
              _sectionHeader(
                context,
                'Commitments due',
                selectedDueSen > 0
                    ? '${Money(selectedDueSen).formatted} left'
                    : 'Paid',
              ),
              for (final (i, p) in selectedCommitments.indexed) ...[
                () {
                  final parsedSpay =
                      p.isSpayLater
                          ? SpayLaterTitle.parse(p.commitment.title)
                          : null;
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
                    if (p.isSpayLater)
                      'SPayLater'
                    else if (p.isBill)
                      'Recurring bill'
                    else
                      'Loan',
                    if (p.isPaid)
                      'Paid'
                    else if (p.isPartPaid)
                      'Part paid'
                    else if (p.isFinalInstalment && !p.isBill)
                      'Final instalment'
                    else if (p.instalmentNumber != null &&
                        p.totalInstalments != null)
                      'Instalment ${p.instalmentNumber}/${p.totalInstalments}',
                  ];
                  return LedgerRow(
                    CommitmentLabels.display(p.commitment),
                    Money(
                      p.isPaid ? p.scheduledAmountSen : p.remainingAmountSen,
                    ).formatted,
                    detail: detailParts.join(' · '),
                    color: p.isPaid ? colors.success : colors.accent,
                    icon: AppIcons.badge(
                      icon: iconData,
                      color: badgeColor,
                      size: 16,
                      containerSize: 34,
                      borderRadius: 10,
                    ),
                    onTap:
                        widget.showUpcomingShortcut
                            ? () => UpcomingCommitmentsSheet.show(
                              context,
                              initialFilter:
                                  p.isSpayLater
                                      ? CommitmentForecastFilter.spayLater
                                      : p.isBill
                                      ? CommitmentForecastFilter.bills
                                      : CommitmentForecastFilter.loans,
                              referenceDate: widget.initialDate,
                            )
                            : null,
                  );
                }(),
                if (i < selectedCommitments.length - 1)
                  const Divider(height: 1),
              ],
            ],
            if (selectedTransfers.isNotEmpty) ...[
              const SizedBox(height: 12),
              _sectionHeader(context, 'Transfers', '${selectedTransfers.length}'),
              for (final (i, item) in selectedTransfers.indexed) ...[
                LedgerRow(
                  '${cleanLabel(item.fromAccount?.name ?? '').isNotEmpty ? cleanLabel(item.fromAccount!.name) : (item.fromAccount?.name ?? 'Account')} → ${cleanLabel(item.toAccount?.name ?? '').isNotEmpty ? cleanLabel(item.toAccount!.name) : (item.toAccount?.name ?? 'Account')}',
                  Money(item.transfer.amountSen).formatted,
                  detail: [
                    if (cleanLabel(item.transfer.note ?? '').isNotEmpty)
                      cleanLabel(item.transfer.note!),
                    timeFormat.format(item.transfer.date),
                  ].join(' · '),
                  icon: AppIcons.badge(
                    icon: Icons.swap_horiz_rounded,
                    color: colors.wants,
                    size: 16,
                    containerSize: 34,
                    borderRadius: 10,
                  ),
                ),
                if (i < selectedTransfers.length - 1) const Divider(height: 1),
              ],
            ],
            if (selectedInflows.isNotEmpty) ...[
              const SizedBox(height: 12),
              _sectionHeader(
                context,
                'Money received',
                '+${Money(selectedInflowSen).formatted}',
              ),
              for (final (i, item) in selectedInflows.indexed) ...[
                LedgerRow(
                  cleanLabel(item.note ?? '').isNotEmpty
                      ? cleanLabel(item.note!)
                      : (item.sourceType == 'refund' ? 'Refund' : 'Money in'),
                  '+${Money(item.amountSen).formatted}',
                  color: colors.success,
                  detail: [
                    accountNames[item.accountId] ?? 'Account',
                    timeFormat.format(item.date),
                  ].join(' · '),
                  icon: AppIcons.badge(
                    icon: Icons.south_west_rounded,
                    color: colors.success,
                    size: 16,
                    containerSize: 34,
                    borderRadius: 10,
                  ),
                ),
                if (i < selectedInflows.length - 1) const Divider(height: 1),
              ],
            ],
          ],
        ],
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String label, String trailing) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 2,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: colors.textSecondary,
            ),
          ),
          Text(
            trailing,
            style: AppTypography.moneyAmount(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayChip(BuildContext context, String label, Color tone) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: colors.isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tone.withValues(alpha: 0.28)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: tone,
        ),
      ),
    );
  }
}
