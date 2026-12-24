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
      padding: EdgeInsets.only(bottom: action == null ? 14 : 8),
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
        animateOnMount: primary,
        duration:
            primary
                ? const Duration(milliseconds: 440)
                : const Duration(milliseconds: 240),
        style: AppTypography.moneyAmount(
          fontSize: primary ? (wide ? 44 : 40) : 28,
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
    final colors = AppColors.of(context);
    final description = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.titleMedium),
        if (detail?.isNotEmpty ?? false) ...[
          const SizedBox(height: 3),
          Text(detail!, style: text.bodySmall),
        ],
      ],
    );
    final amount = Text(
      value,
      style: AppTypography.moneyAmount(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: color ?? colors.textPrimary,
      ),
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
                        MediaQuery.textScalerOf(context).scale(235) ||
                    value.length > 16) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [description, const SizedBox(height: 5), amount],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: description),
                    const SizedBox(width: 10),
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
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colors.textSecondary,
            ),
          ],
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
          constraints: const BoxConstraints(minHeight: 54),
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
          vertical: 10,
        ),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SizedBox(
              width: double.infinity,
              child: PressableScale(
                child: FilledButton(
                  onPressed: onPressed,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 22),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 200);
    final fontFamily = Theme.of(context).textTheme.labelLarge?.fontFamily;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in options.entries)
          () {
            final isSelected = selected == entry.key;
            return Semantics(
              selected: isSelected,
              button: true,
              child: PressableScale(
                scale: 0.96,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      if (!isSelected) {
                        SoundFx.play(Sfx.select);
                        onChanged(entry.key);
                      }
                    },
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      constraints: const BoxConstraints(
                        minWidth: 54,
                        minHeight: 44,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? colors.primary : colors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected ? colors.primary : colors.outline,
                          width: isSelected ? 1.8 : 1.4,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: AnimatedDefaultTextStyle(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        style: TextStyle(
                          fontFamily: fontFamily,
                          fontSize: 14.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w600,
                          color:
                              isSelected
                                  ? colors.onPrimary
                                  : colors.textPrimary,
                        ),
                        child: Text(entry.value),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }(),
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
        _AnimatedAllocationBar(
          segments: [
            for (final (_, bucket, color) in buckets)
              (ratio: bucket.percentage, color: color),
          ],
          backgroundColor: colors.surfaceHigh,
        ),
        const SizedBox(height: 12),
        for (final (label, bucket, color) in buckets) ...[
          LedgerRow(
            '$label  ${(bucket.percentage * 100).round()}%',
            bucket.targetAmount.formatted,
            icon: Container(
              width: 14,
              height: 14,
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

class _AnimatedAllocationBar extends StatefulWidget {
  const _AnimatedAllocationBar({
    required this.segments,
    required this.backgroundColor,
  });

  final List<({double ratio, Color color})> segments;
  final Color backgroundColor;

  @override
  State<_AnimatedAllocationBar> createState() => _AnimatedAllocationBarState();
}

class _AnimatedAllocationBarState extends State<_AnimatedAllocationBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late List<double> _from;
  late List<double> _to;

  @override
  void initState() {
    super.initState();
    _to = [for (final s in widget.segments) s.ratio.clamp(0.0, 1.0)];
    _from = List<double>.from(_to);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant _AnimatedAllocationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = [for (final s in widget.segments) s.ratio.clamp(0.0, 1.0)];
    var changed = next.length != _to.length;
    if (!changed) {
      for (var i = 0; i < next.length; i++) {
        if ((next[i] - _to[i]).abs() > 0.0001) {
          changed = true;
          break;
        }
      }
    }
    if (!changed) return;

    final t = Curves.easeOutCubic.transform(_controller.value);
    _from = [
      for (var i = 0; i < next.length; i++)
        i < _from.length && i < _to.length
            ? _from[i] + (_to[i] - _from[i]) * t
            : next[i],
    ];
    _to = next;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        color: widget.backgroundColor,
        child: SizedBox(
          height: 14,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = Curves.easeOutCubic.transform(_controller.value);
              return Row(
                children: [
                  for (var i = 0; i < widget.segments.length; i++)
                    () {
                      final ratio =
                          i < _from.length && i < _to.length
                              ? _from[i] + (_to[i] - _from[i]) * t
                              : widget.segments[i].ratio;
                      if (ratio <= 0.0005) return const SizedBox.shrink();
                      return Expanded(
                        flex: (ratio * 10000).round().clamp(1, 10000),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            color: widget.segments[i].color,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      );
                    }(),
                ],
              );
            },
          ),
        ),
      ),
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
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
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
