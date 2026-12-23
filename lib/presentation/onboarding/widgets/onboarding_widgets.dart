import 'package:flutter/material.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glass.dart';

/// Segmented frosted progress indicator shown at the top of the onboarding wizard.
class OnboardingProgressBar extends StatelessWidget {
  const OnboardingProgressBar({
    super.key,
    required this.currentStep,
    required this.totalSteps,
  });

  final int currentStep;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final duration =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220);

    return Row(
      children: List.generate(totalSteps, (i) {
        final reached = i <= currentStep;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i == totalSteps - 1 ? 0 : 6),
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              height: 6,
              decoration: BoxDecoration(
                color: reached ? colors.primary : colors.glassFill,
                borderRadius: BorderRadius.circular(10),
                border:
                    reached
                        ? null
                        : Border.all(color: colors.glassBorder, width: 0.8),
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// A single question and its supporting context.
class OnboardingStepHeader extends StatelessWidget {
  const OnboardingStepHeader({
    super.key,
    this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData? icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.primary.withValues(alpha: 0.3)),
            ),
            child: Icon(icon, color: colors.primary, size: 24),
          ),
          const SizedBox(height: 16),
        ],
        Text(
          title,
          style: text.headlineSmall?.copyWith(fontSize: 26, height: 1.2),
        ),
        const SizedBox(height: 8),
        Text(subtitle, style: text.bodyMedium?.copyWith(color: colors.textSecondary)),
      ],
    );
  }
}

/// Small frosted glass information pill with an icon.
class OnboardingInfoPill extends StatelessWidget {
  const OnboardingInfoPill({
    super.key,
    required this.icon,
    required this.text,
    this.color,
  });

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final effectiveColor = color ?? colors.primary;
    return GlassPanel(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      tint: effectiveColor.withValues(alpha: colors.isDark ? 0.12 : 0.08),
      borderColor: effectiveColor.withValues(alpha: 0.28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: effectiveColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Selectable frosted amount / option chip used for presets.
class OnboardingChip extends StatelessWidget {
  const OnboardingChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: colors.primary.withValues(alpha: 0.18),
      backgroundColor: colors.glassFill,
      side: BorderSide(
        color: selected ? colors.primary : colors.glassBorder,
        width: selected ? 1.3 : 1.0,
      ),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? colors.primary : colors.textPrimary,
      ),
      onSelected: (_) {
        SoundFx.play(Sfx.select);
        onTap();
      },
    );
  }
}

/// Shared input decoration matching the rest of the app's glass sheets.
InputDecoration onboardingInputDecoration({
  required String label,
  String? hint,
  String? prefixText,
  IconData? icon,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixText: prefixText,
    prefixIcon: icon == null ? null : Icon(icon, size: 20),
    counterText: '',
  );
}
