import 'dart:math';
import '../../domain/engine/pay_cycle.dart';
import '../local/app_database.dart';

/// Older backups store a monthly due day and the time the purchase was added.
/// Anchor the first instalment to that entry, never to the day the app opens.
extension CommitmentSchedule on CommitmentsTableData {
  static DateTime firstSpayLaterDue(DateTime entry, int day) {
    final local = entry.toLocal();
    final candidate = PayCycle.dayInMonth(local.year, local.month, day);
    return candidate.isAfter(local)
        ? candidate
        : PayCycle.dayInMonth(local.year, local.month + 1, day);
  }

  static DateTime firstDueAfterStatement(
    DateTime posted, {
    required int statementDay,
    required int dueDay,
  }) {
    final local = posted.toLocal();
    final p = DateTime(local.year, local.month, local.day);
    var stmt = PayCycle.dayInMonth(p.year, p.month, statementDay);
    if (!stmt.isAfter(p)) {
      stmt = PayCycle.dayInMonth(p.year, p.month + 1, statementDay);
    }
    var due = PayCycle.dayInMonth(stmt.year, stmt.month, dueDay);
    if (!due.isAfter(stmt)) {
      due = PayCycle.dayInMonth(stmt.year, stmt.month + 1, dueDay);
    }
    return due;
  }

  static List<DateTime> schedule(
    DateTime first,
    int dueDay,
    int count, {
    int skip = 0,
  }) {
    if (count <= 0) return const [];
    return List.generate(
      count,
      (i) => PayCycle.dayInMonth(first.year, first.month + skip + i, dueDay),
    );
  }

  DateTime? get firstDue {
    if (firstDueDate != null) {
      final l = firstDueDate!.toLocal();
      return PayCycle.dayInMonth(l.year, l.month, dueDayOfMonth);
    }
    return type.toLowerCase() == 'spaylater'
        ? firstSpayLaterDue(createdAt, dueDayOfMonth)
        : null;
  }

  Iterable<DateTime> dueDatesIn(PayCycle cycle) {
    final first = firstDue;
    final dates = cycle.dueDates(dueDayOfMonth);
    return first == null ? dates : dates.where((d) => !d.isBefore(first));
  }
}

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
  final PayCycle cycle;
  final List<DuePayment> due = [];
  int flexibleSpent = 0;
  int fixed = 0;
  int debt = 0;
  int get reserved => due.fold(0, (sum, d) => sum + d.left);
  int outstanding(int id) =>
      due.where((d) => d.item.id == id).fold(0, (sum, d) => sum + d.left);

  CycleBudget(
    this.cycle,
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
      // A saved schedule from 1.7.5 may include a date before this purchase.
      final first = c.firstDue;
      final carried =
          first != null && !first.isBefore(cycle.start) ? 0 : unpaid[c.id] ?? 0;
      final scheduled = [
        if (carried > 0) (cycle.previous, carried),
        for (final date in c.dueDatesIn(cycle)) (date, c.monthlyPaymentSen),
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
