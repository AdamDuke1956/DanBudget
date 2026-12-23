import 'package:flutter/material.dart';

import '../../domain/engine/allocation_engine.dart';
import '../feedback/sound_fx.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'animated_counter.dart';
import 'glass.dart';

double pageGutter(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  if (width >= 840) return 32;
  return width >= 600 ? 24 : 16;
}

/// Keeps labels and actions on one line only when both have room.
class LedgerHeading extends StatelessWidget {
  const LedgerHeading(this.title, {super.key, this.action, this.page = false});

  final String title;
  final Widget? action;
  final bool page;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: action == null ? 12 : 6),
      child: Wrap(
        spacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: page ? text.headlineSmall : text.titleLarge,
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class LedgerAmount extends StatelessWidget {
  const LedgerAmount(this.sen, {super.key, this.primary = false});
  final int sen;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return Align(
      alignment: Alignment.centerLeft,
      child: AnimatedMoneyCounter(
        sen: sen,
        style: AppTypography.moneyAmount(
          fontSize: primary ? (wide ? 44 : 40) : 26,
          color: AppColors.of(context).textPrimary,
        ),
      ),
    );
  }
}

class LedgerRow extends StatelessWidget {
  const LedgerRow(
    this.label,
    this.value, {
    super.key,
    this.detail,
    this.icon,
    this.onTap,
    this.color,
  });
  final String label;
  final String value;
  final String? detail;
  final Widget? icon;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final description = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.titleMedium),
        if (detail?.isNotEmpty ?? false) ...[
          const SizedBox(height: 2),
          Text(detail!, style: text.bodySmall),
        ],
      ],
    );
    final amount = Text(
      value,
      style: AppTypography.moneyAmount(fontSize: 15, color: color),
      textAlign: TextAlign.end,
    );
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          if (icon != null) ...[icon!, const SizedBox(width: 12)],
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth <
                        MediaQuery.textScalerOf(context).scale(230) ||
                    value.length > 16) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [description, const SizedBox(height: 4), amount],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: description),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * .52,
                      ),
                      child: amount,
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return body;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: body,
        ),
      ),
    );
  }
}

class LedgerAction extends StatelessWidget {
  const LedgerAction(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon = Icons.add_rounded,
  });
  final String label;
  final VoidCallback onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: pageGutter(context),
          vertical: 8,
        ),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SizedBox(
              width: double.infinity,
              child: PressableScale(
                child: FilledButton.icon(
                  onPressed: onPressed,
                  icon: Icon(icon, size: 20),
                  label: Text(label),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LedgerFilters<T> extends StatelessWidget {
  const LedgerFilters({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final entry in options.entries)
          Semantics(
            selected: selected == entry.key,
            child: TextButton(
              onPressed: () {
                if (selected != entry.key) {
                  SoundFx.play(Sfx.select);
                  onChanged(entry.key);
                }
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                foregroundColor:
                    selected == entry.key
                        ? colors.primary
                        : colors.textSecondary,
                backgroundColor:
                    selected == entry.key
                        ? colors.primary.withValues(alpha: 0.16)
                        : colors.glassFill,
                side: BorderSide(
                  color:
                      selected == entry.key
                          ? colors.primary.withValues(alpha: 0.45)
                          : colors.glassBorder,
                ),
                shape: const StadiumBorder(),
                minimumSize: const Size(48, 38),
              ),
              child: Text(
                entry.value,
                style: TextStyle(
                  fontWeight:
                      selected == entry.key ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class AllocationBreakdown extends StatelessWidget {
  const AllocationBreakdown(
    this.allocation, {
    super.key,
    this.detailed = false,
  });
  final AllocationResult allocation;
  final bool detailed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final buckets = [
      ('Needs', allocation.needs, colors.needs),
      ('Wants', allocation.wants, colors.wants),
      ('Savings', allocation.savings, colors.savings),
      ('Giving', allocation.giving, colors.giving),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: ColoredBox(
            color: colors.glassFill,
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  for (final (_, bucket, color) in buckets)
                    if (bucket.percentage > 0)
                      Expanded(
                        flex: (bucket.percentage * 10000).round().clamp(
                          1,
                          10000,
                        ),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final (label, bucket, color) in buckets) ...[
          LedgerRow(
            '$label  ${(bucket.percentage * 100).round()}%',
            bucket.targetAmount.formatted,
            icon: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
          if (detailed && bucket == allocation.needs)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '${bucket.fixedCommitmentPortion.formatted} committed · ${bucket.flexibleAmount.formatted} flexible',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (bucket != allocation.giving) const Divider(),
        ],
      ],
    );
  }
}

class LoadFailure extends StatelessWidget {
  const LoadFailure(this.message, {super.key, required this.retry});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: GlassPanel(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: retry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    ),
  );
}
