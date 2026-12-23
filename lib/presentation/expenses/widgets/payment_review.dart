import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../data/models/expense_with_category.dart';
import '../../../data/providers/database_providers.dart';

Future<void> reviewPayment(
  BuildContext context,
  ExpenseWithCategory item,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final account = item.account;
  final amount = Money(item.expense.amountSen).formatted;
  final rawNote = item.expense.note;
  final title =
      rawNote != null && cleanLabel(rawNote).isNotEmpty
          ? cleanLabel(rawNote)
          : 'Payment';
  final accountName = account != null ? cleanLabel(account.name) : null;

  final confirmed = await showGlassSheet<bool>(
    context,
    builder: (context) {
      final colors = AppColors.of(context);
      final text = Theme.of(context).textTheme;
      return GlassSheetScaffold(
        title: 'View payment',
        subtitle: DateFormat('EEE, d MMM yyyy').format(item.expense.date),
        leadingIcon: Icons.account_balance_rounded,
        trailing: IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
        ),
        bottom: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ),
            if (account != null) ...[
              const SizedBox(width: 12),
              Expanded(
                child: PressableScale(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.danger,
                      foregroundColor:
                          colors.isDark
                              ? const Color(0xFF2B080A)
                              : Colors.white,
                    ),
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Reverse payment'),
                  ),
                ),
              ),
            ],
          ],
        ),
        children: [
          GlassPanel(
            radius: 20,
            padding: const EdgeInsets.all(18),
            borderColor: colors.accent.withValues(alpha: 0.28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppIcons.badge(
                      icon: Icons.account_balance_rounded,
                      color: colors.accent,
                      size: 20,
                      containerSize: 42,
                      borderRadius: 13,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: text.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            cleanLabel(item.category.name),
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  amount,
                  style: AppTypography.moneyAmount(
                    fontSize: 30,
                    color: colors.textPrimary,
                  ),
                ),
                if (account != null && accountName != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(
                        AppIcons.getAccountIcon(
                          '${account.type} ${account.name}',
                        ),
                        size: 16,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Paid from $accountName',
                          style: text.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          InlineNote(
            icon:
                account == null
                    ? Icons.info_outline_rounded
                    : Icons.history_rounded,
            color: account == null ? colors.warning : colors.accent,
            text:
                account == null
                    ? 'This older payment has no recorded account. Check your balance before making corrections.'
                    : 'Reversing restores $amount to $accountName and updates the amount due. This only changes your records.',
          ),
        ],
      );
    },
  );
  if (confirmed != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await container
        .read(commitmentRepositoryProvider)
        .reversePayment(item.expense.id);
    SoundFx.play(Sfx.delete);
    messenger.showSnackBar(const SnackBar(content: Text('Payment reversed')));
  } catch (_) {
    SoundFx.play(Sfx.error);
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Check the loan details and reverse newer payments first.',
        ),
      ),
    );
  }
}
