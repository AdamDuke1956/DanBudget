import 'dart:math';
import 'package:danbudget/core/utils/commitment_labels.dart';
import 'package:danbudget/domain/engine/commitment_classifier.dart';
import 'package:danbudget/domain/engine/pay_cycle.dart';
import '../models/cycle_budget.dart';
import 'expense_repository.dart';
import 'package:drift/drift.dart';
import '../local/app_database.dart';

class CommitmentRepository {
  final AppDatabase _db;

  CommitmentRepository(this._db);

  /// Watch all active commitments.
  Stream<List<CommitmentsTableData>> watchActiveCommitments() {
    return (_db.select(_db.commitmentsTable)
          ..where((t) => t.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.dueDayOfMonth)]))
        .watch();
  }

  /// Get all active commitments once.
  Future<List<CommitmentsTableData>> getActiveCommitments() {
    return (_db.select(_db.commitmentsTable)
          ..where((t) => t.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.dueDayOfMonth)]))
        .get();
  }

  /// Add a new commitment.
  Future<int> addCommitment({
    required String title,
    required String type,
    required int totalAmountSen,
    required int monthlyPaymentSen,
    required int remainingAmountSen,
    double interestRateAnnual = 0.0,
    int totalTenureMonths = 12,
    int remainingTenureMonths = 12,
    int dueDayOfMonth = 1,
    DateTime? firstDueDate,
  }) {
    final isBill = CommitmentClassifier.isRecurringBillType(type);
    return _db
        .into(_db.commitmentsTable)
        .insert(
          CommitmentsTableCompanion.insert(
            title: title,
            type: isBill ? 'bill' : type,
            totalAmountSen: isBill ? 0 : totalAmountSen,
            monthlyPaymentSen: monthlyPaymentSen,
            remainingAmountSen: isBill ? 0 : remainingAmountSen,
            interestRateAnnual: Value(isBill ? 0.0 : interestRateAnnual),
            totalTenureMonths: Value(isBill ? 0 : totalTenureMonths),
            remainingTenureMonths: Value(isBill ? 0 : remainingTenureMonths),
            dueDayOfMonth: Value(dueDayOfMonth),
            firstDueDate: Value(firstDueDate),
          ),
        );
  }

  /// Re-read the schedule inside the transaction so two confirmations cannot
  /// both consume the same instalment.
  Future<void> recordPayment({
    required int commitmentId,
    required int accountId,
    required int paymentAmountSen,
    required DateTime date,
    bool settle = false,
  }) => _db.transaction(() async {
    final c =
        await (_db.select(_db.commitmentsTable)
          ..where((t) => t.id.equals(commitmentId))).getSingle();
    final account =
        await (_db.select(_db.accountsTable)
          ..where((t) => t.id.equals(accountId))).getSingle();
    final bill = c.type == 'bill';
    if (!account.isLiquidOnHand ||
        !c.isActive ||
        paymentAmountSen <= 0 ||
        (settle && bill)) {
      throw StateError('Invalid payment');
    }
    final profile = await _db.select(_db.userProfileTable).getSingle();
    final settings =
        await _db.customSelect('SELECT * FROM planning').getSingle();
    DateTime? readDate(String key) {
      final value = settings.readNullable<int>(key);
      return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
    }

    final cycle = PayCycle.at(
      date,
      profile.paydayDayOfMonth,
      replaced: readDate('regular_date'),
      replacement: readDate('moved_date'),
    );
    final entries =
        await (_db.select(_db.expensesTable)..where(
          (e) =>
              e.commitmentId.equals(c.id) &
              e.date.isBiggerOrEqualValue(cycle.previous),
        )).get();
    final previous =
        await _db
            .customSelect(
              'SELECT scheduled FROM cycle_dues WHERE start=? AND commitment_id=?',
              variables: [
                Variable.withInt(cycle.previous.millisecondsSinceEpoch),
                Variable.withInt(c.id),
              ],
            )
            .getSingleOrNull();
    final due =
        CycleBudget(
          cycle,
          date,
          [c],
          entries,
          previousSchedule: {
            if (previous != null) c.id: previous.read<int>('scheduled'),
          },
        ).due.where((d) => d.left > 0).firstOrNull;
    if (settle
        ? paymentAmountSen != c.remainingAmountSen
        : due == null || paymentAmountSen > due.left) {
      throw StateError('Payment no longer matches amount due');
    }
    final balance = bill ? 0 : c.remainingAmountSen - paymentAmountSen;
    final months =
        bill
            ? c.remainingTenureMonths
            : balance == 0
            ? 0
            : max(
              1,
              c.remainingTenureMonths - (paymentAmountSen == due?.left ? 1 : 0),
            );
    if (!bill) {
      await (_db.update(_db.commitmentsTable)
        ..where((t) => t.id.equals(c.id))).write(
        CommitmentsTableCompanion(
          remainingAmountSen: Value(balance),
          remainingTenureMonths: Value(months),
          isActive: Value(balance > 0),
        ),
      );
    }
    final id = await ExpenseRepository(_db).addExpense(
      amountSen: paymentAmountSen,
      categoryId: 'bills',
      date: date,
      accountId: accountId,
      isCommitmentPayment: true,
      commitmentId: c.id,
      note:
          '${settle
              ? "Early settlement"
              : bill
              ? "Bill"
              : "Instalment"} for ${CommitmentLabels.display(c)}',
    );
    await _db.customStatement('INSERT INTO payment_history VALUES (?,?,?,?)', [
      id,
      c.remainingTenureMonths,
      c.remainingAmountSen,
      months,
    ]);
  });

  Future<void> reversePayment(int id) => _db.transaction(() async {
    final e =
        await (_db.select(_db.expensesTable)
          ..where((t) => t.id.equals(id))).getSingle();
    if (!e.isCommitmentPayment ||
        e.accountId == null ||
        e.commitmentId == null) {
      throw StateError('Unlinked payment');
    }
    final history =
        await _db
            .customSelect(
              'SELECT * FROM payment_history WHERE expense_id=?',
              variables: [Variable.withInt(id)],
            )
            .getSingle();
    final c =
        await (_db.select(_db.commitmentsTable)
          ..where((t) => t.id.equals(e.commitmentId!))).getSingle();
    final before = history.read<int>('balance_before');
    if (c.type != 'bill') {
      if (c.remainingAmountSen != before - e.amountSen ||
          c.remainingTenureMonths != history.read<int>('months_after')) {
        throw StateError(
          'Reverse newer payments first or check edited loan details',
        );
      }
      await (_db.update(_db.commitmentsTable)
        ..where((t) => t.id.equals(c.id))).write(
        CommitmentsTableCompanion(
          remainingAmountSen: Value(before),
          remainingTenureMonths: Value(history.read<int>('months_before')),
          isActive: const Value(true),
        ),
      );
    }
    final account =
        await (_db.select(_db.accountsTable)
          ..where((a) => a.id.equals(e.accountId!))).getSingle();
    await (_db.update(_db.accountsTable)
      ..where((a) => a.id.equals(account.id))).write(
      AccountsTableCompanion(
        balanceSen: Value(account.balanceSen + e.amountSen),
        updatedAt: Value(DateTime.now()),
      ),
    );
    await _db.customStatement(
      'DELETE FROM payment_history WHERE expense_id=?',
      [id],
    );
    await _db.customStatement('DELETE FROM alert_matches WHERE expense_id=?', [
      id,
    ]);
    await (_db.delete(_db.expensesTable)..where((t) => t.id.equals(id))).go();
  });

  Future<void> setBillActive(int id, bool active) async {
    await (_db.update(_db.commitmentsTable)..where(
      (c) => c.id.equals(id) & c.type.equals('bill'),
    )).write(CommitmentsTableCompanion(isActive: Value(active)));
  }

  Future<void> setFirstDueDate(int id, DateTime? date) async {
    await (_db.update(_db.commitmentsTable)
      ..where((t) => t.id.equals(id))).write(
      CommitmentsTableCompanion(firstDueDate: Value(date)),
    );
  }

  /// Convert an existing commitment into a recurring monthly necessity (`bill`)
  /// with zeroed-out finite debt balance, tenure, and interest fields.
  Future<bool> convertToRecurringNecessity(int id) async {
    final rows = await (_db.update(_db.commitmentsTable)
      ..where((t) => t.id.equals(id))).write(
      const CommitmentsTableCompanion(
        type: Value('bill'),
        totalAmountSen: Value(0),
        remainingAmountSen: Value(0),
        totalTenureMonths: Value(0),
        remainingTenureMonths: Value(0),
        interestRateAnnual: Value(0.0),
        isActive: Value(true),
      ),
    );
    return rows > 0;
  }

  /// Update an existing commitment's details.
  Future<bool> updateCommitment({
    required int id,
    required String title,
    required String type,
    required int totalAmountSen,
    required int monthlyPaymentSen,
    required int remainingAmountSen,
    double interestRateAnnual = 0.0,
    int totalTenureMonths = 12,
    int remainingTenureMonths = 12,
    int dueDayOfMonth = 1,
    DateTime? firstDueDate,
    bool isActive = true,
  }) async {
    final isBill = CommitmentClassifier.isRecurringBillType(type);
    final rows = await (_db.update(_db.commitmentsTable)
      ..where((t) => t.id.equals(id))).write(
      CommitmentsTableCompanion(
        title: Value(title),
        type: Value(isBill ? 'bill' : type),
        totalAmountSen: Value(isBill ? 0 : totalAmountSen),
        monthlyPaymentSen: Value(monthlyPaymentSen),
        remainingAmountSen: Value(isBill ? 0 : remainingAmountSen),
        interestRateAnnual: Value(isBill ? 0.0 : interestRateAnnual),
        totalTenureMonths: Value(isBill ? 0 : totalTenureMonths),
        remainingTenureMonths: Value(isBill ? 0 : remainingTenureMonths),
        dueDayOfMonth: Value(dueDayOfMonth),
        firstDueDate: Value(firstDueDate),
        isActive: Value(isActive),
      ),
    );
    return rows > 0;
  }

  /// Delete or mark commitment as inactive.
  Future<int> deleteCommitment(int id) {
    return _db.transaction(() async {
      final linked =
          await (_db.select(_db.expensesTable)
                ..where((e) => e.commitmentId.equals(id))
                ..limit(1))
              .getSingleOrNull();
      if (linked != null) {
        return (_db.update(_db.commitmentsTable)..where(
          (t) => t.id.equals(id),
        )).write(const CommitmentsTableCompanion(isActive: Value(false)));
      }
      return (_db.delete(_db.commitmentsTable)
        ..where((t) => t.id.equals(id))).go();
    });
  }
}
