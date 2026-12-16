import 'package:flutter/material.dart';
import '../../../core/widgets/save_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../domain/engine/allocation_engine.dart';
import '../../../domain/engine/safe_to_spend_calculator.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../data/providers/database_providers.dart';

class AffordabilitySimulatorSheet extends ConsumerStatefulWidget {
  const AffordabilitySimulatorSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AffordabilitySimulatorSheet(),
    );
  }

  @override
  ConsumerState<AffordabilitySimulatorSheet> createState() =>
      _AffordabilitySimulatorSheetState();
}

class _AffordabilitySimulatorSheetState
    extends ConsumerState<AffordabilitySimulatorSheet> {
  final _titleController = TextEditingController(text: 'New Gadget / BNPL');
  final _monthlyCostController = TextEditingController(text: '150');
  final _tenureController = TextEditingController(text: '12');

  @override
  void dispose() {
    _titleController.dispose();
    _monthlyCostController.dispose();
    _tenureController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(dashboardStateProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: 24 + bottomInset,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: stateAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (_, __) => TextButton(
              onPressed: () => ref.invalidate(dashboardStateProvider),
              child: const Text('Retry estimate'),
            ),
        data: (state) {
          final netSalary = state.netSalary.netSalary;
          final currentCommitments = state.allocation.totalCommitments;

          final proposedMoney =
              Money.tryParse(_monthlyCostController.text) ?? Money.zero;
          final proposedSen = proposedMoney.sen;
          final tenure = int.tryParse(_tenureController.text.trim()) ?? 0;
          final valid =
              proposedSen > 0 &&
              tenure > 0 &&
              _titleController.text.trim().isNotEmpty;
          final profile = state.profile;
          final simulatedTotalCommitments = currentCommitments + proposedMoney;
          final simulatedAllocation = AllocationEngine.calculate(
            netSalary: netSalary,
            totalCommitments: simulatedTotalCommitments,
            debtPayments: Money(state.budget.debt + proposedSen),
            employmentType: state.employmentType,
            targetPreset: AllocationPreset.getPreset(
              presetKey: profile.budgetPreset,
              type: state.employmentType,
              customNeeds: profile.customNeedsRatio,
              customWants: profile.customWantsRatio,
              customSavings: profile.customSavingsRatio,
              customGiving: profile.customGivingRatio,
            ),
          );

          final currentDsr = state.allocation.dsrRatio * 100;
          final simulatedDsr = simulatedAllocation.dsrRatio * 100;

          final currentDaily = state.safeToSpend.safeDailyAmount;
          final remainingSimulatedFlexible = Money(
            (simulatedAllocation.needs.flexibleAmount.sen +
                    simulatedAllocation.wants.targetAmount.sen -
                    state.totalSpentThisCycle.sen)
                .clamp(0, double.infinity)
                .toInt(),
          );

          final simulatedSafe = SafeToSpendCalculator.calculate(
            remainingFlexibleBudget: remainingSimulatedFlexible,
            cycle: state.cycle,
            unpaidCommitmentsBeforePayday: Money(
              state.budget.reserved + proposedSen,
            ),
            currentDate: DateTime.now(),
            paydayDayOfMonth: profile.paydayDayOfMonth,
            liquidOnHand:
                state.planning.needsBalance ? null : state.totalLiquidOnHand,
            workdaysOnly: profile.workdaysOnlySafeToSpend,
          );

          final dailyDiff =
              currentDaily.sen - simulatedSafe.safeDailyAmount.sen;

          Color verdictColor;
          IconData verdictIcon;
          String verdictTitle;
          String verdictDesc;

          if (simulatedDsr <= 35) {
            verdictColor = AppColors.success;
            verdictIcon = Icons.check_circle_rounded;
            verdictTitle = 'Affordable';
            verdictDesc =
                'DSR stays at ${simulatedDsr.toStringAsFixed(1)}% (under the 35% safe limit).';
          } else if (simulatedDsr <= 50) {
            verdictColor = AppColors.warning;
            verdictIcon = Icons.warning_rounded;
            verdictTitle = 'Moderate Stretch';
            verdictDesc =
                'DSR rises to ${simulatedDsr.toStringAsFixed(1)}% and trims your Wants budget.';
          } else {
            verdictColor = AppColors.danger;
            verdictIcon = Icons.error_rounded;
            verdictTitle = 'High Debt Load';
            verdictDesc =
                'DSR reaches ${simulatedDsr.toStringAsFixed(1)}%. Over half of take-home pay goes to fixed debt.';
          }

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.outline,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  'Affordability check',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Estimate how a new SPayLater payment would affect your monthly debt and daily budget.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _titleController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Purchase name'),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _monthlyCostController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Monthly payment',
                    prefixText: 'RM ',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _tenureController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Number of months',
                  ),
                ),
                const SizedBox(height: 16),
                if (!valid)
                  const Text(
                    'Enter a purchase, a positive monthly payment and a repayment period.',
                  )
                else ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: verdictColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: verdictColor.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Icon(verdictIcon, color: verdictColor, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              verdictTitle,
                              style: TextStyle(
                                color: verdictColor,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          verdictDesc,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  _buildMetricComparison(
                    title: 'Debt service ratio',
                    current: '${currentDsr.toStringAsFixed(1)}%',
                    simulated: '${simulatedDsr.toStringAsFixed(1)}%',
                  ),
                  const SizedBox(height: 12),
                  _buildMetricComparison(
                    title: 'Safe to spend per day',
                    current: currentDaily.formatted,
                    simulated: simulatedSafe.safeDailyAmount.formatted,
                    diffLabel:
                        dailyDiff > 0
                            ? '−${Money(dailyDiff).formatted}/day'
                            : null,
                  ),
                ],
                const SizedBox(height: 20),
                SaveButton(
                  label: 'Add commitment',
                  onPressed:
                      !valid
                          ? null
                          : () async {
                            await ref
                                .read(commitmentRepositoryProvider)
                                .addCommitment(
                                  title: _titleController.text.trim(),
                                  type: 'spaylater',
                                  totalAmountSen: proposedSen * tenure,
                                  monthlyPaymentSen: proposedSen,
                                  remainingAmountSen: proposedSen * tenure,
                                  totalTenureMonths: tenure,
                                  remainingTenureMonths: tenure,
                                  dueDayOfMonth: 10,
                                );
                            if (context.mounted) {
                              Navigator.of(context).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Added ${_titleController.text.trim()} to commitments',
                                  ),
                                ),
                              );
                            }
                          },
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetricComparison({
    required String title,
    required String current,
    required String simulated,
    String? diffLabel,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'Now · $current',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                'Estimate · $simulated',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
          if (diffLabel != null) ...[
            const SizedBox(height: 4),
            Text(
              diffLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
