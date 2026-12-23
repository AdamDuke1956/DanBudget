import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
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

  String _displayName(String? raw, String fallback) {
    final cleaned = cleanLabel(raw ?? '');
    if (cleaned.isNotEmpty) return cleaned;
    return (raw != null && raw.trim().isNotEmpty) ? raw.trim() : fallback;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final expenses = ref.watch(allExpensesStreamProvider);
    final changes = ref.watch(_changes);
    final transfers = ref.watch(allTransfersProvider);
    final incoming = ref.watch(_inflows);
    final refunds = ref.watch(_refunds);
    for (final part in [expenses, changes, transfers, incoming, refunds]) {
      if (part.hasError) {
        return InlineNote(
          text: 'Couldn’t load account activity.',
          icon: Icons.error_outline_rounded,
          color: colors.danger,
        );
      }
      if (!part.hasValue) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: LinearProgressIndicator(),
        );
      }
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
      Widget? icon,
      Color? color,
    }) {
      rows.add((
        date: date,
        row: LedgerRow(
          title,
          '${delta < 0 ? "−" : "+"}${Money(delta.abs()).formatted}',
          detail: [format.format(date), if (detail != null) detail].join(' · '),
          icon: icon,
          color: color,
          onTap: tap,
        ),
      ));
    }

    final records = expenses.requireValue;
    for (final e in records.where((e) => e.expense.accountId == id)) {
      add(
        e.expense.date,
        _displayName(e.expense.note, _displayName(e.category.name, 'Expense')),
        -e.expense.amountSen,
        icon: AppIcons.badge(
          icon: AppIcons.getCategoryIcon(e.category.id),
          color: colors.textSecondary,
          size: 16,
          containerSize: 32,
          borderRadius: 10,
        ),
        tap: () => AddExpenseSheet.edit(context, e),
      );
    }
    for (final t in transfers.requireValue) {
      final from = t.transfer.fromAccountId == id;
      if (from || t.transfer.toAccountId == id) {
        final counterpart =
            from
                ? _displayName(t.toAccount?.name, 'Account')
                : _displayName(t.fromAccount?.name, 'Account');
        add(
          t.transfer.date,
          from ? 'To $counterpart' : 'From $counterpart',
          (from ? -1 : 1) * t.transfer.amountSen,
          detail: 'Transfer',
          icon: AppIcons.badge(
            icon: Icons.swap_horiz_rounded,
            color: colors.accent,
            size: 16,
            containerSize: 32,
            borderRadius: 10,
          ),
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
      final originalLabel =
          original == null
              ? null
              : _displayName(
                original.expense.note,
                _displayName(original.category.name, 'Purchase'),
              );
      add(
        i.date,
        _displayName(i.note, refund ? 'Refund' : 'Money in'),
        i.amountSen,
        color: colors.success,
        icon: AppIcons.badge(
          icon: Icons.south_west_rounded,
          color: colors.success,
          size: 16,
          containerSize: 32,
          borderRadius: 10,
        ),
        detail:
            !refund
                ? null
                : originalLabel == null
                ? 'Link to a purchase'
                : 'Refund · $originalLabel',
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
                                  '${_displayName(e.expense.note, _displayName(e.category.name, 'Purchase'))} · ${Money(e.expense.amountSen).formatted}\n${format.format(e.expense.date)}',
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
                    SoundFx.play(Sfx.delete);
                  } else {
                    await db.customStatement(
                      'INSERT OR REPLACE INTO refund_links VALUES (?,?)',
                      [i.id, selected],
                    );
                    SoundFx.play(Sfx.success);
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
        _displayName(c.read<String>('reason'), 'Balance update'),
        c.read<int>('delta'),
        detail: 'Balance ${Money(c.read<int>('balance')).formatted}',
        icon: AppIcons.badge(
          icon: Icons.tune_rounded,
          color: colors.primary,
          size: 16,
          containerSize: 32,
          borderRadius: 10,
        ),
      );
    }
    rows.sort((a, b) => b.date.compareTo(a.date));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const LedgerHeading('Account activity'),
        InlineNote(
          text:
              corrections.isEmpty
                  ? 'Earlier activity may be incomplete. Update the balance to set a starting point.'
                  : 'First verified · ${Money(corrections.first.read<int>('balance')).formatted} on ${format.format(DateTime.fromMillisecondsSinceEpoch(corrections.first.read<int>('recorded')))}. Earlier activity may be incomplete.',
        ),
        const SizedBox(height: 12),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LedgerRow(
                'Current balance',
                Money(account.balanceSen).formatted,
                color: colors.primary,
              ),
              for (final row in rows) ...[const Divider(), row.row],
            ],
          ),
        ),
      ],
    );
  }
}
