import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../local/app_database.dart';

import '../models/expense_with_category.dart';
import '../repositories/profile_repository.dart';
import '../repositories/expense_repository.dart';
import '../repositories/commitment_repository.dart';
import '../repositories/checklist_repository.dart';
import '../repositories/account_repository.dart';
import '../models/transfer_with_accounts.dart';

import '../repositories/daily_plan_repository.dart';
import '../repositories/tax_repository.dart';

/// Singleton instance of AppDatabase.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(databaseProvider));
});

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return ExpenseRepository(ref.watch(databaseProvider));
});

final commitmentRepositoryProvider = Provider<CommitmentRepository>((ref) {
  return CommitmentRepository(ref.watch(databaseProvider));
});

final checklistRepositoryProvider = Provider<ChecklistRepository>((ref) {
  return ChecklistRepository(ref.watch(databaseProvider));
});

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(ref.watch(databaseProvider));
});

final dailyPlanRepositoryProvider = Provider<DailyPlanRepository>((ref) {
  return DailyPlanRepository(ref.watch(databaseProvider));
});

final taxRepositoryProvider = Provider<TaxRepository>((ref) {
  return TaxRepository(ref.watch(databaseProvider));
});

/// Selected Year of Assessment (Tahun Taksiran) for LHDN Form BE.
class SelectedTaxYearNotifier extends Notifier<int> {
  @override
  int build() => DateTime.now().year;

  void setYear(int year) => state = year;
}

final selectedTaxYearProvider = NotifierProvider<SelectedTaxYearNotifier, int>(
  SelectedTaxYearNotifier.new,
);

final taxYearProfileStreamProvider = StreamProvider<TaxYearProfileData>((ref) {
  final year = ref.watch(selectedTaxYearProvider);
  return ref.watch(taxRepositoryProvider).watchTaxYearProfile(year);
});

final taxReceiptClaimsStreamProvider =
    StreamProvider<List<TaxReceiptClaimData>>((ref) {
      final year = ref.watch(selectedTaxYearProvider);
      return ref.watch(taxRepositoryProvider).watchReceiptClaims(year);
    });

final userProfileStreamProvider = StreamProvider<UserProfileTableData>((ref) {
  return ref.watch(profileRepositoryProvider).watchProfile();
});

final categoriesStreamProvider =
    StreamProvider<List<ExpenseCategoriesTableData>>((ref) {
      return ref.watch(expenseRepositoryProvider).watchCategories();
    });

final recentExpensesStreamProvider = Provider(
  (ref) => ref
      .watch(allExpensesStreamProvider)
      .whenData((rows) => rows.take(50).toList()),
);

final allExpensesStreamProvider = StreamProvider<List<ExpenseWithCategory>>((
  ref,
) {
  return ref.watch(expenseRepositoryProvider).watchAllExpenses();
});

final cycleExpensesStreamProvider = StreamProvider.family<
  List<ExpenseWithCategory>,
  DateTime
>((ref, cycleStart) {
  return ref.watch(expenseRepositoryProvider).watchExpensesSince(cycleStart);
});

final cycleSpentStreamProvider = StreamProvider.family<int, DateTime>((
  ref,
  cycleStart,
) {
  return ref.watch(expenseRepositoryProvider).watchTotalSpentSince(cycleStart);
});

final activeCommitmentsStreamProvider = Provider(
  (ref) => ref
      .watch(commitmentsProvider)
      .whenData(
        (all) =>
            all.where((c) => c.isActive).toList()
              ..sort((a, b) => a.dueDayOfMonth.compareTo(b.dueDayOfMonth)),
      ),
);

final checklistStreamProvider = StreamProvider<List<ChecklistItemsTableData>>((
  ref,
) {
  return ref.watch(checklistRepositoryProvider).watchChecklistItems();
});

final accountsStreamProvider = StreamProvider<List<AccountsTableData>>((ref) {
  return ref.watch(accountRepositoryProvider).watchAccounts();
});

final liquidAccountsStreamProvider = StreamProvider<List<AccountsTableData>>((
  ref,
) {
  return ref.watch(accountRepositoryProvider).watchLiquidAccounts();
});

final totalMoneyOnHandStreamProvider = StreamProvider<int>((ref) {
  return ref.watch(accountRepositoryProvider).watchTotalLiquidBalanceSen();
});

final recentTransfersStreamProvider =
    StreamProvider<List<TransferWithAccounts>>((ref) {
      return ref.watch(accountRepositoryProvider).watchRecentTransfers();
    });

final allTransfersStreamProvider = StreamProvider<List<TransferWithAccounts>>((
  ref,
) {
  return ref
      .watch(accountRepositoryProvider)
      .watchRecentTransfers(limit: null);
});

final todayPlanStreamProvider = StreamProvider<DailySpendingPlansTableData?>((
  ref,
) {
  final now = DateTime.now();
  return ref.watch(dailyPlanRepositoryProvider).watchPlanForDate(now);
});

final dailyPlansRangeStreamProvider = StreamProvider.family<
  List<DailySpendingPlansTableData>,
  ({int startMs, int endMs})
>((ref, range) {
  return ref
      .watch(dailyPlanRepositoryProvider)
      .watchPlansForRange(
        DateTime.fromMillisecondsSinceEpoch(range.startMs),
        DateTime.fromMillisecondsSinceEpoch(range.endMs),
      );
});

final commitmentsProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.commitmentsTable).watch();
});
