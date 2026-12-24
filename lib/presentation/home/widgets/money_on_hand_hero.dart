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
              'Total across your available cash and bank accounts. Update balances anytime to match your bank; transfers move money without counting as spending.',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it'),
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
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      tint: colors.surface,
      borderColor: colors.outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Money on hand', style: text.titleLarge)),
              IconButton(
                tooltip: 'About money on hand',
                style: IconButton.styleFrom(
                  backgroundColor: colors.surfaceHigh,
                  side: BorderSide(color: colors.outline),
                ),
                icon: Icon(
                  Icons.info_outline_rounded,
                  size: 21,
                  color: colors.textPrimary,
                ),
                onPressed: () => _explain(context),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: hidden ? 'Show balances' : 'Hide balances',
                style: IconButton.styleFrom(
                  backgroundColor: colors.surfaceHigh,
                  side: BorderSide(color: colors.outline),
                ),
                onPressed: () {
                  SoundFx.play(Sfx.select);
                  onToggle();
                },
                icon: Icon(
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 21,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration:
                reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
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
          const SizedBox(height: 12),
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
                size: 20,
                containerSize: 40,
                borderRadius: 12,
              ),
              onTap:
                  () => AccountDetailsHistorySheet.show(
                    context,
                    account: account,
                  ),
            ),
            const Divider(),
          ],
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.start,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (accounts.isNotEmpty)
                OutlinedButton(
                  onPressed: () => QuickAdjustBalanceSheet.show(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  child: const Text('Update balance'),
                ),
              if (accounts.length >= 2)
                OutlinedButton(
                  onPressed: () => TransferFundsSheet.show(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  child: const Text('Transfer'),
                ),
              OutlinedButton(
                onPressed: () => AccountDetailsHistorySheet.show(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
                child: const Text('History'),
              ),
              if (liquid.isNotEmpty)
                IconButton(
                  tooltip: 'Add account',
                  style: IconButton.styleFrom(
                    backgroundColor: colors.primary.withValues(
                      alpha: colors.isDark ? 0.20 : 0.12,
                    ),
                    side: BorderSide(color: colors.primary, width: 1.4),
                  ),
                  color: colors.primary,
                  onPressed: () => AddEditAccountSheet.show(context),
                  icon: const Icon(Icons.add_rounded, size: 22),
                ),
            ],
          ),
          if (liquid.isEmpty) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () => AddEditAccountSheet.show(context),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('Add account'),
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
        reduceMotion ? Duration.zero : const Duration(milliseconds: 200);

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
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colors.textSecondary,
                ),
                textAlign: TextAlign.end,
              )
              : Text(
                amountText,
                key: ValueKey(amountText),
                style: AppTypography.moneyAmount(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
                textAlign: TextAlign.end,
              ),
    );

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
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
                          MediaQuery.textScalerOf(context).scale(205)) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: text.titleMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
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
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
