import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../domain/engine/allocation_engine.dart';
import '../../commitments/widgets/affordability_simulator_sheet.dart';

class CashflowAdvisorCard extends StatelessWidget {
  const CashflowAdvisorCard({super.key, required this.state});

  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final alloc = state.allocation;
    final dsrPercent = alloc.dsrRatio * 100;
    final monthlySavings = alloc.savings.targetAmount;
    final preset = AllocationPreset.forType(state.employmentType);

    // Emergency fund target: 3 months of Needs.
    final threeMonthsNeedsSen = alloc.needs.targetAmount.sen * 3;
    final savingsDeficitSen = (threeMonthsNeedsSen -
            state.profile.currentSavingsSen)
        .clamp(0, 1 << 40);
    final monthsToEmergencyTarget =
        monthlySavings.sen > 0
            ? (savingsDeficitSen / monthlySavings.sen).ceil()
            : 0;

    final String advice;
    final Color statusColor;
    final String status;

    if (alloc.dsrRatio > preset.needs) {
      statusColor = AppColors.warning;
      advice =
          'Wants capped at ${alloc.wants.targetAmount.formatted} to protect savings.';
      status = 'Wants capped';
    } else if (alloc.dsrRatio <= 0.25) {
      statusColor = AppColors.success;
      advice = 'Save ${monthlySavings.formatted} a month to stay on track.';
      status =
          savingsDeficitSen == 0
              ? 'Emergency fund ready'
              : (monthsToEmergencyTarget > 0
                  ? 'Emergency fund in $monthsToEmergencyTarget mo'
                  : 'Emergency fund not started');
    } else {
      statusColor = AppColors.accent;
      advice = 'Consider waiting before adding another SPayLater payment.';
      status = 'Watch new debt';
    }

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LedgerHeading('Cashflow advice'),
          Text(
            'DSR ${dsrPercent.toStringAsFixed(1)}% · $status',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: statusColor),
          ),
          const SizedBox(height: 8),
          Text(advice),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => AffordabilitySimulatorSheet.show(context),
            icon: const Icon(Icons.calculate_outlined, size: 18),
            label: const Text('Check affordability'),
          ),
        ],
      ),
    );
  }
}
