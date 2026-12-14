import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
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
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  void _select(EmploymentType type) {
    HapticFeedback.selectionClick();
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
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color:
            selected ? colors.primary.withValues(alpha: .10) : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? colors.primary : colors.controlOutline,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      type.isIntern
                          ? Icons.school_outlined
                          : Icons.work_outline,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(title, style: text.titleMedium)),
                    Icon(
                      selected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: selected ? colors.primary : colors.textSecondary,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(description),
                const SizedBox(height: 8),
                Text(badge, style: text.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
