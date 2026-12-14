import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/ledger.dart';
import '../../core/widgets/surface_card.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/money.dart';
import '../../data/local/app_database.dart';
import '../../data/providers/dashboard_provider.dart';
import '../../data/providers/database_providers.dart';
import 'widgets/add_commitment_sheet.dart';
import 'widgets/add_spaylater_sheet.dart';
import 'widgets/affordability_simulator_sheet.dart';
import 'widgets/debt_payoff_sheet.dart';

class CommitmentsScreen extends ConsumerStatefulWidget {
  const CommitmentsScreen({super.key});

  @override
  ConsumerState<CommitmentsScreen> createState() => _CommitmentsScreenState();
}

class _CommitmentsScreenState extends ConsumerState<CommitmentsScreen> {
  String _filterTab = 'all'; // 'all', 'spaylater', 'loans'
  bool _isCompactView = false;

  final _busy = <int>{};

  Future<void> _showAddChoice() async {
    final spay = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder:
          (context) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LedgerHeading('Add commitment'),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.shopping_bag_outlined),
                    title: const Text('SPayLater purchase'),
                    subtitle: const Text(
                      'Shopee billing cycle and instalments',
                    ),
                    onTap: () => Navigator.pop(context, true),
                  ),
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.account_balance_outlined),
                    title: const Text('Loan or recurring payment'),
                    subtitle: const Text(
                      'Car loan, PTPTN, credit card or other payment',
                    ),
                    onTap: () => Navigator.pop(context, false),
                  ),
                ],
              ),
            ),
          ),
    );
    if (!mounted || spay == null) return;
    if (spay) {
      await AddSpayLaterSheet.show(context);
    } else {
      await AddCommitmentSheet.show(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final gutter = pageGutter(context);
    return Scaffold(
      bottomNavigationBar: LedgerAction(
        'Add commitment',
        onPressed: _showAddChoice,
      ),
      body: SafeArea(
        bottom: false,
        child: ref
            .watch(dashboardStateProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error:
                  (_, __) => LoadFailure(
                    'Couldn’t load commitments.',
                    retry: () => ref.invalidate(dashboardStateProvider),
                  ),
              data: (state) {
                final commitments = state.activeCommitments;
                final spay =
                    commitments
                        .where((c) => c.type.toLowerCase() == 'spaylater')
                        .toList();
                final loans =
                    commitments
                        .where((c) => c.type.toLowerCase() != 'spaylater')
                        .toList();
                final outstanding = Money(
                  commitments.fold<int>(
                    0,
                    (sum, c) => sum + c.remainingAmountSen,
                  ),
                );
                final ratio = state.allocation.dsrRatio;
                final (status, color) =
                    ratio <= .35
                        ? ('Healthy', colors.success)
                        : ratio <= .50
                        ? ('Moderate', colors.warning)
                        : ('Critical', colors.danger);
                return ListView(
                  padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 16),
                  children: [
                    const LedgerHeading('Commitments', page: true),
                    const SizedBox(height: 8),
                    Text('Monthly payments', style: text.bodySmall),
                    LedgerAmount(
                      state.allocation.totalCommitments.sen,
                      primary: true,
                    ),
                    Text(
                      '${outstanding.formatted} outstanding',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 18),
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 8,
                            children: [
                              Text(
                                'Debt service ratio',
                                style: text.titleMedium,
                              ),
                              Text(
                                '${(ratio * 100).toStringAsFixed(1)}% · $status',
                                style: text.titleMedium?.copyWith(color: color),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: ratio.clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: colors.outline,
                            color: color,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Share of ${state.netSalary.netSalary.formatted} monthly take-home pay',
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed:
                              () => AffordabilitySimulatorSheet.show(context),
                          icon: const Icon(Icons.calculate_outlined, size: 18),
                          label: const Text('Simulator'),
                        ),
                        TextButton.icon(
                          onPressed:
                              () => DebtPayoffSheet.show(context, commitments),
                          icon: const Icon(Icons.timeline_outlined, size: 18),
                          label: const Text('Payoff plan'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LedgerHeading(
                      'Payments',
                      action: TextButton.icon(
                        onPressed:
                            () => setState(
                              () => _isCompactView = !_isCompactView,
                            ),
                        icon: Icon(
                          _isCompactView
                              ? Icons.view_agenda_outlined
                              : Icons.view_list_outlined,
                          size: 18,
                        ),
                        label: Text(
                          _isCompactView ? 'Show details' : 'Compact view',
                        ),
                      ),
                    ),
                    LedgerFilters(
                      options: {
                        'all': 'All',
                        'spaylater': 'SPayLater (${spay.length})',
                        'loans': 'Loans (${loans.length})',
                      },
                      selected: _filterTab,
                      onChanged: (value) => setState(() => _filterTab = value),
                    ),
                    if (commitments.isEmpty ||
                        (_filterTab == 'loans' && loans.isEmpty) ||
                        (_filterTab == 'spaylater' && spay.isEmpty))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          commitments.isEmpty
                              ? 'No active commitments'
                              : 'No payments in this group',
                          style: text.bodySmall,
                        ),
                      ),
                    if (_filterTab != 'loans' && spay.isNotEmpty) ...[
                      _spaySummary(
                        spay,
                        state.netSalary.netSalary,
                        state.employmentType.isIntern,
                      ),
                      for (final item in spay) _payment(item, true),
                    ],
                    if (_filterTab != 'spaylater' && loans.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('Loans and other payments', style: text.bodySmall),
                      for (final item in loans) _payment(item, false),
                    ],
                  ],
                );
              },
            ),
      ),
    );
  }

  Widget _spaySummary(
    List<CommitmentsTableData> items,
    Money salary,
    bool intern,
  ) {
    final monthly = Money(
      items.fold<int>(0, (sum, c) => sum + c.monthlyPaymentSen),
    );
    final balance = Money(
      items.fold<int>(0, (sum, c) => sum + c.remainingAmountSen),
    );
    final ratio = salary.sen > 0 ? monthly.sen * 100 / salary.sen : 0.0;
    final status =
        ratio <= 10
            ? 'Manageable'
            : ratio <= 20
            ? 'Moderate'
            : 'High burden';
    return LedgerRow(
      'SPayLater · $status',
      '${monthly.formatted}/mo',
      detail:
          '${ratio.toStringAsFixed(1)}% of ${intern ? "allowance" : "salary"} · ${balance.formatted} outstanding',
    );
  }

  Widget _payment(CommitmentsTableData item, bool spay) {
    final colors = AppColors.of(context);
    final busy = _busy.contains(item.id);
    final paid = (item.totalTenureMonths - item.remainingTenureMonths).clamp(
      0,
      999,
    );
    return Dismissible(
      key: ValueKey(item.id),
      direction: busy ? DismissDirection.none : DismissDirection.endToStart,
      background: Align(
        alignment: Alignment.centerRight,
        child: Icon(Icons.delete_outline, color: colors.danger),
      ),
      confirmDismiss: (_) async {
        await _confirm(item, 'Delete');
        return false;
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: LedgerRow(
                  item.title,
                  '${Money(item.monthlyPaymentSen).formatted}/mo',
                  icon: Icon(
                    AppIcons.getCommitmentIcon(item.type),
                    color: colors.textSecondary,
                    size: 20,
                  ),
                  detail:
                      'Due day ${item.dueDayOfMonth} · ${item.remainingTenureMonths} months left',
                ),
              ),
              PopupMenuButton<String>(
                enabled: !busy,
                tooltip: 'Payment actions',
                onSelected: (action) {
                  if (action == 'Edit') {
                    spay
                        ? AddSpayLaterSheet.edit(context, item)
                        : AddCommitmentSheet.edit(context, item);
                  } else {
                    _confirm(item, action);
                  }
                },
                itemBuilder:
                    (_) => [
                      for (final label in [
                        'Edit',
                        if (_isCompactView) ...[
                          'Record payment',
                          'Settle early',
                        ],
                        'Delete',
                      ])
                        PopupMenuItem(value: label, child: Text(label)),
                    ],
              ),
            ],
          ),
          Text(
            '${Money(item.remainingAmountSen).formatted} remaining${_isCompactView ? "" : " of ${Money(item.totalAmountSen).formatted}"}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (!_isCompactView) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value:
                  item.totalTenureMonths == 0
                      ? 0
                      : (paid / item.totalTenureMonths).clamp(0.0, 1.0),
              semanticsLabel: '$paid of ${item.totalTenureMonths} months paid',
            ),
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                for (final label in ['Settle early', 'Record payment'])
                  TextButton(
                    onPressed: busy ? null : () => _confirm(item, label),
                    child: Text(label),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          const Divider(),
        ],
      ),
    );
  }

  Future<void> _confirm(CommitmentsTableData item, String action) async {
    if (_busy.contains(item.id)) return;
    final message = switch (action) {
      'Delete' => 'Remove this commitment from your plan?',
      'Settle early' =>
        'Record the full remaining ${Money(item.remainingAmountSen).formatted} and complete this commitment?',
      _ =>
        'Record one instalment of ${Money(item.monthlyPaymentSen).formatted} and log it as an expense?',
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            scrollable: true,
            title: Text(item.title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(action),
              ),
            ],
          ),
    );
    if (!mounted || confirmed != true || _busy.contains(item.id)) return;
    setState(() => _busy.add(item.id));
    final repo = ref.read(commitmentRepositoryProvider);
    try {
      switch (action) {
        case 'Delete':
          await repo.deleteCommitment(item.id);
        case 'Settle early':
          await repo.settleCommitment(
            commitmentId: item.id,
            date: DateTime.now(),
          );
        case 'Record payment':
          await repo.recordPayment(
            commitmentId: item.id,
            paymentAmountSen: item.monthlyPaymentSen,
            date: DateTime.now(),
          );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(switch (action) {
              'Delete' => 'Commitment deleted',
              'Settle early' => 'Commitment settled',
              _ => 'Payment recorded',
            }),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t update the commitment. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
    }
  }
}
