import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../data/local/app_database.dart';
import 'account_details_history_sheet.dart';
import 'add_edit_account_sheet.dart';
import 'quick_adjust_balance_sheet.dart';
import 'transfer_funds_sheet.dart';

class MoneyOnHandHero extends StatelessWidget {
  const MoneyOnHandHero({
    super.key,
    required this.totalLiquidOnHand,
    required this.accounts,
    required this.hidden,
    required this.onToggle,
  });

  final Money totalLiquidOnHand;
  final List<AccountsTableData> accounts;

  final bool hidden;
  final VoidCallback onToggle;

  void _explain(BuildContext context) {
    showDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog(
            scrollable: true,
            title: const Text('Money on hand'),
            content: const Text(
              'This total includes accounts marked as available cash. Update balance to match a balance to your bank or wallet. A transfer moves money between accounts without recording an expense.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final liquid = accounts.where((a) => a.isLiquidOnHand);
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Money on hand',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'About money on hand',
                icon: const Icon(Icons.info_outline, size: 19),
                onPressed: () => _explain(context),
              ),
              IconButton(
                tooltip: hidden ? 'Show balances' : 'Hide balances',
                onPressed: onToggle,
                icon: Icon(
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 21,
                ),
              ),
            ],
          ),
          if (hidden)
            Text(
              'RM •••••',
              semanticsLabel: 'Balance hidden',
              style: Theme.of(context).textTheme.headlineSmall,
            )
          else
            LedgerAmount(totalLiquidOnHand.sen),
          const SizedBox(height: 8),
          for (final account in liquid) ...[
            LedgerRow(
              account.name,
              hidden ? 'Hidden' : Money(account.balanceSen).formatted,
              icon: Icon(
                AppIcons.getAccountIcon(account.type),
                size: 20,
                color: colors.textSecondary,
              ),
              onTap:
                  () => AccountDetailsHistorySheet.show(
                    context,
                    account: account,
                  ),
            ),
            const Divider(),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (accounts.isNotEmpty)
                TextButton(
                  onPressed: () => QuickAdjustBalanceSheet.show(context),
                  child: const Text('Update balance'),
                ),
              if (accounts.length >= 2)
                TextButton(
                  onPressed: () => TransferFundsSheet.show(context),
                  child: const Text('Transfer'),
                ),
              TextButton(
                onPressed: () => AccountDetailsHistorySheet.show(context),
                child: const Text('History'),
              ),
              if (liquid.isNotEmpty)
                IconButton(
                  tooltip: 'Add account',
                  color: colors.primary,
                  onPressed: () => AddEditAccountSheet.show(context),
                  icon: const Icon(Icons.add),
                ),
            ],
          ),
          if (liquid.isEmpty)
            OutlinedButton(
              onPressed: () => AddEditAccountSheet.show(context),
              child: const Text('Add account'),
            ),
        ],
      ),
    );
  }
}
