import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/commitment_labels.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/motion.dart';
import '../../../data/local/app_database.dart';
import '../../../domain/engine/commitment_classifier.dart';
import '../../../domain/engine/debt_planner.dart';

class DebtPayoffSheet extends StatefulWidget {
  const DebtPayoffSheet({
    super.key,
    required this.commitments,
    this.referenceDate,
  });

  final List<CommitmentsTableData> commitments;
  final DateTime? referenceDate;

  static void show(
    BuildContext context,
    List<CommitmentsTableData> commitments,
  ) {
    showGlassSheet(
      context,
      builder: (_) => DebtPayoffSheet(commitments: commitments),
    );
  }

  @override
  State<DebtPayoffSheet> createState() => _DebtPayoffSheetState();
}

class _DebtPayoffSheetState extends State<DebtPayoffSheet> {
  static const Map<int, String> _extraOptions = {
    0: '+RM 0',
    5000: '+RM 50',
    10000: '+RM 100',
    20000: '+RM 200',
    50000: '+RM 500',
  };

  DebtPayoffStrategy _strategy = DebtPayoffStrategy.snowball;
  int _extraMonthlySen = 0;
  int? _previousMonthsToDebtFree;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final items =
        widget.commitments
            .where(
              (c) =>
                  c.isActive &&
                  !CommitmentClassifier.isRecurringBillType(c.type) &&
                  c.remainingAmountSen > 0,
            )
            .map(_toCommitmentItem)
            .toList();

    final extraMoney = Money(_extraMonthlySen);
    final startDate = widget.referenceDate ?? DateTime.now();
    final snowballPlan = DebtPlanner.calculateSnowball(
      items,
      extraMonthlyPayment: extraMoney,
      startDate: startDate,
    );
    final avalanchePlan = DebtPlanner.calculateAvalanche(
      items,
      extraMonthlyPayment: extraMoney,
      startDate: startDate,
    );
    final plan =
        _strategy == DebtPayoffStrategy.snowball ? snowballPlan : avalanchePlan;
    final monthFmt = DateFormat('MMM yyyy');

    final avalancheEdgeSen =
        snowballPlan.estimatedInterestCost.sen -
        avalanchePlan.estimatedInterestCost.sen;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 220);

    return GlassSheetScaffold(
      title: 'Payoff plan',
      subtitle:
          _strategy == DebtPayoffStrategy.snowball
              ? 'Clear smallest balances first and roll payments forward'
              : 'Attack highest interest rates first and roll payments forward',
      leadingIcon: Icons.timeline_rounded,
      children: [
        LedgerFilters<DebtPayoffStrategy>(
          options: const {
            DebtPayoffStrategy.snowball: 'Snowball',
            DebtPayoffStrategy.avalanche: 'Avalanche',
          },
          selected: _strategy,
          onChanged:
              (value) => setState(() {
                _previousMonthsToDebtFree = plan.estimatedMonthsToDebtFree;
                _strategy = value;
              }),
        ),
        if (plan.milestones.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Extra monthly payment',
            style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ChoicePills<int>(
            options: _extraOptions,
            selected: _extraMonthlySen,
            onChanged:
                (value) => setState(() {
                  _previousMonthsToDebtFree = plan.estimatedMonthsToDebtFree;
                  _extraMonthlySen = value;
                }),
          ),
        ],
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: animDuration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder:
              (currentChild, previousChildren) => Stack(
                alignment: Alignment.topCenter,
                children: [
                  ...previousChildren,
                  if (currentChild != null) currentChild,
                ],
              ),
          transitionBuilder: (child, animation) {
            if (reduceMotion) return child;
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.02),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: Column(
            key: ValueKey((_strategy, _extraMonthlySen)),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassPanel(
                radius: 20,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LedgerRow(
                      'Outstanding debt',
                      plan.totalRemainingDebt.formatted,
                    ),
                    if (plan.milestones.isNotEmpty) ...[
                      const Divider(),
                      LedgerRow(
                        'Monthly budget',
                        '${plan.totalMonthlyBudget.formatted}/mo',
                        detail:
                            _extraMonthlySen > 0
                                ? '${plan.totalMonthlyCommitments.formatted} min + ${plan.extraMonthlyPayment.formatted} extra'
                                : 'Current minimum instalments rolled forward',
                      ),
                      const Divider(),
                      _DebtFreeRow(
                        months: plan.estimatedMonthsToDebtFree,
                        beginMonths: _previousMonthsToDebtFree,
                        detail: [
                          if (plan.debtFreeDate != null)
                            monthFmt.format(plan.debtFreeDate!),
                          if (plan.monthsSaved > 0)
                            '${plan.monthsSaved} mo faster than ${plan.baselineMonthsToDebtFree}m minimums',
                        ].join(' · '),
                      ),
                      const Divider(),
                      if (_strategy == DebtPayoffStrategy.snowball)
                        LedgerRow(
                          'First debt cleared',
                          plan.firstWinMonth != null
                              ? 'Month ${plan.firstWinMonth}'
                              : '—',
                          color: colors.success,
                          detail:
                              plan.milestones.isNotEmpty
                                  ? 'Frees ${plan.milestones.first.item.monthlyAmount.formatted}/mo to roll into next debt'
                                  : null,
                        )
                      else
                        LedgerRow(
                          'Est. interest saved',
                          plan.estimatedInterestSaved.sen > 0
                              ? '~${plan.estimatedInterestSaved.formatted}'
                              : 'RM 0.00',
                          color:
                              plan.estimatedInterestSaved.sen > 0
                                  ? colors.success
                                  : colors.textSecondary,
                          detail:
                              avalancheEdgeSen > 0
                                  ? 'Vs minimums · ~${Money(avalancheEdgeSen).formatted} less interest than Snowball'
                                  : 'Prioritizes highest rate first to cut carrying cost',
                        ),
                    ],
                  ],
                ),
              ),
              if (plan.milestones.length > 1 || _extraMonthlySen > 0) ...[
                const SizedBox(height: 10),
                GlassPanel(
                  radius: 16,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  tint: colors.primary.withValues(
                    alpha: colors.isDark ? 0.10 : 0.06,
                  ),
                  borderColor: colors.primary.withValues(alpha: 0.24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.autorenew_rounded,
                        size: 16,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Keep paying ${plan.totalMonthlyBudget.formatted}/mo total. As each debt clears, its monthly payment automatically rolls into the next one.',
                          style: text.bodySmall?.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              if (plan.milestones.isEmpty)
                GlassPanel(
                  radius: 18,
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'No active debts to pay off',
                    textAlign: TextAlign.center,
                    style: text.bodySmall,
                  ),
                )
              else ...[
                const LedgerHeading('Payment order'),
                GlassPanel(
                  radius: 20,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [
                      for (final (index, milestone)
                          in plan.milestones.indexed) ...[
                        _MilestoneTile(
                          milestone: milestone,
                          isFirstFocus: index == 0,
                          focusKey: ValueKey((
                            'focus',
                            _strategy,
                            _extraMonthlySen,
                            milestone.item.id,
                          )),
                          monthFormat: monthFmt,
                        ),
                        if (index < plan.milestones.length - 1) const Divider(),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  CommitmentItem _toCommitmentItem(CommitmentsTableData c) {
    final type = switch (c.type.toLowerCase()) {
      'spaylater' => CommitmentType.spayLater,
      'sloan' => CommitmentType.sLoan,
      'car_loan' => CommitmentType.carLoan,
      'mara' => CommitmentType.pinjamanMara,
      'ptptn' => CommitmentType.ptptn,
      'credit_card' => CommitmentType.creditCard,
      'personal_loan' => CommitmentType.personalLoan,
      _ => CommitmentType.custom,
    };

    final totalTenure = c.totalTenureMonths > 0 ? c.totalTenureMonths : 1;
    final monthsPaid = (totalTenure - c.remainingTenureMonths).clamp(
      0,
      totalTenure,
    );

    return CommitmentItem(
      id: c.id.toString(),
      name: CommitmentLabels.display(c),
      type: type,
      monthlyAmount: Money(c.monthlyPaymentSen),
      totalTenureMonths: totalTenure,
      monthsPaid: monthsPaid,
      totalOriginalAmount: Money(c.totalAmountSen),
      dueDayOfMonth: c.dueDayOfMonth,
      interestRateAnnual: c.interestRateAnnual > 0 ? c.interestRateAnnual : null,
      remainingAmountSen: c.remainingAmountSen,
    );
  }
}

class _DebtFreeRow extends StatelessWidget {
  const _DebtFreeRow({
    required this.months,
    this.beginMonths,
    required this.detail,
  });

  final int months;
  final int? beginMonths;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final description = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Debt-free in', style: text.titleMedium),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(detail, style: text.bodySmall),
        ],
      ],
    );
    final amount = AnimatedCountText(
      value: months.toDouble(),
      begin: beginMonths?.toDouble(),
      builder: (v) {
        final rounded = v.round();
        return '$rounded ${rounded == 1 ? 'month' : 'months'}';
      },
      style: AppTypography.moneyAmount(fontSize: 15, color: colors.primary),
      textAlign: TextAlign.end,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <
              MediaQuery.textScalerOf(context).scale(230)) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [description, const SizedBox(height: 4), amount],
            );
          }
          return Row(
            children: [
              Expanded(child: description),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * .52,
                ),
                child: amount,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MilestoneTile extends StatelessWidget {
  const _MilestoneTile({
    required this.milestone,
    required this.isFirstFocus,
    required this.focusKey,
    required this.monthFormat,
  });

  final DebtPayoffMilestone milestone;
  final bool isFirstFocus;
  final Key focusKey;
  final DateFormat monthFormat;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final item = milestone.item;
    final hasBoost = milestone.firstMonthPayment.sen > item.monthlyAmount.sen;
    final paymentDetail =
        hasBoost
            ? 'Mo 1: ${milestone.firstMonthPayment.formatted} · min ${item.monthlyAmount.formatted}/mo'
            : '${item.monthlyAmount.formatted}/mo';

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final balanceWidget = Text(
              item.remainingBalance.formatted,
              style: AppTypography.moneyAmount(
                fontSize: 15,
                color: isFirstFocus ? colors.primary : colors.textPrimary,
              ),
              textAlign: TextAlign.end,
            );
            final titleWidget = Text(
              '${milestone.order}. ${item.name}',
              style: text.titleMedium?.copyWith(
                color: isFirstFocus ? colors.primary : colors.textPrimary,
              ),
            );
            if (constraints.maxWidth <
                MediaQuery.textScalerOf(context).scale(220)) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleWidget,
                  const SizedBox(height: 2),
                  balanceWidget,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: titleWidget),
                const SizedBox(width: 8),
                balanceWidget,
              ],
            );
          },
        ),
        const SizedBox(height: 4),
        Text(
          '${item.type.displayName} · $paymentDetail',
          style: text.bodySmall,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (isFirstFocus)
              _PayoffPill(
                label: 'Focus first · ${milestone.priorityReason}',
                color: colors.primary,
              )
            else
              _PayoffPill(
                label: milestone.priorityReason,
                color: colors.textSecondary,
                filled: false,
              ),
            _PayoffPill(
              label:
                  'Clears Mo ${milestone.payoffMonth} (${monthFormat.format(milestone.payoffDate)})',
              color: colors.accent,
            ),
            if (milestone.monthsSaved > 0)
              _PayoffPill(
                label: '${milestone.monthsSaved} mo faster',
                color: colors.success,
              ),
          ],
        ),
      ],
    );

    if (!isFirstFocus) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: content,
      );
    }

    final baseFillAlpha = colors.isDark ? 0.10 : 0.06;
    final baseBorderAlpha = colors.isDark ? 0.30 : 0.24;

    if (reduceMotion) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: baseFillAlpha),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: colors.primary.withValues(alpha: baseBorderAlpha),
          ),
        ),
        child: content,
      );
    }

    return TweenAnimationBuilder<double>(
      key: focusKey,
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
      child: content,
      builder: (context, t, child) {
        // Gentle one-shot entrance + soft highlight pulse that settles cleanly.
        final pulse = (1.0 - t);
        final fillAlpha = (baseFillAlpha + 0.10 * pulse).clamp(0.0, 1.0);
        final borderAlpha = (baseBorderAlpha + 0.24 * pulse).clamp(0.0, 1.0);
        return Transform.scale(
          scale: 0.985 + 0.015 * t,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: fillAlpha),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colors.primary.withValues(alpha: borderAlpha),
              ),
            ),
            child: child,
          ),
        );
      },
    );
  }
}

class _PayoffPill extends StatelessWidget {
  const _PayoffPill({
    required this.label,
    required this.color,
    this.filled = true,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color:
            filled
                ? color.withValues(alpha: colors.isDark ? 0.16 : 0.10)
                : colors.glassFill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: filled ? color.withValues(alpha: 0.30) : colors.glassBorder,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
