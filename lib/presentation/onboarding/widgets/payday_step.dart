import 'package:flutter/material.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../domain/engine/allocation_engine.dart';
import '../../../domain/engine/employment_type.dart';
import 'onboarding_widgets.dart';

/// An optional recurring cost the user can add during onboarding.
class StarterOption {
  const StarterOption({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.monthlySen,
    required this.dueDay,
  });

  final String id;
  final IconData icon;
  final String title;
  final String subtitle;
  final int monthlySen;
  final int dueDay;

  StarterCommitment toCommitment() => StarterCommitment(
    title: title,
    monthlyPaymentSen: monthlySen,
    dueDayOfMonth: dueDay,
  );
}

/// Offered starter commitments.
const List<StarterOption> kStarterOptions = [
  StarterOption(
    id: 'my50',
    icon: Icons.directions_subway_rounded,
    title: 'My50 Transit Pass',
    subtitle: 'Unlimited RapidKL travel',
    monthlySen: 5000,
    dueDay: 1,
  ),
  StarterOption(
    id: 'internet',
    icon: Icons.wifi_rounded,
    title: 'Monthly Internet Pass',
    subtitle: 'Home Wi-Fi or broadband',
    monthlySen: 10000,
    dueDay: 1,
  ),
  StarterOption(
    id: 'telco',
    icon: Icons.phone_android_rounded,
    title: 'Mobile Plan',
    subtitle: 'Prepaid / postpaid data',
    monthlySen: 3500,
    dueDay: 1,
  ),
];

/// Step 4 - payday, optional starter commitments and a live plan preview.
class PaydayStep extends StatelessWidget {
  final TextEditingController opening;
  const PaydayStep({
    required this.opening,
    super.key,
    required this.employmentType,
    required this.netIncome,
    required this.payday,
    required this.onPaydayChanged,
    required this.selectedStarterIds,
    required this.onStarterToggled,
  });

  final EmploymentType employmentType;
  final Money netIncome;
  final int payday;
  final ValueChanged<int> onPaydayChanged;
  final Set<String> selectedStarterIds;
  final ValueChanged<String> onStarterToggled;

  static const List<int> quickPaydays = [1, 15, 25, 28, 31];

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final selected = kStarterOptions.where(
      (o) => selectedStarterIds.contains(o.id),
    );
    final commitments = Money(
      selected.fold<int>(0, (sum, o) => sum + o.monthlySen),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const OnboardingStepHeader(
          icon: Icons.calendar_month_rounded,
          title: 'Payday & starting bills',
          subtitle: 'Sets your daily pace. Bills are optional.',
        ),
        const SizedBox(height: 22),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    'Payday of the month',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                    ),
                  ),
                  Text(
                    _ordinal(payday),
                    key: const Key('onboarding_payday_label'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: colors.primary,
                  inactiveTrackColor: colors.glassBorder,
                  thumbColor: colors.primary,
                  overlayColor: colors.primary.withValues(alpha: 0.15),
                ),
                child: Slider(
                  key: const Key('onboarding_payday_slider'),
                  min: 1,
                  max: 31,
                  divisions: 30,
                  value: payday.toDouble(),
                  onChanged: (v) {
                    final next = v.round();
                    if (next != payday) {
                      SoundFx.play(Sfx.select);
                      onPaydayChanged(next);
                    }
                  },
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in quickPaydays)
                    OnboardingChip(
                      label: _ordinal(d),
                      selected: payday == d,
                      onTap: () => onPaydayChanged(d),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.all(14),
          child: TextField(
            controller: opening,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Main bank balance',
              prefixText: 'RM ',
              helperText: 'Current available cash (optional).',
              helperMaxLines: 3,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Monthly necessities (optional)',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        for (final option in kStarterOptions) ...[
          _StarterTile(
            option: option,
            selected: selectedStarterIds.contains(option.id),
            onTap: () {
              SoundFx.play(Sfx.select);
              onStarterToggled(option.id);
            },
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 10),
        _PlanPreview(
          employmentType: employmentType,
          netIncome: netIncome,
          commitments: commitments,
        ),
      ],
    );
  }

  static String _ordinal(int n) {
    if (n == 31) return 'Last day';
    if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
    switch (n % 10) {
      case 1:
        return '${n}st';
      case 2:
        return '${n}nd';
      case 3:
        return '${n}rd';
      default:
        return '${n}th';
    }
  }
}

class _StarterTile extends StatelessWidget {
  const _StarterTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final StarterOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final animDuration =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200);
    final br = BorderRadius.circular(20);

    return PressableScale(
      child: GestureDetector(
        key: Key('starter_${option.id}'),
        onTap: onTap,
        child: AnimatedContainer(
          duration: animDuration,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: br,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors:
                  selected
                      ? [
                        colors.primary.withValues(
                          alpha: colors.isDark ? 0.16 : 0.12,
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
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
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
                            ? colors.primary.withValues(alpha: 0.3)
                            : colors.glassBorder,
                  ),
                ),
                child: Icon(
                  option.icon,
                  size: 20,
                  color: selected ? colors.primary : colors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      '${option.subtitle} • ${Money(option.monthlySen).formatted}/mo',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedSwitcher(
                duration: animDuration,
                child: Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.add_circle_outline_rounded,
                  key: ValueKey(selected),
                  color: selected ? colors.primary : colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanPreview extends StatelessWidget {
  const _PlanPreview({
    required this.employmentType,
    required this.netIncome,
    required this.commitments,
  });

  final EmploymentType employmentType;
  final Money netIncome;
  final Money commitments;

  @override
  Widget build(BuildContext context) {
    final alloc = AllocationEngine.calculate(
      netSalary: netIncome,
      totalCommitments: commitments,
      debtPayments: Money.zero,
      employmentType: employmentType,
    );
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LedgerHeading('Your monthly plan'),
          Text(
            'Take-home pay · ${netIncome.formatted}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          AllocationBreakdown(alloc),
        ],
      ),
    );
  }
}
