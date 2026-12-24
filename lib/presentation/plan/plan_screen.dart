import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback/sound_fx.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_icons.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/ledger.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/surface_card.dart';
import '../../data/providers/dashboard_provider.dart';
import '../../data/providers/tax_provider.dart';
import '../tax/tax_optimizer_screen.dart';
import 'widgets/adjust_plan_sheet.dart';
import 'widgets/cashflow_advisor_card.dart';
import 'widgets/planning_tools.dart';
import 'widgets/salary_edit_sheet.dart';

class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  bool _payBreakdownExpanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final gutter = pageGutter(context);
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 240);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ref
            .watch(dashboardStateProvider)
            .when(
              loading: () => const DashboardSkeleton(),
              error:
                  (_, __) => LoadFailure(
                    'Couldn’t load your plan.',
                    retry: () => ref.invalidate(dashboardStateProvider),
                  ),
              data: (state) {
                final net = state.netSalary;
                final intern = state.employmentType.isIntern;
                final allocation = state.allocation;
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    16,
                    gutter,
                    16 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                    FadeSlideIn(
                      index: 0,
                      child: LedgerHeading(
                        'Plan',
                        page: true,
                        action: TextButton.icon(
                          onPressed:
                              () =>
                                  SalaryEditSheet.show(context, state.profile),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(
                            intern ? 'Edit allowance' : 'Edit salary',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FadeSlideIn(
                      index: 1,
                      child: GlassSheenOverlay(
                        radius: 24,
                        child: GlassPanel(
                          radius: 24,
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                          tint: Color.alphaBlend(
                            colors.primary.withValues(
                              alpha: colors.isDark ? 0.14 : 0.06,
                            ),
                            colors.surface,
                          ),
                          borderColor: colors.primary.withValues(alpha: 0.42),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                intern
                                    ? 'Monthly allowance'
                                    : 'Monthly take-home pay',
                                style: text.titleMedium?.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              LedgerAmount(net.netSalary.sen, primary: true),
                              const SizedBox(height: 14),
                              Material(
                                type: MaterialType.transparency,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    SoundFx.play(Sfx.select);
                                    setState(
                                      () =>
                                          _payBreakdownExpanded =
                                              !_payBreakdownExpanded,
                                    );
                                  },
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minHeight: 50,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceHigh,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: colors.outline,
                                        width: 1.3,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Pay breakdown',
                                            style: text.titleMedium,
                                          ),
                                        ),
                                        AnimatedRotation(
                                          turns:
                                              _payBreakdownExpanded ? 0.5 : 0.0,
                                          duration: animDuration,
                                          curve: Curves.easeOutCubic,
                                          child: Icon(
                                            Icons.expand_more_rounded,
                                            size: 24,
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              AnimatedDisclosure(
                                expanded: _payBreakdownExpanded,
                                duration: const Duration(milliseconds: 240),
                                fade: false,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: GlassPanel(
                                    radius: 16,
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      6,
                                      14,
                                      10,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        LedgerRow(
                                          intern ? 'Allowance' : 'Gross salary',
                                          net.grossSalary.formatted,
                                        ),
                                        if (net.allowances.sen > 0) ...[
                                          const Divider(),
                                          LedgerRow(
                                            'Fixed allowances',
                                            '+${net.allowances.formatted}',
                                          ),
                                        ],
                                        const Divider(),
                                        if (intern)
                                          const LedgerRow(
                                            'EPF, SOCSO and EIS',
                                            'Exempt',
                                          )
                                        else ...[
                                          LedgerRow(
                                            'EPF / KWSP (${(state.profile.epfRate * 100).round()}%)',
                                            '−${net.epfEmployee.formatted}',
                                          ),
                                          const Divider(),
                                          LedgerRow(
                                            'SOCSO / PERKESO',
                                            '−${net.socsoEmployee.formatted}',
                                          ),
                                          const Divider(),
                                          LedgerRow(
                                            'EIS / SIP',
                                            '−${net.eisEmployee.formatted}',
                                          ),
                                          if (net.pcbTax.sen > 0) ...[
                                            const Divider(),
                                            LedgerRow(
                                              'PCB / MTD',
                                              '−${net.pcbTax.formatted}',
                                            ),
                                          ],
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      index: 2,
                      child: SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const LedgerHeading('Monthly allocation'),
                            AllocationBreakdown(allocation, detailed: true),
                            const SizedBox(height: 14),
                            PressableScale(
                              child: FilledButton.icon(
                                onPressed:
                                    () => AdjustPlanSheet.show(
                                      context,
                                      profile: state.profile,
                                      netSalary: net.netSalary,
                                      totalCommitments:
                                          allocation.totalCommitments,
                                    ),
                                icon: const Icon(Icons.tune_rounded, size: 20),
                                label: const Text('Adjust plan'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(index: 3, child: PlanningTools(state)),
                    if (state.profile.aiAdviceEnabled) ...[
                      const SizedBox(height: 16),
                      FadeSlideIn(
                        index: 4,
                        child: CashflowAdvisorCard(state: state),
                      ),
                    ],
                    if (!intern) ...[
                      const SizedBox(height: 16),
                      const FadeSlideIn(index: 5, child: _TaxSummary()),
                    ],
                  ],
                ),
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
    final colors = AppColors.of(context);
    final data = ref.watch(taxDashboardProvider).value;
    final result = data?.taxResult;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIcons.badge(
                icon: Icons.account_balance_rounded,
                color: colors.accent,
                size: 18,
                containerSize: 36,
                borderRadius: 11,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Income tax (Form BE)',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (data != null && result != null)
                      Text(
                        'YA ${data.assessmentYear} · Marginal rate ${result.marginalRatePercentLabel}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (data != null && result != null) ...[
            const SizedBox(height: 8),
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
              color: result.isRefund ? colors.success : colors.warning,
            ),
            const Divider(),
            LedgerRow(
              'Statutory reliefs',
              result.totalStatutoryReliefs.formatted,
            ),
          ],
          const SizedBox(height: 12),
          PressableScale(
            child: OutlinedButton.icon(
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const TaxOptimizerScreen(),
                    ),
                  ),
              icon: const Icon(Icons.open_in_new_rounded, size: 17),
              label: const Text('View income tax'),
            ),
          ),
        ],
      ),
    );
  }
}
