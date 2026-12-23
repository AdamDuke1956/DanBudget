import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../data/providers/database_providers.dart';
import '../../../domain/engine/allocation_engine.dart';
import '../../../domain/engine/safe_to_spend_calculator.dart';

class AffordabilitySimulatorSheet extends ConsumerStatefulWidget {
  const AffordabilitySimulatorSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showGlassSheet(
      context,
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
    final colors = AppColors.of(context);
    final stateAsync = ref.watch(dashboardStateProvider);

    return stateAsync.when(
      loading:
          () => const GlassSheetScaffold(
            title: 'Affordability check',
            leadingIcon: Icons.calculate_rounded,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
      error:
          (_, __) => GlassSheetScaffold(
            title: 'Affordability check',
            leadingIcon: Icons.calculate_rounded,
            children: [
              TextButton(
                onPressed: () => ref.invalidate(dashboardStateProvider),
                child: const Text('Retry estimate'),
              ),
            ],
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

        final dailyDiff = currentDaily.sen - simulatedSafe.safeDailyAmount.sen;

        final (verdictColor, verdictIcon, verdictTitle, verdictDesc) =
            simulatedDsr <= 35
                ? (
                  colors.success,
                  Icons.check_circle_rounded,
                  'Affordable',
                  'DSR stays at ${simulatedDsr.toStringAsFixed(1)}% (under the 35% safe limit).',
                )
                : simulatedDsr <= 50
                ? (
                  colors.warning,
                  Icons.warning_rounded,
                  'Moderate Stretch',
                  'DSR rises to ${simulatedDsr.toStringAsFixed(1)}% and trims your Wants budget.',
                )
                : (
                  colors.danger,
                  Icons.error_rounded,
                  'High Debt Load',
                  'DSR reaches ${simulatedDsr.toStringAsFixed(1)}%. Over half of take-home pay goes to fixed debt.',
                );

        return GlassSheetScaffold(
          title: 'Affordability check',
          subtitle:
              'Estimate how a new payment affects your DSR and daily budget',
          leadingIcon: Icons.calculate_rounded,
          bottom: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          ),
          children: [
            AmountHeroField(
              controller: _monthlyCostController,
              label: 'Monthly payment',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            FormSection(
              title: 'Purchase details',
              children: [
                TextField(
                  controller: _titleController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Purchase name',
                    prefixIcon: Icon(Icons.shopping_bag_outlined, size: 20),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _tenureController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Number of months',
                    prefixIcon: Icon(Icons.timelapse_rounded, size: 20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (!valid)
              const InlineNote(
                text:
                    'Enter a purchase, a positive monthly payment and a repayment period.',
              )
            else ...[
              AnimatedSwitcher(
                duration:
                    MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                child: GlassPanel(
                  key: ValueKey(verdictTitle),
                  radius: 20,
                  padding: const EdgeInsets.all(16),
                  tint: verdictColor.withValues(
                    alpha: colors.isDark ? 0.14 : 0.09,
                  ),
                  borderColor: verdictColor.withValues(alpha: 0.38),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Icon(verdictIcon, color: verdictColor, size: 20),
                          Text(
                            verdictTitle,
                            style: TextStyle(
                              color: verdictColor,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        verdictDesc,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.textPrimary,
                          height: 1.38,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildMetricComparison(
                context,
                title: 'Debt service ratio',
                current: '${currentDsr.toStringAsFixed(1)}%',
                simulated: '${simulatedDsr.toStringAsFixed(1)}%',
              ),
              const SizedBox(height: 10),
              _buildMetricComparison(
                context,
                title: 'Safe to spend per day',
                current: currentDaily.formatted,
                simulated: simulatedSafe.safeDailyAmount.formatted,
                diffLabel:
                    dailyDiff > 0 ? '−${Money(dailyDiff).formatted}/day' : null,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildMetricComparison(
    BuildContext context, {
    required String title,
    required String current,
    required String simulated,
    String? diffLabel,
  }) {
    final colors = AppColors.of(context);
    return GlassPanel(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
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
                color: colors.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
