import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/ledger.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/automation_providers.dart';
import '../../../data/providers/database_providers.dart';
import '../../expenses/widgets/add_expense_sheet.dart';

final allTransfersProvider = StreamProvider.autoDispose(
  (ref) =>
      ref.watch(accountRepositoryProvider).watchRecentTransfers(limit: null),
);
final _inflows = StreamProvider.autoDispose(
  (ref) => ref
      .watch(pendingTransactionRepositoryProvider)
      .watchRecentInflows(limit: -1),
);
final _changes = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return db
      .customSelect(
        'SELECT * FROM balance_changes ORDER BY recorded',
        readsFrom: {db.accountsTable},
      )
      .watch();
});
final _refunds = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return db
      .customSelect('SELECT * FROM refund_links', readsFrom: {db.expensesTable})
      .watch();
});

class AccountTimeline extends ConsumerWidget {
  const AccountTimeline(this.account, {super.key});
  final AccountsTableData account;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenses = ref.watch(allExpensesStreamProvider);
    final changes = ref.watch(_changes);
    final transfers = ref.watch(allTransfersProvider);
    final incoming = ref.watch(_inflows);
    final refunds = ref.watch(_refunds);
    for (final part in [expenses, changes, transfers, incoming, refunds]) {
      if (part.hasError) return const Text('Couldn’t load account activity.');
      if (!part.hasValue) return const LinearProgressIndicator();
    }
    final id = account.id;
    final format = DateFormat('d MMM yyyy, HH:mm');
    final rows = <({DateTime date, Widget row})>[];
    void add(
      DateTime date,
      String title,
      int delta, {
      VoidCallback? tap,
      String? detail,
    }) {
      rows.add((
        date: date,
        row: LedgerRow(
          title,
          '${delta < 0 ? "−" : "+"}${Money(delta.abs()).formatted}',
          detail: [format.format(date), if (detail != null) detail].join(' · '),
          onTap: tap,
        ),
      ));
    }

    final records = expenses.requireValue;
    for (final e in records.where((e) => e.expense.accountId == id)) {
      add(
        e.expense.date,
        e.expense.note ?? e.category.name,
        -e.expense.amountSen,
        tap: () => AddExpenseSheet.edit(context, e),
      );
    }
    for (final t in transfers.requireValue) {
      final from = t.transfer.fromAccountId == id;
      if (from || t.transfer.toAccountId == id) {
        add(
          t.transfer.date,
          from ? 'To ${t.toAccount?.name}' : 'From ${t.fromAccount?.name}',
          (from ? -1 : 1) * t.transfer.amountSen,
          detail: 'Transfer',
        );
      }
    }
    for (final i in incoming.requireValue.where((i) => i.accountId == id)) {
      final refund = i.sourceType == 'refund';
      final link =
          refunds.requireValue
              .where((e) => e.read<int>('inflow_id') == i.id)
              .firstOrNull;
      final original =
          records
              .where((e) => e.expense.id == link?.read<int>('expense_id'))
              .firstOrNull;
      add(
        i.date,
        i.note ?? (refund ? 'Refund' : 'Money in'),
        i.amountSen,
        detail:
            !refund
                ? null
                : original == null
                ? 'Link to a purchase'
                : 'Refund · ${original.expense.note ?? original.category.name}',
        tap:
            !refund
                ? null
                : () async {
                  final db = ref.read(databaseProvider);
                  final selected = await showDialog<int>(
                    context: context,
                    builder:
                        (context) => SimpleDialog(
                          title: const Text('Link refund to purchase'),
                          children: [
                            if (original != null)
                              SimpleDialogOption(
                                onPressed: () => Navigator.pop(context, 0),
                                child: const Text('Unlink'),
                              ),
                            for (final e in records.where(
                              (e) =>
                                  !e.expense.isCommitmentPayment &&
                                  e.expense.amountSen >= i.amountSen &&
                                  !e.expense.date.isAfter(i.date),
                            ))
                              SimpleDialogOption(
                                onPressed:
                                    () => Navigator.pop(context, e.expense.id),
                                child: Text(
                                  '${e.expense.note ?? e.category.name} · ${Money(e.expense.amountSen).formatted}\n${format.format(e.expense.date)}',
                                ),
                              ),
                            SimpleDialogOption(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Cancel'),
                            ),
                          ],
                        ),
                  );
                  if (selected == null) return;
                  if (selected == 0) {
                    await db.customStatement(
                      'DELETE FROM refund_links WHERE inflow_id=?',
                      [i.id],
                    );
                  } else {
                    await db.customStatement(
                      'INSERT OR REPLACE INTO refund_links VALUES (?,?)',
                      [i.id, selected],
                    );
                  }
                  if (context.mounted) ref.invalidate(_refunds);
                },
      );
    }
    final corrections = changes.requireValue.where(
      (r) => r.read<int>('account_id') == id,
    );
    for (final c in corrections) {
      add(
        DateTime.fromMillisecondsSinceEpoch(c.read<int>('recorded')),
        c.read<String>('reason'),
        c.read<int>('delta'),
        detail: 'Balance ${Money(c.read<int>('balance')).formatted}',
      );
    }
    rows.sort((a, b) => b.date.compareTo(a.date));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const LedgerHeading('Account activity'),
        if (corrections.isEmpty)
          const Text(
            'Earlier activity may be incomplete. Update the balance to set a starting point.',
          )
        else
          Text(
            'First verified · ${Money(corrections.first.read<int>('balance')).formatted} on ${format.format(DateTime.fromMillisecondsSinceEpoch(corrections.first.read<int>('recorded')))}. Earlier activity may be incomplete.',
          ),
        LedgerRow('Current balance', Money(account.balanceSen).formatted),
        for (final row in rows) row.row,
      ],
    );
  }
}
