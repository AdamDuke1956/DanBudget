import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/providers/database_providers.dart';
import '../../../domain/engine/lhdn_tax_engine.dart';

class LogTaxReceiptSheet extends ConsumerStatefulWidget {
  final int assessmentYear;
  final LhdnTaxInput currentInput;
  final LhdnReliefBucket? initialBucket;
  final String? initialTitle;
  final Money? initialAmount;

  const LogTaxReceiptSheet({
    super.key,
    required this.assessmentYear,
    required this.currentInput,
    this.initialBucket,
    this.initialTitle,
    this.initialAmount,
  });

  @override
  ConsumerState<LogTaxReceiptSheet> createState() => _LogTaxReceiptSheetState();
}

class _LogTaxReceiptSheetState extends ConsumerState<LogTaxReceiptSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _refCtrl;
  LhdnReliefBucket? _manualBucket;

  @override
  void initState() {
    super.initState();
    _manualBucket = widget.initialBucket;
    _titleCtrl = TextEditingController(text: widget.initialTitle ?? '');
    _amountCtrl = TextEditingController(
      text:
          widget.initialAmount != null && widget.initialAmount!.sen > 0
              ? (widget.initialAmount!.sen / 100.0).toStringAsFixed(2)
              : '',
    );
    _refCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveReceipt(
    MarginalTaxImpactResult impact,
    Money amount,
  ) async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty || amount.sen <= 0) return;

    final bucket =
        _manualBucket ??
        impact.classification.bucket ??
        LhdnReliefBucket.lifestyle;
    final subBucketId = impact.classification.subBucketId;

    await ref
        .read(taxRepositoryProvider)
        .addReceiptClaim(
          assessmentYear: widget.assessmentYear,
          title: title,
          amountSen: amount.sen,
          bucket: bucket,
          subBucketId: subBucketId,
          receiptRef: _refCtrl.text.trim(),
          isAutoClassified: _manualBucket == null,
        );

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    final titleText = _titleCtrl.text.trim();
    final amount = Money.tryParse(_amountCtrl.text) ?? Money.zero;
    final previewAmount =
        amount.sen > 0
            ? amount
            : Money.fromRinggit(100); // default RM100 preview

    final impact = LhdnTaxEngine.simulateExpenseImpact(
      currentInput: widget.currentInput,
      description:
          titleText.isEmpty ? 'ChatGPT Plus AI Subscription' : titleText,
      amount: previewAmount,
      overrideBucket: _manualBucket,
    );

    final claimableBuckets =
        LhdnReliefBucket.values
            .where((b) => b != LhdnReliefBucket.individualAndDependent)
            .toList();

    final isExcluded = impact.classification.isExcludedWarn;
    final previewTone = isExcluded ? colors.danger : colors.primary;

    return GlassSheetScaffold(
      title: 'Log tax receipt',
      subtitle: 'YA ${widget.assessmentYear} · LHDN Form BE relief',
      leadingIcon: Icons.receipt_long_rounded,
      trailing: IconButton(
        tooltip: 'Close',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.close_rounded),
      ),
      bottom: SaveButton(
        label: 'Save receipt',
        onPressed:
            titleText.isNotEmpty && amount.sen > 0 && !isExcluded
                ? () => _saveReceipt(impact, amount)
                : null,
      ),
      children: [
        AmountHeroField(
          controller: _amountCtrl,
          label: 'Receipt amount',
          hint: '100.00',
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        FormSection(
          title: 'Receipt details',
          children: [
            TextField(
              controller: _titleCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Receipt description',
                hintText: 'e.g. Broadband or dental treatment',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _refCtrl,
              decoration: const InputDecoration(
                labelText: 'Invoice / Receipt No. (optional)',
                hintText: 'INV-2026-001',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        FormSection(
          title: 'Relief category',
          children: [
            DropdownButtonFormField<LhdnReliefBucket?>(
              value: _manualBucket,
              isExpanded: true,
              dropdownColor: colors.surfaceHigh,
              decoration: const InputDecoration(labelText: 'Relief category'),
              items: [
                DropdownMenuItem<LhdnReliefBucket?>(
                  value: null,
                  child: Text(
                    'Auto-Classify (${impact.classification.bucket?.shortTitle ?? "Smart Match"})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ...claimableBuckets.map(
                  (b) => DropdownMenuItem<LhdnReliefBucket?>(
                    value: b,
                    child: Text(
                      '${b.shortTitle} (Cap ${b.defaultAnnualCap.formatted})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: (val) {
                SoundFx.play(Sfx.select);
                setState(() => _manualBucket = val);
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        GlassPanel(
          radius: 18,
          padding: const EdgeInsets.all(14),
          tint: previewTone.withValues(alpha: colors.isDark ? 0.12 : 0.08),
          borderColor: previewTone.withValues(alpha: 0.36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isExcluded
                        ? Icons.warning_amber_rounded
                        : Icons.calculate_outlined,
                    size: 17,
                    color: previewTone,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      impact.classification.subBucketTitle ??
                          impact.classification.bucket?.title ??
                          'LHDN Tax Impact Preview',
                      style: text.titleMedium?.copyWith(fontSize: 13.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                impact.capStatusSummary,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.success,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                impact.marginalImpactStatement,
                style: text.bodySmall?.copyWith(height: 1.38),
              ),
              if (impact.actionableSuggestion != null) ...[
                const SizedBox(height: 6),
                Text(
                  impact.actionableSuggestion!,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.warning,
                    height: 1.38,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
