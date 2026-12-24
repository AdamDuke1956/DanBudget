import 'package:flutter/material.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glass.dart';

/// A single clear question and its supporting context for onboarding steps.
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
              color: colors.primary.withValues(
                alpha: colors.isDark ? 0.20 : 0.12,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.4),
                width: 1.5,
              ),
            ),
            child: Icon(icon, color: colors.primary, size: 25),
          ),
          const SizedBox(height: 12),
        ],
        Text(
          title,
          style: text.headlineSmall?.copyWith(fontSize: 26, height: 1.2),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: text.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
      ],
    );
  }
}

/// High-contrast information note with an icon.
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
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      tint: Color.alphaBlend(
        effectiveColor.withValues(alpha: colors.isDark ? 0.16 : 0.09),
        colors.surface,
      ),
      borderColor: effectiveColor.withValues(alpha: 0.42),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: effectiveColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.45,
                fontWeight: FontWeight.w500,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Large selectable preset chip for onboarding options.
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
      showCheckmark: true,
      checkmarkColor: colors.onPrimary,
      selectedColor: colors.primary,
      backgroundColor: colors.surface,
      side: BorderSide(
        color: selected ? colors.primary : colors.outline,
        width: selected ? 1.8 : 1.4,
      ),
      labelStyle: TextStyle(
        fontSize: 14.5,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
        color: selected ? colors.onPrimary : colors.textPrimary,
      ),
      onSelected: (_) {
        SoundFx.play(Sfx.select);
        onTap();
      },
    );
  }
}

/// Shared input decoration matching the rest of the app's high-contrast forms.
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
    prefixIcon: icon == null ? null : Icon(icon, size: 22),
    counterText: '',
  );
}
