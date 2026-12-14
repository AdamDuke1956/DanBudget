import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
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
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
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
    final items = widget.commitments.map(_toCommitmentItem).toList();
    final plan =
        _useSnowball
            ? DebtPlanner.calculateSnowball(items)
            : DebtPlanner.calculateAvalanche(items);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LedgerHeading(
              'Payoff plan',
              action: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            LedgerFilters(
              options: const {true: 'Snowball', false: 'Avalanche'},
              selected: _useSnowball,
              onChanged: (value) => setState(() => _useSnowball = value),
            ),
            const SizedBox(height: 12),
            Text(
              _useSnowball
                  ? 'Pay smaller balances first.'
                  : 'Prioritize higher interest rates and fees.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            LedgerRow('Outstanding', plan.totalRemainingDebt.formatted),
            const Divider(),
            LedgerRow(
              'Estimated payoff',
              '${plan.estimatedMonthsToDebtFree} months',
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              const Text('No active commitments')
            else
              const LedgerHeading('Payment order'),
            for (final (index, item) in plan.orderedCommitments.indexed) ...[
              LedgerRow(
                '${index + 1}. ${item.name}',
                item.remainingBalance.formatted,
                color: index == 0 ? AppColors.of(context).primary : null,
                detail:
                    '${item.type.displayName} · ${item.monthlyAmount.formatted}/mo · ${item.remainingMonths} months left',
              ),
              const Divider(),
            ],
          ],
        ),
      ),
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
      name: c.title,
      type: type,
      monthlyAmount: Money(c.monthlyPaymentSen),
      totalTenureMonths: c.totalTenureMonths,
      monthsPaid: c.totalTenureMonths - c.remainingTenureMonths,
      totalOriginalAmount: Money(c.totalAmountSen),
      dueDayOfMonth: c.dueDayOfMonth,
    );
  }
}
