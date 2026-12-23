import 'dart:math';

import '../../data/local/app_database.dart';
import '../../data/models/cycle_budget.dart';
import 'pay_cycle.dart';

enum CommitmentForecastFilter { all, spayLater, loans, bills }

/// A single scheduled commitment instalment or bill occurrence on a specific date.
class ScheduledCommitmentPayment {
  const ScheduledCommitmentPayment({
    required this.commitment,
    required this.dueDate,
    required this.scheduledAmountSen,
    this.paidAmountSen = 0,
    this.instalmentNumber,
    this.totalInstalments,
    this.isFinalInstalment = false,
    this.isCarriedForward = false,
  });

  final CommitmentsTableData commitment;
  final DateTime dueDate;
  final int scheduledAmountSen;
  final int paidAmountSen;
  final int? instalmentNumber;
  final int? totalInstalments;
  final bool isFinalInstalment;
  final bool isCarriedForward;

  int get remainingAmountSen =>
      (scheduledAmountSen - paidAmountSen).clamp(0, scheduledAmountSen);

  bool get isSpayLater => commitment.type.toLowerCase() == 'spaylater';
  bool get isBill => commitment.type == 'bill';
  bool get isLoan => !isSpayLater && !isBill;
  bool get isPaid => scheduledAmountSen > 0 && remainingAmountSen == 0;
  bool get isPartPaid => paidAmountSen > 0 && remainingAmountSen > 0;

  bool matchesFilter(CommitmentForecastFilter filter) => switch (filter) {
    CommitmentForecastFilter.all => true,
    CommitmentForecastFilter.spayLater => isSpayLater,
    CommitmentForecastFilter.loans => isLoan,
    CommitmentForecastFilter.bills => isBill,
  };
}

/// Aggregated commitment obligations for a single calendar month.
class MonthlyCommitmentForecast {
  const MonthlyCommitmentForecast({
    required this.month,
    required this.payments,
    required this.totalScheduledSen,
    required this.totalPaidSen,
    required this.totalRemainingDueSen,
    required this.spayLaterRemainingDueSen,
    required this.loansRemainingDueSen,
    required this.billsRemainingDueSen,
    required this.remainingFiniteBalanceAfterMonthSen,
    required this.finishingPayments,
  });

  final DateTime month;
  final List<ScheduledCommitmentPayment> payments;
  final int totalScheduledSen;
  final int totalPaidSen;
  final int totalRemainingDueSen;
  final int spayLaterRemainingDueSen;
  final int loansRemainingDueSen;
  final int billsRemainingDueSen;

  /// Total unpaid balance across matching finite commitments (SPayLater / loans)
  /// left AFTER all payments in [month] are settled.
  final int remainingFiniteBalanceAfterMonthSen;

  final List<ScheduledCommitmentPayment> finishingPayments;

  int get finishingCount => finishingPayments.length;
  bool get hasUnpaid => totalRemainingDueSen > 0;
  bool get isEmpty => payments.isEmpty;
}

/// Multi-month projection of active commitments (SPayLater, loans, recurring bills).
class CommitmentForecastResult {
  const CommitmentForecastResult({
    required this.filter,
    required this.months,
    required this.totalRemainingFiniteBalanceSen,
    required this.spayLaterRemainingBalanceSen,
    required this.loansRemainingBalanceSen,
    required this.monthlyRecurringBillsSen,
    required this.activeFiniteCount,
    required this.activeSpayLaterCount,
    required this.lastFinitePaymentMonth,
    required this.clearMonth,
    required this.peakMonth,
    required this.paymentsByDay,
  });

  final CommitmentForecastFilter filter;
  final List<MonthlyCommitmentForecast> months;
  final int totalRemainingFiniteBalanceSen;
  final int spayLaterRemainingBalanceSen;
  final int loansRemainingBalanceSen;
  final int monthlyRecurringBillsSen;
  final int activeFiniteCount;
  final int activeSpayLaterCount;
  final DateTime? lastFinitePaymentMonth;

  /// First calendar month in which all matching finite commitments are completely paid off.
  final DateTime? clearMonth;
  final MonthlyCommitmentForecast? peakMonth;
  final Map<DateTime, List<ScheduledCommitmentPayment>> paymentsByDay;

  List<ScheduledCommitmentPayment> paymentsOnDate(DateTime date) {
    final key = DateTime(date.year, date.month, date.day);
    return paymentsByDay[key] ?? const [];
  }
}

/// Pure domain engine that projects remaining instalments and recurring bills
/// onto exact calendar dates and upcoming months, staying strictly aligned with
/// [CycleBudget] for the current pay cycle.
abstract final class CommitmentForecast {
  static const int _maxProjectedSlots = 360;

  static bool _matches(
    CommitmentsTableData c,
    CommitmentForecastFilter filter,
  ) {
    final isSpay = c.type.toLowerCase() == 'spaylater';
    final isBill = c.type == 'bill';
    return switch (filter) {
      CommitmentForecastFilter.all => true,
      CommitmentForecastFilter.spayLater => isSpay,
      CommitmentForecastFilter.loans => !isSpay && !isBill,
      CommitmentForecastFilter.bills => isBill,
    };
  }

  static DateTime _monthStart(DateTime d) => DateTime(d.year, d.month, 1);

  static int _monthDiff(DateTime fromMonth, DateTime toMonth) =>
      (toMonth.year - fromMonth.year) * 12 + (toMonth.month - fromMonth.month);

  /// Projects all scheduled payments for a single commitment [c] starting from
  /// the current pay cycle and extending through [endMonthExclusive] (for bills)
  /// or until [c.remainingAmountSen] is exhausted (for finite commitments).
  static List<ScheduledCommitmentPayment> _projectCommitment({
    required CommitmentsTableData c,
    required DateTime now,
    required PayCycle cycle,
    required CycleBudget budget,
    required DateTime firstMonth,
    required DateTime endMonthExclusive,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final cycleDues =
        budget.due.where((d) => d.item.id == c.id).toList()
          ..sort((a, b) => a.date.compareTo(b.date));

    if (c.type == 'bill') {
      if (!c.isActive && cycleDues.isEmpty) return const [];
      final result = <ScheduledCommitmentPayment>[];
      final dueByMonth = <DateTime, DuePayment>{};
      for (final d in cycleDues) {
        final effectiveDate = d.date.isBefore(cycle.start) ? today : d.date;
        dueByMonth[_monthStart(effectiveDate)] = d;
      }

      var cursor = firstMonth;
      while (cursor.isBefore(endMonthExclusive)) {
        final dueDate = PayCycle.dayInMonth(
          cursor.year,
          cursor.month,
          c.dueDayOfMonth,
        );
        final firstDue = c.firstDue;
        final cycleDue = dueByMonth[cursor];
        if (cycleDue != null) {
          final carried = cycleDue.date.isBefore(cycle.start);
          result.add(
            ScheduledCommitmentPayment(
              commitment: c,
              dueDate: carried ? today : cycleDue.date,
              scheduledAmountSen: cycleDue.amount,
              paidAmountSen: cycleDue.paid,
              isCarriedForward: carried,
            ),
          );
        } else if (c.isActive &&
            (firstDue == null || !dueDate.isBefore(firstDue)) &&
            !dueDate.isBefore(cycle.end)) {
          result.add(
            ScheduledCommitmentPayment(
              commitment: c,
              dueDate: dueDate,
              scheduledAmountSen: c.monthlyPaymentSen,
            ),
          );
        }
        cursor = DateTime(cursor.year, cursor.month + 1, 1);
      }
      return result;
    }

    // Finite commitment (SPayLater, loans, credit card, etc.)
    final result = <ScheduledCommitmentPayment>[];
    final totalTenure = max(1, c.totalTenureMonths);
    final paidMonthsCount = (totalTenure - c.remainingTenureMonths).clamp(
      0,
      totalTenure,
    );

    if (!c.isActive || c.remainingAmountSen <= 0) {
      // Still include already-paid instalments from the current cycle so the
      // current month / calendar accurately reflects what was paid.
      var idx = paidMonthsCount;
      for (final d in cycleDues.reversed) {
        final carried = d.date.isBefore(cycle.start);
        result.add(
          ScheduledCommitmentPayment(
            commitment: c,
            dueDate: carried ? today : d.date,
            scheduledAmountSen: d.amount,
            paidAmountSen: d.paid,
            instalmentNumber: idx.clamp(1, totalTenure),
            totalInstalments: totalTenure,
            isFinalInstalment: idx >= totalTenure,
            isCarriedForward: carried,
          ),
        );
        idx = max(1, idx - 1);
      }
      return result.reversed.toList();
    }

    // Emit any already-fully-paid due items in the current cycle first.
    final paidCycleDues = cycleDues.where((d) => d.left == 0).toList();
    final unpaidCycleDues = cycleDues.where((d) => d.left > 0).toList();

    for (var i = 0; i < paidCycleDues.length; i++) {
      final d = paidCycleDues[i];
      final carried = d.date.isBefore(cycle.start);
      final instNum = (paidMonthsCount - (paidCycleDues.length - 1 - i)).clamp(
        1,
        totalTenure,
      );
      result.add(
        ScheduledCommitmentPayment(
          commitment: c,
          dueDate: carried ? today : d.date,
          scheduledAmountSen: d.amount,
          paidAmountSen: d.paid,
          instalmentNumber: instNum,
          totalInstalments: totalTenure,
          isFinalInstalment: false,
          isCarriedForward: carried,
        ),
      );
    }

    var remainingBalance = c.remainingAmountSen;
    final remainingSlotsHint = max(1, c.remainingTenureMonths);
    var nextInstNum = (paidMonthsCount + 1).clamp(1, totalTenure);
    DateTime? lastScheduledDate;
    var unpaidSlotsPlaced = 0;

    // 1. Place unpaid / part-paid items already known in the current CycleBudget.
    for (final d in unpaidCycleDues) {
      if (remainingBalance <= 0) break;
      final carried = d.date.isBefore(cycle.start);
      final appliedLeft = min(d.left, remainingBalance);
      remainingBalance -= appliedLeft;
      unpaidSlotsPlaced++;
      final isFinal = remainingBalance == 0;
      final scheduledDate = carried ? today : d.date;
      result.add(
        ScheduledCommitmentPayment(
          commitment: c,
          dueDate: scheduledDate,
          scheduledAmountSen: d.paid + appliedLeft,
          paidAmountSen: d.paid,
          instalmentNumber: nextInstNum,
          totalInstalments: max(totalTenure, nextInstNum),
          isFinalInstalment: isFinal,
          isCarriedForward: carried,
        ),
      );
      nextInstNum++;
      if (!carried) {
        lastScheduledDate = d.date;
      }
    }

    // 2. Determine where the next future instalment starts.
    DateTime nextDueDate;
    if (lastScheduledDate != null) {
      nextDueDate = PayCycle.dayInMonth(
        lastScheduledDate.year,
        lastScheduledDate.month + 1,
        c.dueDayOfMonth,
      );
    } else if (paidCycleDues.isNotEmpty) {
      final lastPaid = paidCycleDues.last.date;
      final base = lastPaid.isBefore(cycle.start) ? today : lastPaid;
      nextDueDate = PayCycle.dayInMonth(
        base.year,
        base.month + 1,
        c.dueDayOfMonth,
      );
    } else {
      final firstDue = c.firstDue;
      if (firstDue != null && !firstDue.isBefore(cycle.end)) {
        nextDueDate = firstDue;
      } else {
        // Next occurrence of dueDayOfMonth on or after cycle.end
        var candidate = PayCycle.dayInMonth(
          cycle.end.year,
          cycle.end.month,
          c.dueDayOfMonth,
        );
        if (candidate.isBefore(cycle.end)) {
          candidate = PayCycle.dayInMonth(
            cycle.end.year,
            cycle.end.month + 1,
            c.dueDayOfMonth,
          );
        }
        if (firstDue != null && candidate.isBefore(firstDue)) {
          candidate = firstDue;
        }
        nextDueDate = candidate;
      }
    }

    // 3. Project remaining unpaid balance month by month.
    final monthly =
        c.monthlyPaymentSen > 0 ? c.monthlyPaymentSen : remainingBalance;
    var guard = 0;
    while (remainingBalance > 0 && guard < _maxProjectedSlots) {
      guard++;
      final isLastHintedSlot = (unpaidSlotsPlaced + 1) == remainingSlotsHint;
      int amount;
      if (remainingBalance <= monthly) {
        amount = remainingBalance;
      } else if (isLastHintedSlot &&
          (remainingBalance - monthly) <= max(100, remainingSlotsHint * 5)) {
        // Fold tiny rounding remainder (e.g. RM 0.01 on 3-month split) into the
        // final instalment instead of creating a phantom extra month.
        amount = remainingBalance;
      } else {
        amount = monthly;
      }

      remainingBalance -= amount;
      unpaidSlotsPlaced++;
      final isFinal = remainingBalance == 0;

      result.add(
        ScheduledCommitmentPayment(
          commitment: c,
          dueDate: nextDueDate,
          scheduledAmountSen: amount,
          paidAmountSen: 0,
          instalmentNumber: nextInstNum,
          totalInstalments: max(totalTenure, nextInstNum),
          isFinalInstalment: isFinal,
        ),
      );

      nextInstNum++;
      nextDueDate = PayCycle.dayInMonth(
        nextDueDate.year,
        nextDueDate.month + 1,
        c.dueDayOfMonth,
      );
    }

    return result;
  }

  /// Builds a multi-month commitment forecast aligned with [budget] and [cycle].
  ///
  /// When [horizonMonths] is null, automatically selects a useful horizon:
  /// at least 6 months, stretching up to 24 months when matching finite
  /// commitments finish within that window (e.g., 12-month SPayLater plans).
  static CommitmentForecastResult build({
    required DateTime now,
    required PayCycle cycle,
    required CycleBudget budget,
    required List<CommitmentsTableData> commitments,
    CommitmentForecastFilter filter = CommitmentForecastFilter.all,
    int? horizonMonths,
    bool includeCurrentMonth = true,
  }) {
    final startMonth =
        includeCurrentMonth
            ? DateTime(now.year, now.month, 1)
            : DateTime(now.year, now.month + 1, 1);

    // First pass: project all finite commitments completely (without clipping)
    // so we know the true debt-free month and running remaining balances.
    final allFinitePayments = <ScheduledCommitmentPayment>[];
    final matchingFinitePayments = <ScheduledCommitmentPayment>[];

    int totalMatchingFiniteBalance = 0;
    int spayLaterBalance = 0;
    int loansBalance = 0;
    int monthlyBills = 0;
    int activeFiniteCount = 0;
    int activeSpayCount = 0;

    final farFuture = DateTime(startMonth.year + 35, startMonth.month, 1);

    for (final c in commitments) {
      final isBill = c.type == 'bill';
      final isSpay = c.type.toLowerCase() == 'spaylater';
      if (c.isActive) {
        if (isBill) {
          monthlyBills += c.monthlyPaymentSen;
        } else if (c.remainingAmountSen > 0) {
          if (isSpay) {
            spayLaterBalance += c.remainingAmountSen;
            activeSpayCount++;
          } else {
            loansBalance += c.remainingAmountSen;
          }
          if (_matches(c, filter)) {
            totalMatchingFiniteBalance += c.remainingAmountSen;
            activeFiniteCount++;
          }
        }
      }

      if (!isBill) {
        final projected = _projectCommitment(
          c: c,
          now: now,
          cycle: cycle,
          budget: budget,
          firstMonth: startMonth,
          endMonthExclusive: farFuture,
        );
        allFinitePayments.addAll(projected);
        if (_matches(c, filter)) {
          matchingFinitePayments.addAll(projected);
        }
      }
    }

    DateTime? lastFinitePaymentMonth;
    for (final p in matchingFinitePayments) {
      if (p.remainingAmountSen <= 0) continue;
      final m = _monthStart(p.dueDate);
      if (lastFinitePaymentMonth == null ||
          m.isAfter(lastFinitePaymentMonth)) {
        lastFinitePaymentMonth = m;
      }
    }
    final clearMonth =
        lastFinitePaymentMonth == null
            ? null
            : DateTime(
              lastFinitePaymentMonth.year,
              lastFinitePaymentMonth.month + 1,
              1,
            );

    final int effectiveHorizon;
    if (horizonMonths != null) {
      effectiveHorizon = horizonMonths.clamp(1, 60);
    } else if (lastFinitePaymentMonth != null) {
      final offset = _monthDiff(startMonth, lastFinitePaymentMonth);
      // Include one extra clear month when finite commitments finish within 23 months.
      effectiveHorizon = (offset + 2).clamp(6, 24);
    } else {
      effectiveHorizon = 6;
    }

    final endMonthExclusive = DateTime(
      startMonth.year,
      startMonth.month + effectiveHorizon,
      1,
    );

    // Project bills for the requested horizon.
    final matchingBillPayments = <ScheduledCommitmentPayment>[];
    if (filter == CommitmentForecastFilter.all ||
        filter == CommitmentForecastFilter.bills) {
      for (final c in commitments) {
        if (c.type != 'bill') continue;
        matchingBillPayments.addAll(
          _projectCommitment(
            c: c,
            now: now,
            cycle: cycle,
            budget: budget,
            firstMonth: startMonth,
            endMonthExclusive: endMonthExclusive,
          ),
        );
      }
    }

    // Group matching payments by calendar month and by calendar day.
    final byMonth = <DateTime, List<ScheduledCommitmentPayment>>{};
    final byDay = <DateTime, List<ScheduledCommitmentPayment>>{};

    void addPayment(ScheduledCommitmentPayment p) {
      final m = _monthStart(p.dueDate);
      if (!m.isBefore(startMonth) && m.isBefore(endMonthExclusive)) {
        (byMonth[m] ??= []).add(p);
      } else if (includeCurrentMonth &&
          m.isBefore(startMonth) &&
          p.remainingAmountSen > 0) {
        // Still-unpaid obligation from earlier in the active pay cycle rolls
        // into the current month summary so totals and running balances stay exact.
        (byMonth[startMonth] ??= []).add(p);
      }
      final dayKey = DateTime(p.dueDate.year, p.dueDate.month, p.dueDate.day);
      (byDay[dayKey] ??= []).add(p);
    }

    for (final p in matchingFinitePayments) {
      addPayment(p);
    }
    for (final p in matchingBillPayments) {
      addPayment(p);
    }

    // Sort day buckets deterministically.
    for (final list in byDay.values) {
      list.sort((a, b) {
        final dateCmp = a.dueDate.compareTo(b.dueDate);
        if (dateCmp != 0) return dateCmp;
        return a.commitment.title.compareTo(b.commitment.title);
      });
    }

    // Build month summaries with running remaining balance after each month.
    final months = <MonthlyCommitmentForecast>[];
    var runningFiniteBalance = totalMatchingFiniteBalance;
    // Subtract any unpaid finite payments occurring strictly before startMonth
    // (only relevant when includeCurrentMonth is false).
    if (!includeCurrentMonth) {
      for (final p in matchingFinitePayments) {
        if (_monthStart(p.dueDate).isBefore(startMonth)) {
          runningFiniteBalance = max(
            0,
            runningFiniteBalance - p.remainingAmountSen,
          );
        }
      }
    }

    MonthlyCommitmentForecast? peakMonth;

    for (var i = 0; i < effectiveHorizon; i++) {
      final month = DateTime(startMonth.year, startMonth.month + i, 1);
      final list = List<ScheduledCommitmentPayment>.of(
        byMonth[month] ?? const [],
      )..sort((a, b) {
        final dateCmp = a.dueDate.compareTo(b.dueDate);
        if (dateCmp != 0) return dateCmp;
        return a.commitment.title.compareTo(b.commitment.title);
      });

      var totalScheduled = 0;
      var totalPaid = 0;
      var totalRemainingDue = 0;
      var spayRemaining = 0;
      var loansRemaining = 0;
      var billsRemaining = 0;
      var finitePaidDownThisMonth = 0;
      final finishing = <ScheduledCommitmentPayment>[];

      for (final p in list) {
        totalScheduled += p.scheduledAmountSen;
        totalPaid += p.paidAmountSen;
        totalRemainingDue += p.remainingAmountSen;
        if (p.isSpayLater) {
          spayRemaining += p.remainingAmountSen;
          finitePaidDownThisMonth += p.remainingAmountSen;
        } else if (p.isBill) {
          billsRemaining += p.remainingAmountSen;
        } else {
          loansRemaining += p.remainingAmountSen;
          finitePaidDownThisMonth += p.remainingAmountSen;
        }
        if (p.isFinalInstalment && !p.isBill && !p.isPaid) {
          finishing.add(p);
        }
      }

      runningFiniteBalance = max(
        0,
        runningFiniteBalance - finitePaidDownThisMonth,
      );

      final summary = MonthlyCommitmentForecast(
        month: month,
        payments: list,
        totalScheduledSen: totalScheduled,
        totalPaidSen: totalPaid,
        totalRemainingDueSen: totalRemainingDue,
        spayLaterRemainingDueSen: spayRemaining,
        loansRemainingDueSen: loansRemaining,
        billsRemainingDueSen: billsRemaining,
        remainingFiniteBalanceAfterMonthSen: runningFiniteBalance,
        finishingPayments: finishing,
      );
      months.add(summary);

      if (summary.totalRemainingDueSen > 0 &&
          (peakMonth == null ||
              summary.totalRemainingDueSen > peakMonth.totalRemainingDueSen)) {
        peakMonth = summary;
      }
    }

    return CommitmentForecastResult(
      filter: filter,
      months: months,
      totalRemainingFiniteBalanceSen: totalMatchingFiniteBalance,
      spayLaterRemainingBalanceSen: spayLaterBalance,
      loansRemainingBalanceSen: loansBalance,
      monthlyRecurringBillsSen: monthlyBills,
      activeFiniteCount: activeFiniteCount,
      activeSpayLaterCount: activeSpayCount,
      lastFinitePaymentMonth: lastFinitePaymentMonth,
      clearMonth: clearMonth,
      peakMonth: peakMonth,
      paymentsByDay: byDay,
    );
  }

  /// Returns all scheduled commitment payments falling in a specific calendar
  /// [month], useful when navigating to arbitrary months in the Calendar UI.
  static List<ScheduledCommitmentPayment> paymentsForMonth({
    required DateTime month,
    required DateTime now,
    required PayCycle cycle,
    required CycleBudget budget,
    required List<CommitmentsTableData> commitments,
    CommitmentForecastFilter filter = CommitmentForecastFilter.all,
  }) {
    final targetMonth = DateTime(month.year, month.month, 1);
    final currentMonth = DateTime(now.year, now.month, 1);
    final cycleStartMonth = _monthStart(cycle.start);
    if (targetMonth.isBefore(cycleStartMonth)) {
      // Earlier past months rely on actual recorded commitment payments in Expenses.
      return const [];
    }
    final offset = max(0, _monthDiff(currentMonth, targetMonth));
    final result = build(
      now: now,
      cycle: cycle,
      budget: budget,
      commitments: commitments,
      filter: filter,
      horizonMonths: (offset + 1).clamp(1, 60),
      includeCurrentMonth: true,
    );
    final nextMonth = DateTime(targetMonth.year, targetMonth.month + 1, 1);
    final matched = <ScheduledCommitmentPayment>[];
    for (final entry in result.paymentsByDay.entries) {
      if (!entry.key.isBefore(targetMonth) && entry.key.isBefore(nextMonth)) {
        matched.addAll(entry.value);
      }
    }
    matched.sort((a, b) {
      final dateCmp = a.dueDate.compareTo(b.dueDate);
      if (dateCmp != 0) return dateCmp;
      return a.commitment.title.compareTo(b.commitment.title);
    });
    return matched;
  }
}
