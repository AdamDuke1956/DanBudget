import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/commitment_labels.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../data/local/app_database.dart';
import '../../../domain/engine/debt_planner.dart';

class DebtPayoffSheet extends StatefulWidget {
  const DebtPayoffSheet({super.key, required this.commitments});

  final List<CommitmentsTableData> commitments;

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
  bool _useSnowball = true;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final items = widget.commitments.map(_toCommitmentItem).toList();
    final plan =
        _useSnowball
            ? DebtPlanner.calculateSnowball(items)
            : DebtPlanner.calculateAvalanche(items);

    return GlassSheetScaffold(
      title: 'Payoff plan',
      subtitle:
          _useSnowball
              ? 'Pay smaller balances first for quick wins'
              : 'Prioritize higher interest rates and fees',
      leadingIcon: Icons.timeline_rounded,
      children: [
        LedgerFilters(
          options: const {true: 'Snowball', false: 'Avalanche'},
          selected: _useSnowball,
          onChanged: (value) => setState(() => _useSnowball = value),
        ),
        const SizedBox(height: 14),
        GlassPanel(
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              LedgerRow('Outstanding', plan.totalRemainingDebt.formatted),
              const Divider(),
              LedgerRow(
                'Estimated payoff',
                '${plan.estimatedMonthsToDebtFree} months',
                color: colors.primary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (plan.orderedCommitments.isEmpty)
          GlassPanel(
            radius: 18,
            padding: const EdgeInsets.all(20),
            child: Text(
              'No active commitments',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        else ...[
          const LedgerHeading('Payment order'),
          GlassPanel(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                for (final (index, item) in plan.orderedCommitments.indexed) ...[
                  LedgerRow(
                    '${index + 1}. ${item.name}',
                    item.remainingBalance.formatted,
                    color: index == 0 ? colors.primary : null,
                    detail:
                        '${item.type.displayName} · ${item.monthlyAmount.formatted}/mo · ${item.remainingMonths} months left',
                  ),
                  if (index < plan.orderedCommitments.length - 1)
                    const Divider(),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  CommitmentItem _toCommitmentItem(CommitmentsTableData c) {
    CommitmentType type;
    switch (c.type.toLowerCase()) {
      case 'spaylater':
        type = CommitmentType.spayLater;
        break;
      case 'sloan':
        type = CommitmentType.sLoan;
        break;
      case 'car_loan':
        type = CommitmentType.carLoan;
        break;
      case 'mara':
        type = CommitmentType.pinjamanMara;
        break;
      case 'ptptn':
        type = CommitmentType.ptptn;
        break;
      case 'credit_card':
        type = CommitmentType.creditCard;
        break;
      case 'personal_loan':
        type = CommitmentType.personalLoan;
        break;
      default:
        type = CommitmentType.custom;
        break;
    }

    return CommitmentItem(
      id: c.id.toString(),
      name: CommitmentLabels.display(c),
      type: type,
      monthlyAmount: Money(c.monthlyPaymentSen),
      totalTenureMonths: c.totalTenureMonths,
      monthsPaid: c.totalTenureMonths - c.remainingTenureMonths,
      totalOriginalAmount: Money(c.totalAmountSen),
      dueDayOfMonth: c.dueDayOfMonth,
      interestRateAnnual: c.interestRateAnnual > 0 ? c.interestRateAnnual : null,
      remainingAmountSen: c.remainingAmountSen,
    );
  }
}
