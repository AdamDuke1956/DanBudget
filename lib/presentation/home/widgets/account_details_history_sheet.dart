import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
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
    return showGlassSheet<void>(
      context,
      builder: (_) => AccountDetailsHistorySheet(account: account),
    );
  }

  String _displayName(String? raw, String fallback) {
    final cleaned = cleanLabel(raw ?? '');
    if (cleaned.isNotEmpty) return cleaned;
    return (raw != null && raw.trim().isNotEmpty) ? raw.trim() : fallback;
  }

  Future<void> _reverse(
    BuildContext context,
    WidgetRef ref,
    TransferWithAccounts item,
  ) async {
    final from = _displayName(item.fromAccount?.name, 'source account');
    final to = _displayName(item.toAccount?.name, 'destination account');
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
      SoundFx.play(Sfx.delete);
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t reverse transfer. Try again.'),
          ),
        );
      }
    }
  }

  String _accountTypeLabel(String type) => switch (type.toLowerCase()) {
    'bank' => 'Bank account',
    'ewallet' => 'E-Wallet',
    'cash' => 'Cash',
    'savings' => 'Savings',
    _ => 'Account',
  };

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

    return GlassSheetScaffold(
      title:
          selected != null
              ? _displayName(selected.name, 'Account')
              : 'Transfer history',
      subtitle:
          selected != null
              ? (selected.isLiquidOnHand
                  ? 'Available cash'
                  : 'Excluded from cash on hand')
              : 'All transfers across your accounts.',
      leadingIcon:
          selected != null
              ? AppIcons.getAccountIcon(selected.type)
              : Icons.swap_horiz_rounded,
      trailing: IconButton(
        tooltip: 'Close',
        icon: const Icon(Icons.close_rounded),
        onPressed: () => navigator.pop(),
      ),
      children: [
        if (selected != null) ...[
          GlassPanel(
            radius: 20,
            padding: const EdgeInsets.all(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colors.primary.withValues(alpha: colors.isDark ? 0.13 : 0.09),
                colors.accent.withValues(alpha: colors.isDark ? 0.08 : 0.05),
                colors.glassFill,
              ],
            ),
            borderColor: colors.primary.withValues(alpha: 0.28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AppIcons.badge(
                      icon: AppIcons.getAccountIcon(selected.type),
                      color:
                          selected.colorHex != 0
                              ? Color(selected.colorHex)
                              : colors.primary,
                      size: 20,
                      containerSize: 40,
                      borderRadius: 13,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _accountTypeLabel(selected.type),
                        style: text.titleMedium,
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
                const SizedBox(height: 10),
                LedgerAmount(selected.balanceSen),
                const SizedBox(height: 14),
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
              ],
            ),
          ),
          const SizedBox(height: 20),
          AccountTimeline(selected),
        ] else ...[
          if (accounts.length > 1) ...[
            OutlinedButton.icon(
              onPressed: () {
                navigator.pop();
                TransferFundsSheet.show(navigator.context);
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('New transfer'),
            ),
            const SizedBox(height: 14),
          ],
          ...transfers.when<List<Widget>>(
            loading:
                () => [
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
            error:
                (_, __) => [
                  LoadFailure(
                    'Couldn’t load transfers.',
                    retry: () => ref.invalidate(allTransfersProvider),
                  ),
                ],
            data: (items) {
              if (items.isEmpty) {
                return [
                  SurfaceCard(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No recent transfers',
                      style: text.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ];
              }
              return [
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, item) in items.indexed) ...[
                        Row(
                          children: [
                            Expanded(
                              child: LedgerRow(
                                "${_displayName(item.fromAccount?.name, 'Account')} → ${_displayName(item.toAccount?.name, 'Account')}",
                                Money(item.transfer.amountSen).formatted,
                                icon: AppIcons.badge(
                                  icon: Icons.swap_horiz_rounded,
                                  color: colors.accent,
                                  size: 16,
                                  containerSize: 32,
                                  borderRadius: 10,
                                ),
                                detail: [
                                  if (cleanLabel(
                                    item.transfer.note ?? '',
                                  ).isNotEmpty)
                                    cleanLabel(item.transfer.note!),
                                  date.format(item.transfer.date),
                                ].join(' · '),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Reverse transfer',
                              icon: const Icon(Icons.undo_rounded),
                              color: colors.textSecondary,
                              onPressed: () => _reverse(context, ref, item),
                            ),
                          ],
                        ),
                        if (i < items.length - 1) const Divider(),
                      ],
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ],
    );
  }
}
