import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/engine/pay_cycle.dart';
import '../feedback/sound_fx.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'glass.dart';

/// iOS inset-grouped frosted glass section for forms.
class FormSection extends StatelessWidget {
  const FormSection({
    super.key,
    this.title,
    this.caption,
    required this.children,
    this.padding = const EdgeInsets.all(16),
  });

  final String? title;
  final String? caption;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null && title!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title!.toUpperCase(),
              style: text.bodySmall?.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: colors.textSecondary,
              ),
            ),
          ),
        GlassPanel(
          radius: 20,
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
        if (caption != null && caption!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 6),
            child: Text(
              caption!,
              style: text.bodySmall?.copyWith(fontSize: 12),
            ),
          ),
      ],
    );
  }
}

/// Large centered monetary input that serves as the visual focal point of
/// money-entry forms. Uses a single [TextField] so tests locating amounts work.
class AmountHeroField extends StatelessWidget {
  const AmountHeroField({
    super.key,
    required this.controller,
    this.prefix = 'RM',
    this.label,
    this.hint = '0.00',
    this.errorText,
    this.onChanged,
    this.autofocus = false,
    this.fieldKey,
    this.footer,
  });

  final TextEditingController controller;
  final String prefix;
  final String? label;
  final String hint;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final Key? fieldKey;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      borderColor:
          errorText != null
              ? colors.danger.withValues(alpha: 0.7)
              : colors.primary.withValues(alpha: 0.28),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.primary.withValues(alpha: colors.isDark ? 0.10 : 0.08),
          colors.glassFill,
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null && label!.isNotEmpty)
            Text(
              label!,
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                prefix,
                style: AppTypography.moneyAmount(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: IntrinsicWidth(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 96),
                    child: TextField(
                      key: fieldKey,
                      controller: controller,
                      autofocus: autofocus,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: onChanged,
                      style: AppTypography.moneyAmount(
                        fontSize: 38,
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        hintText: hint,
                        hintStyle: AppTypography.moneyAmount(
                          fontSize: 38,
                          color: colors.textSecondary.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (errorText != null && errorText!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              errorText!,
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(
                color: colors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: 10),
            footer!,
          ],
        ],
      ),
    );
  }
}

/// Pill selector backed by real [ChoiceChip] widgets so existing tests and
/// accessibility semantics remain intact.
class ChoicePills<T> extends StatelessWidget {
  const ChoicePills({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.iconBuilder,
    this.wrap = true,
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final IconData Function(T value)? iconBuilder;
  final bool wrap;

  Widget _buildChip(BuildContext context, MapEntry<T, String> entry) {
    final colors = AppColors.of(context);
    final isSelected = entry.key == selected;
    final iconData = iconBuilder?.call(entry.key);
    return ChoiceChip(
      avatar:
          iconData == null
              ? null
              : Icon(
                iconData,
                size: 16,
                color: isSelected ? colors.primary : colors.textSecondary,
              ),
      label: Text(entry.value),
      selected: isSelected,
      showCheckmark: false,
      selectedColor: colors.primary.withValues(alpha: 0.18),
      backgroundColor: colors.glassFill,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? colors.primary : colors.textPrimary,
      ),
      side: BorderSide(
        color: isSelected ? colors.primary : colors.glassBorder,
        width: isSelected ? 1.3 : 1.0,
      ),
      onSelected: (_) {
        if (!isSelected) {
          SoundFx.play(Sfx.select);
          onChanged(entry.key);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!wrap) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final entry in options.entries) ...[
              _buildChip(context, entry),
              if (entry.key != options.keys.last) const SizedBox(width: 8),
            ],
          ],
        ),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in options.entries) _buildChip(context, entry),
      ],
    );
  }
}

/// Tactile glass integer stepper (minus / value / plus).
class StepperField extends StatelessWidget {
  const StepperField({
    super.key,
    required this.label,
    this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.valueLabel,
    this.decrementTooltip,
    this.incrementTooltip,
  });

  final String label;
  final String? subtitle;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final String Function(int value)? valueLabel;
  final String? decrementTooltip;
  final String? incrementTooltip;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final canDec = value > min;
    final canInc = value < max;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: text.titleMedium),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: text.bodySmall),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        _StepperCircleButton(
          icon: Icons.remove_rounded,
          tooltip: decrementTooltip ?? 'Decrease $label',
          enabled: canDec,
          onTap:
              canDec
                  ? () {
                    SoundFx.play(Sfx.select);
                    onChanged(value - 1);
                  }
                  : null,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              valueLabel != null ? valueLabel!(value) : '$value',
              textAlign: TextAlign.center,
              style: AppTypography.moneyAmount(
                fontSize: 16,
                color: colors.textPrimary,
              ),
            ),
          ),
        ),
        _StepperCircleButton(
          icon: Icons.add_rounded,
          tooltip: incrementTooltip ?? 'Increase $label',
          enabled: canInc,
          onTap:
              canInc
                  ? () {
                    SoundFx.play(Sfx.select);
                    onChanged(value + 1);
                  }
                  : null,
        ),
      ],
    );
  }
}

class _StepperCircleButton extends StatelessWidget {
  const _StepperCircleButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  enabled
                      ? colors.primary.withValues(alpha: 0.14)
                      : colors.glassFill,
              border: Border.all(
                color:
                    enabled
                        ? colors.primary.withValues(alpha: 0.35)
                        : colors.glassBorder,
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color:
                  enabled
                      ? colors.primary
                      : colors.textSecondary.withValues(alpha: 0.35),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tappable glass date row that opens Material's [showDatePicker].
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    this.helper,
    required this.date,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
  });

  final String label;
  final String? helper;
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: firstDate ?? DateTime(2020, 1, 1),
      lastDate: lastDate ?? DateTime(2035, 12, 31),
    );
    if (picked != null) {
      SoundFx.play(Sfx.select);
      onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _pick(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.calendar_today_rounded,
                size: 18,
                color: colors.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: text.titleMedium),
                  if (helper != null && helper!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      helper!,
                      style: text.bodySmall?.copyWith(fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: colors.glassFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.glassBorder),
              ),
              child: Text(
                DateFormat('d MMM yyyy').format(date),
                style: text.labelLarge?.copyWith(color: colors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive month switcher (`‹ 1 Feb 2027 ›`) aligned to [dueDay].
class MonthStepper extends StatelessWidget {
  const MonthStepper({
    super.key,
    required this.date,
    required this.onChanged,
    this.dueDay,
    this.prevTooltip = 'Previous month',
    this.nextTooltip = 'Next month',
  });

  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  final int? dueDay;
  final String prevTooltip;
  final String nextTooltip;

  void _step(int deltaMonths) {
    SoundFx.play(Sfx.select);
    final day = dueDay ?? date.day;
    onChanged(PayCycle.dayInMonth(date.year, date.month + deltaMonths, day));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final formatted = DateFormat('d MMM yyyy').format(date);
    return Row(
      children: [
        _StepperCircleButton(
          icon: Icons.chevron_left_rounded,
          tooltip: prevTooltip,
          enabled: true,
          onTap: () => _step(-1),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration:
                MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
            child: Text(
              formatted,
              key: ValueKey(formatted),
              textAlign: TextAlign.center,
              style: AppTypography.moneyAmount(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: colors.textPrimary,
              ),
            ),
          ),
        ),
        _StepperCircleButton(
          icon: Icons.chevron_right_rounded,
          tooltip: nextTooltip,
          enabled: true,
          onTap: () => _step(1),
        ),
      ],
    );
  }
}

/// Compact preview strip of upcoming instalment due dates.
class SchedulePreview extends StatelessWidget {
  const SchedulePreview({
    super.key,
    required this.dates,
    required this.totalCount,
  });

  final List<DateTime> dates;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    if (dates.isEmpty) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final visible = dates.take(4).toList();
    final extra = dates.length - visible.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, d) in visible.indexed)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color:
                      i == 0
                          ? colors.primary.withValues(alpha: 0.16)
                          : colors.glassFill,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color:
                        i == 0
                            ? colors.primary.withValues(alpha: 0.4)
                            : colors.glassBorder,
                  ),
                ),
                child: Text(
                  DateFormat('d MMM yy').format(d),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500,
                    color: i == 0 ? colors.primary : colors.textSecondary,
                  ),
                ),
              ),
            if (extra > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: colors.glassFill,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.glassBorder),
                ),
                child: Text(
                  '+$extra more',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Last payment · ${DateFormat('d MMM yyyy').format(dates.last)} ($totalCount ${totalCount == 1 ? 'month' : 'months'})',
          style: text.bodySmall?.copyWith(fontSize: 12),
        ),
      ],
    );
  }
}

/// Subtle tinted glass informational or warning note.
class InlineNote extends StatelessWidget {
  const InlineNote({
    super.key,
    required this.text,
    this.icon = Icons.info_outline_rounded,
    this.color,
  });

  final String text;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final tone = color ?? colors.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: colors.isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: tone),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.38,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
