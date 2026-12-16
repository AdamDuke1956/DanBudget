import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/ledger.dart';
import '../../core/widgets/surface_card.dart';
import '../../data/providers/automation_providers.dart';
import '../../data/providers/dashboard_provider.dart';
import '../../data/repositories/pending_transaction_repository.dart';
import '../expenses/widgets/add_expense_sheet.dart';
import 'widgets/daily_spending_calendar_sheet.dart';
import 'widgets/money_on_hand_hero.dart';
import 'widgets/quick_adjust_balance_sheet.dart';
import 'widgets/pending_transactions_banner.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.onNavigateToTab});
  final ValueChanged<int>? onNavigateToTab;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

enum _Activity { all, expenses, transfers }

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _balancesHidden = false;
  _Activity _filter = _Activity.all;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final gutter = pageGutter(context);
    final pending = ref.watch(pendingTransactionsStreamProvider).value ?? [];
    final inflows = ref.watch(recentInflowsStreamProvider).value ?? [];
    return Scaffold(
      bottomNavigationBar: LedgerAction(
        'Log expense',
        onPressed: () => AddExpenseSheet.show(context),
      ),
      body: SafeArea(
        bottom: false,
        child: ref
            .watch(dashboardStateProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error:
                  (_, __) => LoadFailure(
                    'Couldn’t load your budget.',
                    retry: () => ref.invalidate(dashboardStateProvider),
                  ),
              data: (state) {
                final snapshot = ref.watch(
                  cyclePlansProvider(state.cycle.start.millisecondsSinceEpoch),
                );
                final name = state.profile.name.trim();
                final items = _activity(state, inflows);
                return ListView(
                  padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 16),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                MediaQuery.sizeOf(context).width >= 840
                                    ? 'Home'
                                    : 'DanBudget',
                                style: text.headlineSmall,
                              ),
                              Text(
                                DateFormat(
                                  'EEEE, d MMMM',
                                ).format(DateTime.now()),
                                style: text.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Profile and settings',
                          onPressed: () => widget.onNavigateToTab?.call(4),
                          icon: CircleAvatar(
                            radius: 20,
                            backgroundColor: colors.surfaceHigh,
                            child: Text(
                              name.isEmpty
                                  ? 'D'
                                  : name.characters.first.toUpperCase(),
                              style: text.titleMedium,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (snapshot.hasError)
                      TextButton(
                        onPressed:
                            () => ref.invalidate(
                              cyclePlansProvider(
                                state.cycle.start.millisecondsSinceEpoch,
                              ),
                            ),
                        child: const Text('Retry saving cycle summary'),
                      ),
                    if (state.planning.needsBalance)
                      ListTile(
                        title: const Text('Set my balance'),
                        subtitle: const Text(
                          'Your pace is an estimate until you enter available cash.',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => QuickAdjustBalanceSheet.show(context),
                      ),
                    if (pending.isNotEmpty) ...[
                      PendingTransactionsBanner(items: pending),
                      const SizedBox(height: 16),
                    ],
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final paired =
                            width >=
                            MediaQuery.textScalerOf(context).scale(790);
                        return Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: [
                            SizedBox(
                              width: paired ? (width - 16) * .56 : width,
                              child: _SpendingSummary(
                                state,
                                hidden: _balancesHidden,
                              ),
                            ),
                            SizedBox(
                              width: paired ? (width - 16) * .44 : width,
                              child: MoneyOnHandHero(
                                totalLiquidOnHand: state.totalLiquidOnHand,
                                accounts: state.accounts,
                                hidden: _balancesHidden,
                                onToggle:
                                    () => setState(
                                      () => _balancesHidden = !_balancesHidden,
                                    ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    LedgerHeading(
                      'Monthly budget',
                      action: TextButton(
                        onPressed: () => widget.onNavigateToTab?.call(2),
                        child: const Text('View plan'),
                      ),
                    ),
                    AllocationBreakdown(state.allocation),
                    if (state.activeCommitments.isNotEmpty) ...[
                      const Divider(),
                      LedgerRow(
                        'Commitments',
                        '${state.allocation.totalCommitments.formatted}/mo',
                        detail:
                            'DSR ${(state.allocation.dsrRatio * 100).toStringAsFixed(1)}% · Manage',
                        onTap: () => widget.onNavigateToTab?.call(3),
                      ),
                    ],
                    const SizedBox(height: 20),
                    const LedgerHeading('Recent activity'),
                    LedgerFilters(
                      options: const {
                        _Activity.all: 'All',
                        _Activity.expenses: 'Expenses',
                        _Activity.transfers: 'Transfers',
                      },
                      selected: _filter,
                      onChanged: (value) => setState(() => _filter = value),
                    ),
                    const SizedBox(height: 4),
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(switch (_filter) {
                          _Activity.all => 'No activity yet',
                          _Activity.expenses => 'No expenses yet',
                          _Activity.transfers => 'No transfers yet',
                        }, style: text.bodySmall),
                      ),
                    for (final item in items) ...[item.row, const Divider()],
                  ],
                );
              },
            ),
      ),
    );
  }

  List<({DateTime date, Widget row})> _activity(
    DashboardState state,
    List<AccountInflowData> inflows,
  ) {
    final date = DateFormat('d MMM');
    final accountNames = {for (final a in state.accounts) a.id: a.name};
    final entries = [
      if (_filter == _Activity.all)
        for (final item in inflows)
          (
            date: item.date,
            row: LedgerRow(
              (item.note?.isNotEmpty ?? false) ? item.note! : 'Money received',
              '+${Money(item.amountSen).formatted}',
              color: AppColors.of(context).success,
              detail: [
                item.sourceType == 'refund' ? 'Refund' : 'Money in',
                accountNames[item.accountId] ?? 'Account',
                date.format(item.date),
              ].join(' · '),
              icon: const Icon(Icons.south_west, size: 20),
            ),
          ),
      if (_filter != _Activity.transfers)
        for (final item in state.recentExpenses)
          (
            date: item.expense.date,
            row: LedgerRow(
              item.expense.note ?? item.category.name,
              '−${Money(item.expense.amountSen).formatted}',
              detail: [
                item.category.name,
                if (item.account != null) item.account!.name,
                date.format(item.expense.date),
              ].join(' · '),
              icon: Icon(AppIcons.getCategoryIcon(item.category.id), size: 20),
              onTap: () => AddExpenseSheet.edit(context, item),
            ),
          ),
      if (_filter != _Activity.expenses)
        for (final item in state.recentTransfers)
          (
            date: item.transfer.date,
            row: LedgerRow(
              "${item.fromAccount?.name ?? 'Account'} → ${item.toAccount?.name ?? 'Account'}",
              Money(item.transfer.amountSen).formatted,
              detail: [
                'Transfer',
                if (item.transfer.note != null) item.transfer.note!,
                date.format(item.transfer.date),
              ].join(' · '),
              icon: const Icon(Icons.swap_horiz, size: 20),
            ),
          ),
    ];
    return entries..sort((a, b) => b.date.compareTo(a.date));
  }
}

class _SpendingSummary extends StatelessWidget {
  const _SpendingSummary(this.state, {required this.hidden});
  final bool hidden;
  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final safe = state.safeToSpend;
    final spent = state.totalSpentThisCycle;
    final left = state.remainingFlexibleBudget;
    final cap = spent.sen + left.sen;
    final progress = cap > 0 ? spent.sen / cap : 0.0;
    return SurfaceCard(
      color: Color.alphaBlend(
        colors.primary.withValues(alpha: colors.isDark ? .055 : .028),
        colors.surface,
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                safe.todayCustomTarget == null
                    ? state.planning.needsBalance
                        ? 'Estimated daily pace'
                        : 'Safe to spend today'
                    : 'Today’s target',
                style: text.titleMedium,
              ),
              TextButton.icon(
                onPressed: () => DailySpendingCalendarSheet.show(context),
                icon: const Icon(Icons.calendar_today_outlined, size: 16),
                label: const Text('Calendar'),
              ),
            ],
          ),
          LedgerAmount(
            (safe.todayCustomTarget ?? safe.safeDailyAmount).sen,
            primary: true,
          ),
          const SizedBox(height: 6),
          Text(
            'Payday in ${safe.daysUntilPayday} ${safe.daysUntilPayday == 1 ? "day" : "days"}',
            style: text.bodySmall,
          ),
          if (safe.todayCustomTarget != null)
            Text(
              'Calculated pace · ${safe.safeDailyAmount.formatted}/day',
              style: text.bodySmall,
            ),
          if (safe.todayCustomTarget != null &&
              safe.todayCustomTarget!.sen > safe.safeDailyAmount.sen)
            Text(
              '${Money(safe.todayCustomTarget!.sen - safe.safeDailyAmount.sen).formatted} above calculated pace',
            ),
          if (!hidden &&
              !state.planning.needsBalance &&
              state.budget.reserved > state.totalLiquidOnHand.sen)
            Text(
              'Short by ${Money(state.budget.reserved - state.totalLiquidOnHand.sen).formatted} for bills',
              style: TextStyle(color: colors.danger),
            ),
          if (safe.isLiquidityConstrained)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Daily pace limited by cash on hand',
                style: text.bodySmall?.copyWith(color: colors.warning),
              ),
            ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            title: Text('Why this amount?', style: text.bodyMedium),
            children: [
              LedgerRow('Flexible plan left', left.formatted),
              if (!state.planning.needsBalance) ...[
                LedgerRow(
                  'Available cash',
                  hidden ? 'Hidden' : state.totalLiquidOnHand.formatted,
                ),
                LedgerRow(
                  'Still due before payday',
                  Money(state.budget.reserved).formatted,
                ),
              ],
              LedgerRow(
                'Available for spending',
                hidden && safe.isLiquidityConstrained
                    ? 'Hidden'
                    : safe.effectiveDisposable.formatted,
              ),
              Text(
                state.planning.needsBalance
                    ? 'This estimate uses the flexible plan only. Set your balance to include cash and bills.'
                    : 'The lower of flexible money and cash after bills is divided by ${safe.workdaysOnly && safe.workdaysUntilPayday > 0 ? safe.workdaysUntilPayday : safe.daysUntilPayday} days.',
              ),
              if (state.budget.due.isNotEmpty)
                const LedgerHeading('Due before payday'),
              for (final d in state.budget.due)
                LedgerRow(
                  d.item.title,
                  Money(d.left).formatted,
                  detail:
                      '${d.date.isBefore(state.cycle.start) ? "Carried forward" : DateFormat('d MMM').format(d.date)} · ${d.status}',
                ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label:
                'This cycle, ${spent.formatted} spent, ${left.formatted} left',
            child: LayoutBuilder(
              builder: (_, box) {
                final count = (box.maxWidth / 7).floor().clamp(1, 70);
                return Row(
                  children: [
                    for (var i = 0; i < count; i++)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1.2),
                          height: 16,
                          decoration: BoxDecoration(
                            color:
                                i < (progress * count).round()
                                    ? colors.primary
                                    : colors.controlOutline.withValues(
                                      alpha: .42,
                                    ),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 8,
            spacing: 8,
            children: [
              for (final (label, amount) in [
                ('Flexible spending', spent),
                ('Left to spend', left),
              ])
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: text.bodySmall),
                    Text(amount.formatted, style: text.titleMedium),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
