import 'package:flutter/material.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glass.dart';
import '../../../domain/engine/employment_type.dart';
import 'onboarding_widgets.dart';

/// Step 2 - choose between Internship and Full-Time employment.
class EmploymentStep extends StatelessWidget {
  const EmploymentStep({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final EmploymentType? selected;
  final ValueChanged<EmploymentType> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const OnboardingStepHeader(
          icon: Icons.explore_rounded,
          title: "What's your current status?",
          subtitle:
              'This decides how DanBudget calculates your take-home pay and splits your budget.',
        ),
        const SizedBox(height: 24),
        _EmploymentCard(
          key: const Key('employment_intern'),
          type: EmploymentType.intern,
          title: 'Internship / Student',
          description:
              'Monthly allowance or stipend. No EPF, SOCSO or EIS deductions.',
          badge: 'Budget split 60 / 20 / 15 / 5',
          selected: selected == EmploymentType.intern,
          onTap: () => _select(EmploymentType.intern),
        ),
        const SizedBox(height: 14),
        _EmploymentCard(
          key: const Key('employment_full_time'),
          type: EmploymentType.fullTime,
          title: 'Full-Time Employment',
          description:
              'Standard salary with EPF, SOCSO, EIS and estimated PCB tax.',
          badge: 'Budget split 40 / 30 / 20 / 10',
          selected: selected == EmploymentType.fullTime,
          onTap: () => _select(EmploymentType.fullTime),
        ),
        const SizedBox(height: 16),
        Text(
          'You can switch to Full-Time later when you graduate.',
          style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
        ),
      ],
    );
  }

  void _select(EmploymentType type) {
    SoundFx.play(Sfx.select);
    onSelected(type);
  }
}

class _EmploymentCard extends StatelessWidget {
  const _EmploymentCard({
    super.key,
    required this.type,
    required this.title,
    required this.description,
    required this.badge,
    required this.selected,
    required this.onTap,
  });

  final EmploymentType type;
  final String title;
  final String description;
  final String badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final animDuration =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200);
    final br = BorderRadius.circular(22);

    return Semantics(
      selected: selected,
      button: true,
      child: PressableScale(
        child: AnimatedContainer(
          duration: animDuration,
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            borderRadius: br,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors:
                  selected
                      ? [
                        colors.primary.withValues(
                          alpha: colors.isDark ? 0.18 : 0.13,
                        ),
                        colors.glassFill,
                      ]
                      : [
                        Color.alphaBlend(
                          colors.glassHighlight.withValues(
                            alpha: colors.isDark ? 0.08 : 0.45,
                          ),
                          colors.glassFill,
                        ),
                        colors.glassFill,
                      ],
            ),
            border: Border.all(
              color: selected ? colors.primary : colors.glassBorder,
              width: selected ? 1.5 : 1.0,
            ),
            boxShadow:
                !colors.isDark && colors.cardShadow != null
                    ? [colors.cardShadow!]
                    : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: br,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color:
                                selected
                                    ? colors.primary.withValues(alpha: 0.18)
                                    : colors.glassFill,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color:
                                  selected
                                      ? colors.primary.withValues(alpha: 0.35)
                                      : colors.glassBorder,
                            ),
                          ),
                          child: Icon(
                            type.isIntern
                                ? Icons.school_outlined
                                : Icons.work_outline_rounded,
                            size: 19,
                            color:
                                selected
                                    ? colors.primary
                                    : colors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(title, style: text.titleMedium)),
                        const SizedBox(width: 8),
                        AnimatedSwitcher(
                          duration: animDuration,
                          child: Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            key: ValueKey(selected),
                            color:
                                selected
                                    ? colors.primary
                                    : colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(description, style: text.bodyMedium),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color:
                            selected
                                ? colors.primary.withValues(alpha: 0.14)
                                : colors.glassFill,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                              selected
                                  ? colors.primary.withValues(alpha: 0.3)
                                  : colors.glassBorder,
                        ),
                      ),
                      child: Text(
                        badge,
                        style: text.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color:
                              selected ? colors.primary : colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
