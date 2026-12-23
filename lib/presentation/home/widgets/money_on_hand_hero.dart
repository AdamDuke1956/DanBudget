import 'package:flutter/material.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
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
    SoundFx.play(Sfx.select);
    showDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog(
            scrollable: true,
            title: const Text('Money on hand'),
            content: const Text(
              'Total across available cash accounts. Update balances to match your bank or wallet; transfers move funds without logging an expense.',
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
    final text = Theme.of(context).textTheme;
    final liquid = accounts.where((a) => a.isLiquidOnHand).toList();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return GlassPanel(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.primary.withValues(alpha: colors.isDark ? 0.13 : 0.09),
          colors.accent.withValues(alpha: colors.isDark ? 0.10 : 0.07),
          colors.glassFill,
        ],
      ),
      borderColor: colors.primary.withValues(alpha: 0.26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Money on hand', style: text.titleMedium)),
              IconButton(
                tooltip: 'About money on hand',
                icon: Icon(
                  Icons.info_outline_rounded,
                  size: 19,
                  color: colors.textSecondary,
                ),
                onPressed: () => _explain(context),
              ),
              IconButton(
                tooltip: hidden ? 'Show balances' : 'Hide balances',
                onPressed: () {
                  SoundFx.play(Sfx.select);
                  onToggle();
                },
                icon: Icon(
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 21,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          AnimatedSwitcher(
            duration:
                reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
            child:
                hidden
                    ? Align(
                      key: const ValueKey('hidden'),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'RM •••••',
                        semanticsLabel: 'Balance hidden',
                        style: text.headlineSmall,
                      ),
                    )
                    : KeyedSubtree(
                      key: const ValueKey('visible'),
                      child: LedgerAmount(totalLiquidOnHand.sen),
                    ),
          ),
          const SizedBox(height: 10),
          for (final account in liquid) ...[
            _AccountBalanceRow(
              name:
                  cleanLabel(account.name).isNotEmpty
                      ? cleanLabel(account.name)
                      : account.name,
              amountText: Money(account.balanceSen).formatted,
              hidden: hidden,
              reduceMotion: reduceMotion,
              icon: AppIcons.badge(
                icon: AppIcons.getAccountIcon(account.type),
                color:
                    account.colorHex != 0
                        ? Color(account.colorHex)
                        : colors.primary,
                size: 18,
                containerSize: 34,
                borderRadius: 11,
              ),
              onTap:
                  () => AccountDetailsHistorySheet.show(
                    context,
                    account: account,
                  ),
            ),
            const Divider(),
          ],
          const SizedBox(height: 2),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 4,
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
                  icon: const Icon(Icons.add_rounded),
                ),
            ],
          ),
          if (liquid.isEmpty) ...[
            const SizedBox(height: 4),
            OutlinedButton(
              onPressed: () => AddEditAccountSheet.show(context),
              child: const Text('Add account'),
            ),
          ],
        ],
      ),
    );
  }
}

class _AccountBalanceRow extends StatelessWidget {
  const _AccountBalanceRow({
    required this.name,
    required this.amountText,
    required this.hidden,
    required this.reduceMotion,
    required this.icon,
    required this.onTap,
  });

  final String name;
  final String amountText;
  final bool hidden;
  final bool reduceMotion;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 180);

    final amountWidget = AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) {
        if (reduceMotion) return child;
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.14),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child:
          hidden
              ? Text(
                '••••',
                key: const ValueKey('hidden'),
                semanticsLabel: 'Balance hidden',
                style: AppTypography.moneyAmount(
                  fontSize: 15,
                  color: colors.textSecondary,
                ),
                textAlign: TextAlign.end,
              )
              : Text(
                amountText,
                key: ValueKey(amountText),
                style: AppTypography.moneyAmount(fontSize: 15),
                textAlign: TextAlign.end,
              ),
    );

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                icon,
                const SizedBox(width: 12),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth <
                          MediaQuery.textScalerOf(context).scale(200)) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: text.titleMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            amountWidget,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: text.titleMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          amountWidget,
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
