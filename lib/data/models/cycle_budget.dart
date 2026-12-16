import 'dart:math';
import '../../domain/engine/pay_cycle.dart';
import '../local/app_database.dart';

class DuePayment {
  final CommitmentsTableData item;
  final DateTime date;
  final int amount, paid;
  int get left => amount - paid;
  String get status =>
      left == 0
          ? 'Paid'
          : paid > 0
          ? 'Part paid'
          : 'Due';
  DuePayment(this.item, this.date, this.amount, this.paid);
}

/// Aggregates recorded outflows independently of the limited recent activity list.
class CycleBudget {
  final List<DuePayment> due = [];
  int flexibleSpent = 0;
  int fixed = 0;
  int debt = 0;
  int get reserved => due.fold(0, (sum, d) => sum + d.left);
  int outstanding(int id) =>
      due.where((d) => d.item.id == id).fold(0, (sum, d) => sum + d.left);

  CycleBudget(
    PayCycle cycle,
    DateTime now,
    List<CommitmentsTableData> items,
    Iterable<ExpensesTableData> expenses, {
    Map<int, int> previousSchedule = const {},
  }) {
    final unpaid = Map<int, int>.of(previousSchedule);
    final paid = <int, int>{};
    for (final e in expenses) {
      if (e.date.isBefore(cycle.start) &&
          !e.date.isBefore(cycle.previous) &&
          e.isCommitmentPayment &&
          unpaid.containsKey(e.commitmentId)) {
        unpaid[e.commitmentId!] = max(0, unpaid[e.commitmentId]! - e.amountSen);
      }
      if (!cycle.contains(e.date) || e.date.isAfter(now)) continue;
      if (e.isCommitmentPayment && e.commitmentId != null) {
        paid.update(
          e.commitmentId!,
          (n) => n + e.amountSen,
          ifAbsent: () => e.amountSen,
        );
      } else {
        flexibleSpent += e.amountSen;
      }
    }
    for (final c in items) {
      final bill = c.type == 'bill';
      var remainingPaid = paid.remove(c.id) ?? 0;
      if (!c.isActive && remainingPaid == 0) continue;
      var balance =
          (c.isActive && bill)
              ? null
              : (c.isActive ? c.remainingAmountSen : 0) + remainingPaid;
      if (!bill && c.isActive) {
        debt += min(c.monthlyPaymentSen, c.remainingAmountSen);
      }
      // Apply payments to the oldest open amount first. Never infer arrears
      // for a cycle without a recorded schedule, including a legacy import.
      final carried = unpaid[c.id] ?? 0;
      final scheduled = [
        if (carried > 0) (cycle.previous, carried),
        for (final date in cycle.dueDates(c.dueDayOfMonth))
          (date, c.monthlyPaymentSen),
      ];
      for (final (date, cost) in scheduled) {
        final amount = min(cost, balance ?? cost);
        if (amount <= 0) break;
        final applied = min(remainingPaid, amount);
        due.add(DuePayment(c, date, amount, applied));
        fixed += amount;
        remainingPaid -= applied;
        if (balance != null) balance -= amount;
      }
      flexibleSpent += remainingPaid;
    }
    flexibleSpent += paid.values.fold<int>(0, (a, b) => a + b);
    due.sort((a, b) => a.date.compareTo(b.date));
  }
}
