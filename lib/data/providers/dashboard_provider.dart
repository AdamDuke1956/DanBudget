import 'planning_provider.dart';
import '../models/cycle_budget.dart';
import '../../domain/engine/pay_cycle.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/money.dart';
import '../../domain/engine/allocation_engine.dart';
import '../../domain/engine/debt_planner.dart';
import '../../domain/engine/employment_type.dart';
import '../../domain/engine/financial_health_score.dart';
import '../../domain/engine/net_salary_calculator.dart';
import '../../domain/engine/safe_to_spend_calculator.dart';
import '../local/app_database.dart';
import '../models/expense_with_category.dart';
import '../models/transfer_with_accounts.dart';
import 'database_providers.dart';

class DashboardState {
  final UserProfileTableData profile;
  final NetSalaryResult netSalary;
  final AllocationResult allocation;
  final SafeToSpendResult safeToSpend;
  final HealthScoreResult healthScore;
  final List<ExpenseWithCategory> recentExpenses;
  final List<CommitmentsTableData> activeCommitments;
  final List<AccountsTableData> accounts;
  final List<TransferWithAccounts> recentTransfers;
  final Money totalLiquidOnHand;
  final Money totalSpentThisCycle;
  final Money remainingFlexibleBudget;
  final PayCycle cycle;
  final CycleBudget budget;
  final Planning planning;
  int get savingsTarget =>
      planning.target ??
      allocation.needs.targetAmount.sen * profile.emergencyFundMonthsTarget;

  /// Parsed employment type of [profile].
  EmploymentType get employmentType =>
      EmploymentType.fromStorage(profile.employmentType);

  const DashboardState({
    required this.cycle,
    required this.budget,
    required this.planning,
    required this.profile,
    required this.netSalary,
    required this.allocation,
    required this.safeToSpend,
    required this.healthScore,
    required this.recentExpenses,
    required this.activeCommitments,
    required this.accounts,
    required this.recentTransfers,
    required this.totalLiquidOnHand,
    required this.totalSpentThisCycle,
    required this.remainingFlexibleBudget,
  });
}

final dashboardStateProvider = Provider<AsyncValue<DashboardState>>((ref) {
  final profileAsync = ref.watch(userProfileStreamProvider);
  final active = ref.watch(activeCommitmentsStreamProvider);
  final recent = ref.watch(recentExpensesStreamProvider);
  final commitmentsAsync = ref.watch(commitmentsProvider);
  final expensesAsync = ref.watch(allExpensesStreamProvider);
  final accountsAsync = ref.watch(accountsStreamProvider);
  final transfersAsync = ref.watch(recentTransfersStreamProvider);
  final todayPlanAsync = ref.watch(todayPlanStreamProvider);

  if (profileAsync is AsyncError) {
    return AsyncError(profileAsync.error!, profileAsync.stackTrace!);
  }
  if (commitmentsAsync is AsyncError) {
    return AsyncError(commitmentsAsync.error!, commitmentsAsync.stackTrace!);
  }
  if (expensesAsync is AsyncError) {
    return AsyncError(expensesAsync.error!, expensesAsync.stackTrace!);
  }
  if (accountsAsync is AsyncError) {
    return AsyncError(accountsAsync.error!, accountsAsync.stackTrace!);
  }
  if (transfersAsync is AsyncError) {
    return AsyncError(transfersAsync.error!, transfersAsync.stackTrace!);
  }

  if (profileAsync is AsyncLoading ||
      commitmentsAsync is AsyncLoading ||
      expensesAsync is AsyncLoading ||
      accountsAsync is AsyncLoading ||
      transfersAsync is AsyncLoading) {
    return const AsyncLoading();
  }

  final profile = profileAsync.value!;
  final now = DateTime.now();
  final planningAsync = ref.watch(planningProvider);
  if (planningAsync.hasError) {
    return AsyncError(planningAsync.error!, planningAsync.stackTrace!);
  }
  final planning = planningAsync.value;
  if (planning == null) return const AsyncLoading();
  final payday = profile.paydayDayOfMonth;
  final cycle = planning.cycle(now, payday);
  final all = commitmentsAsync.requireValue;
  final commitments = active.value ?? all.where((c) => c.isActive).toList();
  final expenses = expensesAsync.requireValue;
  final prior = ref.watch(previousScheduleProvider(cycle.previous));
  if (prior.hasError) return AsyncError(prior.error!, prior.stackTrace!);
  if (!prior.hasValue) return const AsyncLoading();
  final budget = CycleBudget(
    cycle,
    now,
    all,
    expenses.map((e) => e.expense),
    previousSchedule: prior.requireValue,
  );
  final recentExpenses = recent.value ?? expenses.take(50).toList();
  final accounts = accountsAsync.value ?? [];
  final recentTransfers = transfersAsync.value ?? [];

  final employmentType = EmploymentType.fromStorage(profile.employmentType);
  final netSalary = NetSalaryCalculator.calculate(
    grossSalary: Money(profile.grossSalarySen),
    allowances: Money(profile.fixedAllowanceSen),
    employmentType: employmentType,
    epfRate: profile.epfRate,
    hasSocso: profile.hasSocso,
    hasEis: profile.hasEis,
    isMalaysianCitizen: true,
  );

  final totalCommitments = Money(budget.fixed);
  final targetPreset = AllocationPreset.getPreset(
    presetKey: profile.budgetPreset,
    type: employmentType,
    customNeeds: profile.customNeedsRatio,
    customWants: profile.customWantsRatio,
    customSavings: profile.customSavingsRatio,
    customGiving: profile.customGivingRatio,
  );

  final allocation = AllocationEngine.calculate(
    netSalary: netSalary.netSalary,
    totalCommitments: totalCommitments,
    debtPayments: Money(budget.debt),
    employmentType: employmentType,
    targetPreset: targetPreset,
  );

  final int spentSen = budget.flexibleSpent;
  final totalSpent = Money(spentSen);

  final int totalLiquidSen = accounts
      .where((a) => a.isLiquidOnHand)
      .fold<int>(0, (sum, a) => sum + a.balanceSen);
  final totalLiquidOnHand = Money(totalLiquidSen);

  // Flexible budget = (Needs flexible + Wants) - spent this cycle
  final int flexibleCapSen =
      allocation.needs.flexibleAmount.sen + allocation.wants.targetAmount.sen;
  final int remainingSen =
      (flexibleCapSen - spentSen).clamp(0, double.infinity).toInt();
  final remainingFlexible = Money(remainingSen);

  final todayPlan = todayPlanAsync.asData?.value;

  final safeToSpend = SafeToSpendCalculator.calculate(
    remainingFlexibleBudget: remainingFlexible,
    cycle: cycle,
    unpaidCommitmentsBeforePayday: Money(budget.reserved),
    currentDate: now,
    paydayDayOfMonth: payday,
    liquidOnHand: planning.needsBalance ? null : totalLiquidOnHand,
    workdaysOnly: profile.workdaysOnlySafeToSpend,
    todayCustomTarget:
        todayPlan != null && todayPlan.targetAmountSen > 0
            ? Money(todayPlan.targetAmountSen)
            : null,
    todayWhatToSpendOn: todayPlan?.whatToSpendOn,
    todayReason: todayPlan?.reason,
    todayIsWorkday: todayPlan?.isWorkday,
  );

  final domainCommitments =
      commitments.where((c) => c.type != "bill").map((c) {
        final type = _mapCommitmentType(c.type);
        final monthsPaid = (c.totalTenureMonths - c.remainingTenureMonths)
            .clamp(0, 999);
        return CommitmentItem(
          id: c.id.toString(),
          name: c.title,
          type: type,
          monthlyAmount: Money(c.monthlyPaymentSen),
          totalTenureMonths: c.totalTenureMonths,
          monthsPaid: monthsPaid,
          totalOriginalAmount: Money(c.totalAmountSen),
          dueDayOfMonth: c.dueDayOfMonth,
        );
      }).toList();

  final healthScore = FinancialHealthEngine.evaluate(
    netSalary: netSalary.netSalary,
    totalCommitments: Money(budget.debt),
    emergencyTargetSen:
        planning.target ??
        allocation.needs.targetAmount.sen * profile.emergencyFundMonthsTarget,
    currentEmergencyFund: Money(profile.currentSavingsSen),
    monthlySavingsTarget: allocation.savings.targetAmount,
    activeCommitments: domainCommitments,
  );

  return AsyncData(
    DashboardState(
      cycle: cycle,
      budget: budget,
      planning: planning,
      profile: profile,
      netSalary: netSalary,
      allocation: allocation,
      safeToSpend: safeToSpend,
      healthScore: healthScore,
      recentExpenses: recentExpenses,
      activeCommitments: commitments,
      accounts: accounts,
      recentTransfers: recentTransfers,
      totalLiquidOnHand: totalLiquidOnHand,
      totalSpentThisCycle: totalSpent,
      remainingFlexibleBudget: remainingFlexible,
    ),
  );
});

CommitmentType _mapCommitmentType(String type) {
  switch (type.toLowerCase()) {
    case 'spaylater':
      return CommitmentType.spayLater;
    case 'sloan':
      return CommitmentType.sLoan;
    case 'car_loan':
      return CommitmentType.carLoan;
    case 'ptptn':
      return CommitmentType.ptptn;
    case 'mara':
      return CommitmentType.pinjamanMara;
    case 'credit_card':
      return CommitmentType.creditCard;
    case 'personal_loan':
      return CommitmentType.personalLoan;
    default:
      return CommitmentType.custom;
  }
}

/// Freeze the opening plan, while keeping the scheduled amounts up to date.
final cyclePlansProvider = FutureProvider.autoDispose.family<
  Map<int, Map<String, dynamic>>,
  int
>((ref, start) async {
  final db = ref.watch(databaseProvider);
  final dashboard = ref.watch(dashboardStateProvider).value;
  if (dashboard != null &&
      dashboard.cycle.start.millisecondsSinceEpoch == start) {
    final allocation = dashboard.allocation;
    await db.transaction(() async {
      final due = <int, int>{};
      for (final d in dashboard.budget.due) {
        due.update(d.item.id, (n) => n + d.amount, ifAbsent: () => d.amount);
      }
      await db.customStatement('DELETE FROM cycle_dues WHERE start=?', [start]);
      for (final item in due.entries) {
        await db.customStatement('INSERT INTO cycle_dues VALUES (?,?,?)', [
          start,
          item.key,
          item.value,
        ]);
      }
      await db.customStatement(
        'INSERT OR IGNORE INTO cycle_plans (start,flexible) VALUES (?,?)',
        [
          start,
          allocation.needs.flexibleAmount.sen +
              allocation.wants.targetAmount.sen,
        ],
      );
    });
  }
  final rows = await db.customSelect('SELECT * FROM cycle_plans').get();
  return {for (final row in rows) row.read<int>('start'): row.data};
});
