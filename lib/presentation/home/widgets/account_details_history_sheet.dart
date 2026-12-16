import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/ledger.dart';
import '../../../data/local/app_database.dart';
import '../../../data/models/transfer_with_accounts.dart';
import '../../../data/providers/database_providers.dart';
import 'account_timeline.dart';
import 'add_edit_account_sheet.dart';
import 'quick_adjust_balance_sheet.dart';
import 'transfer_funds_sheet.dart';

class AccountDetailsHistorySheet extends ConsumerWidget {
  const AccountDetailsHistorySheet({super.key, this.account});

  final AccountsTableData? account;

  static Future<void> show(BuildContext context, {AccountsTableData? account}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AccountDetailsHistorySheet(account: account),
    );
  }

  Future<void> _reverse(
    BuildContext context,
    WidgetRef ref,
    TransferWithAccounts item,
  ) async {
    final from = item.fromAccount?.name ?? 'source account';
    final to = item.toAccount?.name ?? 'destination account';
    final amount = Money(item.transfer.amountSen).formatted;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialog) => AlertDialog(
            scrollable: true,
            title: const Text('Reverse transfer?'),
            content: Text(
              'Move $amount back from $to to $from and remove this transfer from history?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(
                  'Reverse',
                  style: TextStyle(color: AppColors.of(dialog).danger),
                ),
              ),
            ],
          ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(accountRepositoryProvider)
          .deleteTransfer(item.transfer.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t reverse transfer. Try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transfers = ref.watch(allTransfersProvider);
    final accounts = ref.watch(accountsStreamProvider).value ?? [];
    final selected =
        accounts.where((a) => a.id == account?.id).firstOrNull ?? account;
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final date = DateFormat('d MMM yyyy, h:mm a');
    final navigator = Navigator.of(context);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .88,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            LedgerHeading(
              selected?.name ?? 'Transfer history',
              action: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: () => navigator.pop(),
              ),
            ),
            if (selected != null) ...[
              Row(
                children: [
                  ExcludeSemantics(
                    child: Text(
                      selected.icon,
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      selected.isLiquidOnHand
                          ? 'Available cash'
                          : 'Excluded from cash on hand',
                      style: text.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      navigator.pop();
                      AddEditAccountSheet.show(
                        navigator.context,
                        account: selected,
                      );
                    },
                    child: const Text('Edit account'),
                  ),
                ],
              ),
              LedgerAmount(selected.balanceSen),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () {
                      navigator.pop();
                      QuickAdjustBalanceSheet.show(
                        navigator.context,
                        initialAccount: selected,
                      );
                    },
                    child: const Text('Reconcile'),
                  ),
                  if (accounts.length > 1)
                    OutlinedButton(
                      onPressed: () {
                        navigator.pop();
                        TransferFundsSheet.show(
                          navigator.context,
                          fromAccountId: selected.id,
                        );
                      },
                      child: const Text('Transfer'),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              AccountTimeline(selected),
            ] else ...[
              if (accounts.length > 1)
                OutlinedButton.icon(
                  onPressed: () {
                    navigator.pop();
                    TransferFundsSheet.show(navigator.context);
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('New transfer'),
                ),
              const SizedBox(height: 12),
              Text(
                'All transfers across your accounts.',
                style: text.bodySmall,
              ),
            ],
            const SizedBox(height: 8),
            if (selected == null)
              ...transfers.when<List<Widget>>(
                loading:
                    () => [const Center(child: CircularProgressIndicator())],
                error:
                    (_, __) => [
                      LoadFailure(
                        'Couldn’t load transfers.',
                        retry: () => ref.invalidate(allTransfersProvider),
                      ),
                    ],
                data: (items) {
                  final filtered = items.where(
                    (item) =>
                        selected == null ||
                        item.transfer.fromAccountId == selected.id ||
                        item.transfer.toAccountId == selected.id,
                  );
                  if (filtered.isEmpty) {
                    return [const Text('No recent transfers')];
                  }
                  return [
                    for (final item in filtered) ...[
                      Row(
                        children: [
                          Expanded(
                            child: LedgerRow(
                              "${item.fromAccount?.name ?? 'Account'} → ${item.toAccount?.name ?? 'Account'}",
                              "${selected == null
                                  ? ''
                                  : item.transfer.fromAccountId == selected.id
                                  ? '−'
                                  : '+'}${Money(item.transfer.amountSen).formatted}",
                              detail: [
                                if (item.transfer.note?.isNotEmpty == true)
                                  item.transfer.note!,
                                date.format(item.transfer.date),
                              ].join(' · '),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Reverse transfer',
                            icon: const Icon(Icons.undo_outlined),
                            color: colors.textSecondary,
                            onPressed: () => _reverse(context, ref, item),
                          ),
                        ],
                      ),
                      const Divider(),
                    ],
                  ];
                },
              ),
          ],
        ),
      ),
    );
  }
}
