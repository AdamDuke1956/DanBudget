import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/ledger.dart';
import '../../core/widgets/surface_card.dart';
import '../../data/providers/dashboard_provider.dart';
import '../../data/providers/tax_provider.dart';
import '../tax/tax_optimizer_screen.dart';
import 'widgets/planning_tools.dart';
import 'widgets/adjust_plan_sheet.dart';
import 'widgets/cashflow_advisor_card.dart';
import 'widgets/salary_edit_sheet.dart';

class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gutter = pageGutter(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ref
            .watch(dashboardStateProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error:
                  (_, __) => LoadFailure(
                    'Couldn’t load your plan.',
                    retry: () => ref.invalidate(dashboardStateProvider),
                  ),
              data: (state) {
                final net = state.netSalary;
                final intern = state.employmentType.isIntern;
                final allocation = state.allocation;
                return ListView(
                  padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 24),
                  children: [
                    LedgerHeading(
                      'Plan',
                      page: true,
                      action: TextButton.icon(
                        onPressed:
                            () => SalaryEditSheet.show(context, state.profile),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: Text(intern ? 'Edit allowance' : 'Edit salary'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      intern ? 'Monthly allowance' : 'Monthly take-home pay',
                      style: text.bodySmall,
                    ),
                    LedgerAmount(net.netSalary.sen, primary: true),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      shape: const Border(),
                      collapsedShape: const Border(),
                      title: Text('Pay breakdown', style: text.titleMedium),
                      children: [
                        LedgerRow(
                          intern ? 'Allowance' : 'Gross salary',
                          net.grossSalary.formatted,
                        ),
                        if (net.allowances.sen > 0)
                          LedgerRow(
                            'Fixed allowances',
                            '+${net.allowances.formatted}',
                          ),
                        if (intern)
                          const LedgerRow('EPF, SOCSO and EIS', 'Exempt')
                        else ...[
                          LedgerRow(
                            'EPF / KWSP (${(state.profile.epfRate * 100).round()}%)',
                            '−${net.epfEmployee.formatted}',
                          ),
                          LedgerRow(
                            'SOCSO / PERKESO',
                            '−${net.socsoEmployee.formatted}',
                          ),
                          LedgerRow(
                            'EIS / SIP',
                            '−${net.eisEmployee.formatted}',
                          ),
                          if (net.pcbTax.sen > 0)
                            LedgerRow('PCB / MTD', '−${net.pcbTax.formatted}'),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const LedgerHeading('Monthly allocation'),
                          AllocationBreakdown(allocation, detailed: true),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed:
                                () => AdjustPlanSheet.show(
                                  context,
                                  profile: state.profile,
                                  netSalary: net.netSalary,
                                  totalCommitments: allocation.totalCommitments,
                                ),
                            icon: const Icon(Icons.tune, size: 20),
                            label: const Text('Adjust plan'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    PlanningTools(state),
                    if (state.profile.aiAdviceEnabled) ...[
                      const SizedBox(height: 16),
                      CashflowAdvisorCard(state: state),
                    ],
                    if (!intern) ...[
                      const SizedBox(height: 16),
                      const _TaxSummary(),
                    ],
                  ],
                );
              },
            ),
      ),
    );
  }
}

class _TaxSummary extends ConsumerWidget {
  const _TaxSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(taxDashboardProvider).value;
    final result = data?.taxResult;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LedgerHeading('Income tax (Form BE)'),
          if (data != null && result != null) ...[
            Text(
              'YA ${data.assessmentYear} · Marginal rate ${result.marginalRatePercentLabel}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            LedgerRow(
              result.netRefundOrPayable.sen == 0
                  ? 'Tax balance'
                  : result.isRefund
                  ? 'Estimated refund'
                  : 'Estimated payable',
              (result.isRefund
                      ? result.estimatedRefund
                      : result.additionalTaxPayable)
                  .formatted,
            ),
            const Divider(),
            LedgerRow(
              'Statutory reliefs',
              result.totalStatutoryReliefs.formatted,
            ),
          ],
          OutlinedButton(
            onPressed:
                () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TaxOptimizerScreen()),
                ),
            child: const Text('View income tax'),
          ),
        ],
      ),
    );
  }
}
