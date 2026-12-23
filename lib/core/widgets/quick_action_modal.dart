import 'package:flutter/material.dart';

import '../../presentation/expenses/widgets/add_expense_sheet.dart';
import '../../presentation/home/widgets/quick_adjust_balance_sheet.dart';
import '../../presentation/home/widgets/transfer_funds_sheet.dart';
import '../theme/app_colors.dart';
import '../utils/app_icons.dart';
import 'glass.dart';

class QuickActionModal extends StatelessWidget {
  const QuickActionModal({super.key});

  static void show(BuildContext context) {
    showGlassSheet(context, builder: (ctx) => const QuickActionModal());
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return GlassSheetScaffold(
      title: 'Quick actions',
      subtitle: 'Manage transactions and balances instantly',
      leadingIcon: Icons.bolt_rounded,
      children: [
        _ActionTile(
          title: 'Log New Expense',
          subtitle: 'Record dining, groceries, transport, or bills',
          icon: Icons.receipt_long_rounded,
          color: colors.primary,
          onTap: () {
            Navigator.of(context).pop();
            AddExpenseSheet.show(context);
          },
        ),
        const SizedBox(height: 12),
        _ActionTile(
          title: 'Transfer Between Accounts',
          subtitle: 'e.g. Reload Touch \'n Go from Maybank / CIMB',
          icon: Icons.swap_horiz_rounded,
          color: colors.accent,
          onTap: () {
            Navigator.of(context).pop();
            TransferFundsSheet.show(context);
          },
        ),
        const SizedBox(height: 12),
        _ActionTile(
          title: 'Reconcile Account Balance',
          subtitle: 'Sync recorded balance with real online banking balance',
          icon: Icons.tune_rounded,
          color: colors.needs,
          onTap: () {
            Navigator.of(context).pop();
            QuickAdjustBalanceSheet.show(context);
          },
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return GlassPanel(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      tint: color.withValues(alpha: colors.isDark ? 0.12 : 0.08),
      borderColor: color.withValues(alpha: 0.28),
      onTap: onTap,
      child: Row(
        children: [
          AppIcons.badge(
            icon: icon,
            color: color,
            size: 22,
            containerSize: 44,
            borderRadius: 14,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: text.bodySmall?.copyWith(fontSize: 12)),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: colors.textSecondary,
          ),
        ],
      ),
    );
  }
}
