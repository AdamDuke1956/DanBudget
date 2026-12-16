import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/money.dart';
import '../../../data/models/expense_with_category.dart';
import '../../../data/providers/database_providers.dart';

Future<void> reviewPayment(
  BuildContext context,
  ExpenseWithCategory item,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final account = item.account;
  final amount = Money(item.expense.amountSen).formatted;
  final confirmed = await showDialog<bool>(
    context: context,
    builder:
        (context) => AlertDialog(
          scrollable: true,
          title: const Text('View payment'),
          content: Text(
            '${item.expense.note ?? "Payment"} · $amount\n\n${account == null ? "This older payment has no recorded account. Check your balance before making corrections." : "Reversing restores $amount to ${account.name} and updates the amount due. This only changes your records."}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            if (account != null)
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Reverse payment'),
              ),
          ],
        ),
  );
  if (confirmed != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await container
        .read(commitmentRepositoryProvider)
        .reversePayment(item.expense.id);
    messenger.showSnackBar(const SnackBar(content: Text('Payment reversed')));
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Check the loan details and reverse newer payments first.',
        ),
      ),
    );
  }
}
