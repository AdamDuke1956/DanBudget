import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../domain/engine/allocation_engine.dart';
import '../../commitments/widgets/affordability_simulator_sheet.dart';

class CashflowAdvisorCard extends StatelessWidget {
  const CashflowAdvisorCard({super.key, required this.state});

  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final alloc = state.allocation;
    final dsrPercent = alloc.dsrRatio * 100;
    final monthlySavings = alloc.savings.targetAmount;
    final preset = AllocationPreset.forType(state.employmentType);

    final targetSen = state.savingsTarget;
    final savingsDeficitSen = (targetSen - state.profile.currentSavingsSen)
        .clamp(0, 1 << 40);
    final monthsToEmergencyTarget =
        monthlySavings.sen > 0
            ? (savingsDeficitSen / monthlySavings.sen).ceil()
            : 0;

    final String advice;
    final Color statusColor;
    final String status;

    if (alloc.dsrRatio > preset.needs) {
      statusColor = colors.warning;
      advice =
          'Wants capped at ${alloc.wants.targetAmount.formatted} to protect savings.';
      status = 'Wants capped';
    } else if (alloc.dsrRatio <= 0.25) {
      statusColor = colors.success;
      advice = 'Save ${monthlySavings.formatted} a month to stay on track.';
      status =
          savingsDeficitSen == 0
              ? 'Emergency fund ready'
              : (monthsToEmergencyTarget > 0
                  ? 'Emergency fund in $monthsToEmergencyTarget mo'
                  : 'Emergency fund not started');
    } else {
      statusColor = colors.accent;
      advice = 'Consider waiting before adding another SPayLater payment.';
      status = 'Watch new debt';
    }

    return SurfaceCard(
      borderColor: statusColor.withValues(alpha: 0.28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIcons.badge(
                icon: Icons.insights_rounded,
                color: statusColor,
                size: 18,
                containerSize: 36,
                borderRadius: 11,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Cashflow advice', style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'DSR ${dsrPercent.toStringAsFixed(1)}% · $status',
                      style: text.bodySmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(advice, style: text.bodyMedium),
          const SizedBox(height: 16),
          PressableScale(
            child: OutlinedButton.icon(
              onPressed: () => AffordabilitySimulatorSheet.show(context),
              icon: const Icon(Icons.calculate_outlined, size: 18),
              label: const Text('Check affordability'),
            ),
          ),
        ],
      ),
    );
  }
}
