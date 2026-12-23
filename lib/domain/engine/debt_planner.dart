import '../../core/utils/money.dart';

enum CommitmentType {
  spayLater('SPayLater', 'Shopee Buy-Now-Pay-Later', 0.18), // ~1.5%/mo (~18% p.a.)
  sLoan('Shopee SLoan', 'Cash loan facility', 0.18), // ~18% p.a.
  carLoan('Car Loan', 'Hire Purchase', 0.035), // ~3.5% flat rate
  pinjamanMara('Pinjaman MARA', 'MARA Education Loan', 0.0), // Low / zero interest with rebates
  ptptn('PTPTN', 'Higher Education Fund', 0.01), // 1% Ujrah
  creditCard('Credit Card', 'Revolving credit balance', 0.15), // 15-18% p.a.
  personalLoan('Personal Loan', 'Bank personal financing', 0.08),
  custom('Other Commitment', 'User defined commitment', 0.0);

  const CommitmentType(this.displayName, this.subtitle, this.defaultAnnualRate);
  final String displayName;
  final String subtitle;
  final double defaultAnnualRate;
}

class CommitmentItem {
  const CommitmentItem({
    required this.id,
    required this.name,
    required this.type,
    required this.monthlyAmount,
    required this.totalTenureMonths,
    required this.monthsPaid,
    this.totalOriginalAmount,
    this.dueDayOfMonth = 1,
    this.interestRateAnnual,
    this.remainingAmountSen,
  });

  final String id;
  final String name;
  final CommitmentType type;
  final Money monthlyAmount;
  final int totalTenureMonths;
  final int monthsPaid;
  final Money? totalOriginalAmount;
  final int dueDayOfMonth;
  final double? interestRateAnnual;
  final int? remainingAmountSen;

  int get remainingMonths =>
      (totalTenureMonths - monthsPaid) > 0 ? (totalTenureMonths - monthsPaid) : 0;

  double get progressRatio =>
      totalTenureMonths > 0 ? (monthsPaid / totalTenureMonths).clamp(0.0, 1.0) : 1.0;

  double get effectiveAnnualRate =>
      interestRateAnnual ?? type.defaultAnnualRate;

  Money get remainingBalance =>
      remainingAmountSen != null
          ? Money(remainingAmountSen! > 0 ? remainingAmountSen! : 0)
          : Money(monthlyAmount.sen * remainingMonths);

  bool get isPaidOff =>
      remainingMonths == 0 ||
      (remainingAmountSen != null && remainingAmountSen! <= 0);
}

enum DebtPayoffStrategy { snowball, avalanche }

class DebtPayoffMilestone {
  const DebtPayoffMilestone({
    required this.order,
    required this.item,
    required this.baselineMonths,
    required this.payoffMonth,
    required this.payoffDate,
    required this.firstMonthPayment,
    required this.priorityReason,
  });

  final int order;
  final CommitmentItem item;
  final int baselineMonths;
  final int payoffMonth;
  final DateTime payoffDate;
  final Money firstMonthPayment;
  final String priorityReason;

  int get monthsSaved =>
      baselineMonths > payoffMonth ? baselineMonths - payoffMonth : 0;
}

class DebtPayoffPlan {
  const DebtPayoffPlan({
    required this.strategyName,
    required this.orderedCommitments,
    required this.totalRemainingDebt,
    required this.estimatedMonthsToDebtFree,
    required this.totalMonthlyCommitments,
    this.strategy = DebtPayoffStrategy.snowball,
    this.milestones = const [],
    this.baselineMonthsToDebtFree = 0,
    this.extraMonthlyPayment = Money.zero,
    this.totalMonthlyBudget = Money.zero,
    this.debtFreeDate,
    this.estimatedInterestCost = Money.zero,
    this.baselineEstimatedInterestCost = Money.zero,
  });

  final String strategyName;
  final List<CommitmentItem> orderedCommitments;
  final Money totalRemainingDebt;
  final int estimatedMonthsToDebtFree;
  final Money totalMonthlyCommitments;
  final DebtPayoffStrategy strategy;
  final List<DebtPayoffMilestone> milestones;
  final int baselineMonthsToDebtFree;
  final Money extraMonthlyPayment;
  final Money totalMonthlyBudget;
  final DateTime? debtFreeDate;
  final Money estimatedInterestCost;
  final Money baselineEstimatedInterestCost;

  int get monthsSaved =>
      baselineMonthsToDebtFree > estimatedMonthsToDebtFree
          ? baselineMonthsToDebtFree - estimatedMonthsToDebtFree
          : 0;

  Money get estimatedInterestSaved => Money(
    baselineEstimatedInterestCost.sen > estimatedInterestCost.sen
        ? baselineEstimatedInterestCost.sen - estimatedInterestCost.sen
        : 0,
  );

  int? get firstWinMonth =>
      milestones.isEmpty
          ? null
          : milestones.map((m) => m.payoffMonth).reduce((a, b) => a < b ? a : b);
}

abstract final class DebtPlanner {
  static const int _maxSimulationMonths = 600;

  /// Simulates a monthly rollover payoff schedule under [strategy].
  static DebtPayoffPlan calculate(
    List<CommitmentItem> activeItems, {
    required DebtPayoffStrategy strategy,
    Money extraMonthlyPayment = Money.zero,
    DateTime? startDate,
  }) {
    final strategyName = switch (strategy) {
      DebtPayoffStrategy.snowball => 'Debt Snowball (Smallest Balance First)',
      DebtPayoffStrategy.avalanche => 'Debt Avalanche (Highest Interest First)',
    };

    final extraSen = extraMonthlyPayment.sen > 0 ? extraMonthlyPayment.sen : 0;
    final clampedExtra = Money(extraSen);

    final active =
        activeItems
            .where((c) => !c.isPaidOff && c.remainingBalance.sen > 0)
            .toList();

    active.sort((a, b) {
      if (strategy == DebtPayoffStrategy.snowball) {
        final balCmp = a.remainingBalance.sen.compareTo(b.remainingBalance.sen);
        if (balCmp != 0) return balCmp;
        final rateCmp = b.effectiveAnnualRate.compareTo(a.effectiveAnnualRate);
        if (rateCmp != 0) return rateCmp;
        return a.name.compareTo(b.name);
      } else {
        final rateCmp = b.effectiveAnnualRate.compareTo(a.effectiveAnnualRate);
        if (rateCmp != 0) return rateCmp;
        final balCmp = a.remainingBalance.sen.compareTo(b.remainingBalance.sen);
        if (balCmp != 0) return balCmp;
        return a.name.compareTo(b.name);
      }
    });

    if (active.isEmpty) {
      return DebtPayoffPlan(
        strategyName: strategyName,
        strategy: strategy,
        orderedCommitments: const [],
        milestones: const [],
        totalRemainingDebt: Money.zero,
        estimatedMonthsToDebtFree: 0,
        baselineMonthsToDebtFree: 0,
        totalMonthlyCommitments: Money.zero,
        extraMonthlyPayment: clampedExtra,
        totalMonthlyBudget: clampedExtra,
        debtFreeDate: null,
        estimatedInterestCost: Money.zero,
        baselineEstimatedInterestCost: Money.zero,
      );
    }

    final start = startDate ?? DateTime.now();
    final baseMonth = DateTime(start.year, start.month, 1);
    final n = active.length;

    final balances = List<int>.filled(n, 0);
    final minPays = List<int>.filled(n, 0);
    final baselineMonthsList = List<int>.filled(n, 0);
    final payoffMonths = List<int>.filled(n, 0);
    final firstMonthPayments = List<int>.filled(n, 0);

    int totalDebtSen = 0;
    int totalMonthlySen = 0;
    int baselineMonthsToDebtFree = 0;
    int baselineInterestSen = 0;

    for (var i = 0; i < n; i++) {
      final item = active[i];
      final balanceSen = item.remainingBalance.sen;
      final minPay = item.monthlyAmount.sen > 0 ? item.monthlyAmount.sen : balanceSen;
      final baseMonths =
          item.monthlyAmount.sen <= 0
              ? 1
              : (balanceSen + item.monthlyAmount.sen - 1) ~/ item.monthlyAmount.sen;

      balances[i] = balanceSen;
      minPays[i] = minPay;
      baselineMonthsList[i] = baseMonths;

      totalDebtSen += balanceSen;
      totalMonthlySen += minPay;
      if (baseMonths > baselineMonthsToDebtFree) {
        baselineMonthsToDebtFree = baseMonths;
      }

      // Informational carrying-interest metric under minimum-only no-rollover schedule.
      final rate = item.effectiveAnnualRate;
      if (rate > 0) {
        var soloBal = balanceSen;
        for (var m = 1; m <= _maxSimulationMonths && soloBal > 0; m++) {
          baselineInterestSen += (soloBal * (rate / 12)).round();
          soloBal = soloBal > minPay ? soloBal - minPay : 0;
        }
      }
    }

    final totalMonthlyBudgetSen = totalMonthlySen + extraSen;
    int simulatedInterestSen = 0;
    int lastMonth = 0;

    for (var month = 1; month <= _maxSimulationMonths; month++) {
      var anyOpen = false;
      for (var i = 0; i < n; i++) {
        if (balances[i] > 0) {
          anyOpen = true;
          break;
        }
      }
      if (!anyOpen) break;

      lastMonth = month;

      // 1. Add informational monthly carrying interest for each open debt.
      for (var i = 0; i < n; i++) {
        final bal = balances[i];
        if (bal <= 0) continue;
        final rate = active[i].effectiveAnnualRate;
        if (rate > 0) {
          simulatedInterestSen += (bal * (rate / 12)).round();
        }
      }

      // 2. Start with the full monthly debt budget.
      var budgetLeft = totalMonthlyBudgetSen;

      // 3. Pay each open debt its minimum payment (or remaining balance if smaller).
      for (var i = 0; i < n; i++) {
        final bal = balances[i];
        if (bal <= 0) continue;
        final target = bal < minPays[i] ? bal : minPays[i];
        final paid = target < budgetLeft ? target : budgetLeft;
        balances[i] = bal - paid;
        budgetLeft -= paid;
        if (month == 1) {
          firstMonthPayments[i] += paid;
        }
      }

      // 4. Rollover pass: cascade leftover budget to highest-priority open debts.
      for (var i = 0; i < n && budgetLeft > 0; i++) {
        final bal = balances[i];
        if (bal <= 0) continue;
        final extraApplied = bal < budgetLeft ? bal : budgetLeft;
        balances[i] = bal - extraApplied;
        budgetLeft -= extraApplied;
        if (month == 1) {
          firstMonthPayments[i] += extraApplied;
        }
      }

      // 5. Record payoff month the first time each debt reaches 0.
      for (var i = 0; i < n; i++) {
        if (payoffMonths[i] == 0 && balances[i] == 0) {
          payoffMonths[i] = month;
        }
      }
    }

    for (var i = 0; i < n; i++) {
      if (payoffMonths[i] == 0) {
        payoffMonths[i] = _maxSimulationMonths;
      }
    }

    final estimatedMonthsToDebtFree = lastMonth;
    final debtFreeDate = DateTime(
      baseMonth.year,
      baseMonth.month + estimatedMonthsToDebtFree - 1,
      1,
    );

    final milestones = List<DebtPayoffMilestone>.generate(n, (i) {
      final item = active[i];
      final payoffMonth = payoffMonths[i];
      final priorityReason =
          strategy == DebtPayoffStrategy.snowball
              ? 'Smallest balance'
              : (item.effectiveAnnualRate > 0
                  ? '${(item.effectiveAnnualRate * 100).toStringAsFixed(1)}% p.a. rate'
                  : '0% rate · smallest balance');
      return DebtPayoffMilestone(
        order: i + 1,
        item: item,
        baselineMonths: baselineMonthsList[i],
        payoffMonth: payoffMonth,
        payoffDate: DateTime(baseMonth.year, baseMonth.month + payoffMonth - 1, 1),
        firstMonthPayment: Money(firstMonthPayments[i]),
        priorityReason: priorityReason,
      );
    });

    return DebtPayoffPlan(
      strategyName: strategyName,
      strategy: strategy,
      orderedCommitments: active,
      milestones: milestones,
      totalRemainingDebt: Money(totalDebtSen),
      estimatedMonthsToDebtFree: estimatedMonthsToDebtFree,
      baselineMonthsToDebtFree: baselineMonthsToDebtFree,
      totalMonthlyCommitments: Money(totalMonthlySen),
      extraMonthlyPayment: clampedExtra,
      totalMonthlyBudget: Money(totalMonthlyBudgetSen),
      debtFreeDate: debtFreeDate,
      estimatedInterestCost: Money(simulatedInterestSen),
      baselineEstimatedInterestCost: Money(baselineInterestSen),
    );
  }

  /// Simulates Debt Snowball strategy: pays off the smallest remaining balances first
  /// for quick psychological motivation for young adults.
  static DebtPayoffPlan calculateSnowball(
    List<CommitmentItem> activeItems, {
    Money extraMonthlyPayment = Money.zero,
    DateTime? startDate,
  }) => calculate(
    activeItems,
    strategy: DebtPayoffStrategy.snowball,
    extraMonthlyPayment: extraMonthlyPayment,
    startDate: startDate,
  );

  /// Simulates Debt Avalanche strategy: prioritizes highest interest/fee rate first
  /// (e.g. SPayLater / SLoan / Credit Card before PTPTN / MARA) to save the most money.
  static DebtPayoffPlan calculateAvalanche(
    List<CommitmentItem> activeItems, {
    Money extraMonthlyPayment = Money.zero,
    DateTime? startDate,
  }) => calculate(
    activeItems,
    strategy: DebtPayoffStrategy.avalanche,
    extraMonthlyPayment: extraMonthlyPayment,
    startDate: startDate,
  );
}
