import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../data/repositories/pending_transaction_repository.dart';
import 'pending_triage_sheet.dart';

class PendingTransactionsBanner extends StatelessWidget {
  const PendingTransactionsBanner({super.key, required this.items});

  final List<PendingTransactionData> items;

  @override
  Widget build(BuildContext context) {
    final first = items.first;
    final apps = items.map((item) => item.sourceAppName).toSet();
    final text = Theme.of(context).textTheme;
    final amountLabel =
        first.needsConversion
            ? first.formattedOriginalAmount
            : Money(first.amountSen).formatted;
    final title =
        items.length == 1
            ? 'New ${first.sourceAppName} transaction · $amountLabel'
            : '${items.length} new transactions detected';
    final subtitle =
        items.length == 1
            ? [
              if (first.isForeignCurrency && !first.needsConversion)
                first.formattedOriginalAmount,
              if (first.merchant.isNotEmpty) first.merchant,
              first.needsConversion
                  ? 'Tap to convert to MYR & confirm'
                  : 'Tap to confirm what this was for',
            ].join(' · ')
            : 'From ${apps.join(', ')} · Tap to sort';
    void review() => PendingTriageSheet.show(context);

    return SurfaceCard(
      onTap: review,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.notifications_active_outlined,
            color: AppColors.of(context).primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleMedium),
                const SizedBox(height: 4),
                Text(subtitle, style: text.bodySmall),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: review,
                  child: const Text('Review'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
