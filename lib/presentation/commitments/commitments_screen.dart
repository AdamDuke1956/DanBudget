import '../../data/models/cycle_budget.dart';
import 'package:intl/intl.dart';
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
    final paused = (ref.watch(commitmentsProvider).value ?? []).where(
      (c) => c.type == 'bill' && !c.isActive,
    );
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
                final commitments =
                    state.activeCommitments
                        .where((c) => c.type != 'bill')
                        .toList();
                final bills = state.activeCommitments.where(
                  (c) => c.type == 'bill',
                );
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
                    Text('Planned this cycle', style: text.bodySmall),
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
                    if (_filterTab == 'all' &&
                        (bills.isNotEmpty || paused.isNotEmpty)) ...[
                      const LedgerHeading('Recurring bills'),
                      for (final c in bills) _payment(c, false, state.budget),
                      for (final c in paused)
                        ListTile(
                          title: Text(c.title),
                          subtitle: const Text('Paused'),
                          trailing: TextButton(
                            onPressed:
                                () => ref
                                    .read(commitmentRepositoryProvider)
                                    .setBillActive(c.id, true),
                            child: const Text('Resume'),
                          ),
                        ),
                    ],
                    if ((commitments.isEmpty &&
                            bills.isEmpty &&
                            paused.isEmpty) ||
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
                      for (final item in spay)
                        _payment(item, true, state.budget),
                    ],
                    if (_filterTab != 'spaylater' && loans.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('Loans & instalments', style: text.bodySmall),
                      for (final item in loans)
                        _payment(item, false, state.budget),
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

  Widget _payment(CommitmentsTableData item, bool spay, CycleBudget budget) {
    final bill = item.type == 'bill';
    final dues = budget.due.where((d) => d.item.id == item.id);
    final first = item.firstDue;
    final upcoming = first != null && !first.isBefore(budget.cycle.end);
    final detail =
        upcoming
            ? 'Next due · ${DateFormat('d MMM yyyy').format(first)}'
            : dues.isEmpty
            ? 'No payment due this cycle'
            : dues
                .map((d) {
                  final date =
                      d.date.isBefore(budget.cycle.start)
                          ? 'Carried forward'
                          : DateFormat('d MMM').format(d.date);
                  return '${d.status} · $date · ${Money(d.left).formatted} left';
                })
                .join('\n');
    final actions = [
      if (!bill) 'Settle early',
      if (dues.any((d) => d.left > 0)) 'Record payment',
      if (bill) 'Pause',
    ];
    final busy = _busy.contains(item.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: LedgerRow(
                item.title,
                '${Money(item.monthlyPaymentSen).formatted}/mo',
                icon: Icon(AppIcons.getCommitmentIcon(item.type)),
                detail: detail,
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
                    for (final action in [
                      'Edit',
                      if (_isCompactView) ...actions,
                      if (!bill) 'Delete',
                    ])
                      PopupMenuItem(value: action, child: Text(action)),
                  ],
            ),
          ],
        ),
        if (!bill) ...[
          Text(
            '${Money(item.remainingAmountSen).formatted} remaining · ${item.remainingTenureMonths} ${item.remainingTenureMonths == 1 ? "month" : "months"} left',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (!_isCompactView && item.totalAmountSen > 0)
            LinearProgressIndicator(
              value: (1 - item.remainingAmountSen / item.totalAmountSen).clamp(
                0.0,
                1.0,
              ),
            ),
        ],
        if (!_isCompactView)
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              for (final a in actions)
                TextButton(
                  onPressed: busy ? null : () => _confirm(item, a),
                  child: Text(a),
                ),
            ],
          ),
        const Divider(),
      ],
    );
  }

  Future<void> _confirm(CommitmentsTableData item, String action) async {
    if (_busy.contains(item.id)) return;
    final state = ref.read(dashboardStateProvider).requireValue;
    final accounts = state.accounts.where((a) => a.isLiquidOnHand).toList();
    int? accountId =
        accounts.where((a) => a.isDefault).firstOrNull?.id ??
        accounts.firstOrNull?.id;
    final settling = action == 'Settle early';
    final paying = settling || action == 'Record payment';
    final due =
        state.budget.due
            .where((d) => d.item.id == item.id && d.left > 0)
            .firstOrNull;
    final limit = settling ? item.remainingAmountSen : due?.left ?? 0;
    var amount = limit;
    final extra = limit - state.budget.outstanding(item.id);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, refresh) => AlertDialog(
                  scrollable: true,
                  title: Text(item.title),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!paying)
                        Text(
                          action == 'Pause'
                              ? 'Pause this bill until you resume it?'
                              : 'Remove from your plan? Past payments will be kept.',
                        ),
                      if (paying && accounts.isEmpty)
                        const Text(
                          'Add an available cash account on Home first.',
                        ),
                      if (paying && accounts.isNotEmpty) ...[
                        if (settling)
                          Text(
                            'Pay ${Money(limit).formatted} in full. ${Money(extra).formatted} comes from flexible spending.',
                          ),
                        if (!settling && due != null)
                          Text(
                            '${due.date.isBefore(state.cycle.start) ? 'Carried forward' : 'Due ${DateFormat('d MMM').format(due.date)}'} · ${Money(limit).formatted} remaining',
                          ),
                        DropdownButtonFormField<int>(
                          isExpanded: true,
                          value: accountId,
                          decoration: const InputDecoration(
                            labelText: 'Paid from',
                          ),
                          items: [
                            for (final a in accounts)
                              DropdownMenuItem(
                                value: a.id,
                                child: Text(
                                  a.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => refresh(() => accountId = v),
                        ),
                        if (!settling)
                          TextFormField(
                            initialValue: (amount / 100).toStringAsFixed(2),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Amount (RM)',
                              errorText:
                                  amount <= 0 || amount > limit
                                      ? 'Enter up to ${Money(limit).formatted}'
                                      : null,
                            ),
                            onChanged:
                                (v) => refresh(
                                  () => amount = Money.tryParse(v)?.sen ?? 0,
                                ),
                          ),
                        if (accountId != null)
                          Text(
                            'Balance after payment · ${Money(accounts.firstWhere((a) => a.id == accountId).balanceSen - amount).formatted}',
                          ),
                      ],
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed:
                          paying &&
                                  (amount <= 0 ||
                                      amount > limit ||
                                      accountId == null)
                              ? null
                              : () => Navigator.pop(context, true),
                      child: Text(action),
                    ),
                  ],
                ),
          ),
    );
    if (!mounted || confirmed != true || _busy.contains(item.id)) return;
    setState(() => _busy.add(item.id));
    final repo = ref.read(commitmentRepositoryProvider);
    try {
      if (paying) {
        await repo.recordPayment(
          commitmentId: item.id,
          accountId: accountId!,
          paymentAmountSen: amount,
          date: DateTime.now(),
          settle: settling,
        );
      } else if (action == 'Pause') {
        await repo.setBillActive(item.id, false);
      } else {
        await repo.deleteCommitment(item.id);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              paying
                  ? 'Payment recorded'
                  : action == 'Pause'
                  ? 'Bill paused'
                  : 'Commitment removed',
            ),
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
