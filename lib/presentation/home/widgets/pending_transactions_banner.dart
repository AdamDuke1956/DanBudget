import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/glass.dart';
import '../../../data/repositories/pending_transaction_repository.dart';
import 'pending_triage_sheet.dart';

class PendingTransactionsBanner extends StatelessWidget {
  const PendingTransactionsBanner({super.key, required this.items});

  final List<PendingTransactionData> items;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final first = items.first;
    final apps = items.map((item) => cleanLabel(item.sourceAppName)).toSet();
    final text = Theme.of(context).textTheme;
    final amountLabel =
        first.needsConversion
            ? first.formattedOriginalAmount
            : Money(first.amountSen).formatted;
    final appName =
        cleanLabel(first.sourceAppName).isNotEmpty
            ? cleanLabel(first.sourceAppName)
            : first.sourceAppName;
    final merchant = cleanLabel(first.merchant);
    final title =
        items.length == 1
            ? 'New $appName transaction · $amountLabel'
            : '${items.length} new transactions detected';
    final subtitle =
        items.length == 1
            ? [
              if (first.isForeignCurrency && !first.needsConversion)
                first.formattedOriginalAmount,
              if (merchant.isNotEmpty) merchant,
              first.needsConversion
                  ? 'Tap to convert to MYR & confirm'
                  : 'Tap to confirm what this was for',
            ].join(' · ')
            : 'From ${apps.join(', ')} · Tap to sort';
    void review() => PendingTriageSheet.show(context);

    return GlassPanel(
      radius: 20,
      blur: false,
      padding: const EdgeInsets.all(16),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.primary.withValues(alpha: colors.isDark ? 0.16 : 0.11),
          colors.accent.withValues(alpha: colors.isDark ? 0.10 : 0.06),
          colors.glassFill,
        ],
      ),
      borderColor: colors.primary.withValues(alpha: 0.34),
      onTap: review,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcons.badge(
            icon: Icons.notifications_active_rounded,
            color: colors.primary,
            size: 20,
            containerSize: 40,
            borderRadius: 13,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleMedium),
                const SizedBox(height: 4),
                Text(subtitle, style: text.bodySmall),
                const SizedBox(height: 10),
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
