import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/feedback/sound_fx.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/money.dart';
import '../../core/utils/text_clean.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/ledger.dart';
import '../../core/widgets/surface_card.dart';
import '../../data/providers/automation_providers.dart';
import '../../data/providers/dashboard_provider.dart';
import '../../data/repositories/pending_transaction_repository.dart';
import '../expenses/widgets/add_expense_sheet.dart';
import 'widgets/daily_spending_calendar_sheet.dart';
import 'widgets/money_on_hand_hero.dart';
import 'widgets/pending_transactions_banner.dart';
import 'widgets/quick_adjust_balance_sheet.dart';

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
      backgroundColor: Colors.transparent,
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
                final name = cleanLabel(state.profile.name);
                final items = _activity(state, inflows);
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    12,
                    gutter,
                    16 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    FadeSlideIn(
                      index: 0,
                      child: Row(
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
                                const SizedBox(height: 2),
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
                            onPressed: () {
                              SoundFx.play(Sfx.select);
                              widget.onNavigateToTab?.call(4);
                            },
                            icon: Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    colors.primary.withValues(
                                      alpha: colors.isDark ? 0.24 : 0.16,
                                    ),
                                    colors.accent.withValues(
                                      alpha: colors.isDark ? 0.18 : 0.12,
                                    ),
                                  ],
                                ),
                                border: Border.all(
                                  color: colors.primary.withValues(alpha: 0.32),
                                ),
                              ),
                              child: Text(
                                name.isEmpty
                                    ? 'D'
                                    : name.characters.first.toUpperCase(),
                                style: text.titleMedium?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (snapshot.hasError)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GlassPanel(
                          radius: 16,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          borderColor: colors.danger.withValues(alpha: 0.35),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed:
                                  () => ref.invalidate(
                                    cyclePlansProvider(
                                      state.cycle.start.millisecondsSinceEpoch,
                                    ),
                                  ),
                              child: const Text('Retry saving cycle summary'),
                            ),
                          ),
                        ),
                      ),
                    if (state.planning.needsBalance) ...[
                      FadeSlideIn(
                        index: 1,
                        child: GlassPanel(
                          radius: 20,
                          padding: const EdgeInsets.all(16),
                          tint: colors.accent.withValues(
                            alpha: colors.isDark ? 0.12 : 0.08,
                          ),
                          borderColor: colors.accent.withValues(alpha: 0.32),
                          onTap: () => QuickAdjustBalanceSheet.show(context),
                          child: Row(
                            children: [
                              AppIcons.badge(
                                icon: Icons.account_balance_wallet_rounded,
                                color: colors.accent,
                                size: 20,
                                containerSize: 40,
                                borderRadius: 13,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Set my balance',
                                      style: text.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Your pace is an estimate until you enter available cash.',
                                      style: text.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: colors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (pending.isNotEmpty) ...[
                      FadeSlideIn(
                        index: 1,
                        child: PendingTransactionsBanner(items: pending),
                      ),
                      const SizedBox(height: 16),
                    ],
                    FadeSlideIn(
                      index: 2,
                      child: LayoutBuilder(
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
                                        () =>
                                            _balancesHidden = !_balancesHidden,
                                      ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    FadeSlideIn(
                      index: 3,
                      child: SurfaceCard(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            LedgerHeading(
                              'Monthly budget',
                              action: TextButton(
                                onPressed: () {
                                  SoundFx.play(Sfx.select);
                                  widget.onNavigateToTab?.call(2);
                                },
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
                                icon: AppIcons.badge(
                                  icon: Icons.account_balance_rounded,
                                  color: colors.accent,
                                  size: 16,
                                  containerSize: 32,
                                  borderRadius: 10,
                                ),
                                onTap: () {
                                  SoundFx.play(Sfx.select);
                                  widget.onNavigateToTab?.call(3);
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    FadeSlideIn(
                      index: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LedgerHeading(
                            'Recent activity',
                            action: TextButton.icon(
                              onPressed:
                                  () => DailySpendingCalendarSheet.show(
                                    context,
                                  ),
                              icon: const Icon(
                                Icons.calendar_month_rounded,
                                size: 17,
                              ),
                              label: const Text('Calendar'),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          ),
                          LedgerFilters(
                            options: const {
                              _Activity.all: 'All',
                              _Activity.expenses: 'Expenses',
                              _Activity.transfers: 'Transfers',
                            },
                            selected: _filter,
                            onChanged:
                                (value) => setState(() => _filter = value),
                          ),
                          const SizedBox(height: 12),
                          if (items.isEmpty)
                            SurfaceCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 24,
                              ),
                              child: Text(
                                switch (_filter) {
                                  _Activity.all => 'No activity yet',
                                  _Activity.expenses => 'No expenses yet',
                                  _Activity.transfers => 'No transfers yet',
                                },
                                style: text.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            )
                          else
                            SurfaceCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final (i, item) in items.indexed) ...[
                                    item.row,
                                    if (i < items.length - 1) const Divider(),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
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
    final colors = AppColors.of(context);
    final date = DateFormat('d MMM');
    final accountNames = {
      for (final a in state.accounts)
        a.id: cleanLabel(a.name).isNotEmpty ? cleanLabel(a.name) : a.name,
    };
    final entries = [
      if (_filter == _Activity.all)
        for (final item in inflows)
          (
            date: item.date,
            row: LedgerRow(
              () {
                final cleaned = cleanLabel(item.note ?? '');
                return cleaned.isNotEmpty ? cleaned : 'Money received';
              }(),
              '+${Money(item.amountSen).formatted}',
              color: colors.success,
              detail: [
                item.sourceType == 'refund' ? 'Refund' : 'Money in',
                accountNames[item.accountId] ?? 'Account',
                date.format(item.date),
              ].join(' · '),
              icon: AppIcons.badge(
                icon: Icons.south_west_rounded,
                color: colors.success,
                size: 18,
                containerSize: 36,
                borderRadius: 12,
              ),
            ),
          ),
      if (_filter != _Activity.transfers)
        for (final item in state.recentExpenses)
          (
            date: item.expense.date,
            row: LedgerRow(
              () {
                final catName = cleanLabel(item.category.name);
                final note = cleanLabel(item.expense.note ?? '');
                if (note.isNotEmpty) return note;
                return catName.isNotEmpty ? catName : item.category.name;
              }(),
              '−${Money(item.expense.amountSen).formatted}',
              detail: [
                cleanLabel(item.category.name).isNotEmpty
                    ? cleanLabel(item.category.name)
                    : item.category.name,
                if (item.account != null)
                  cleanLabel(item.account!.name).isNotEmpty
                      ? cleanLabel(item.account!.name)
                      : item.account!.name,
                date.format(item.expense.date),
              ].join(' · '),
              icon: AppIcons.badge(
                icon: AppIcons.getCategoryIcon(item.category.id),
                color: colors.primary,
                size: 18,
                containerSize: 36,
                borderRadius: 12,
              ),
              onTap: () => AddExpenseSheet.edit(context, item),
            ),
          ),
      if (_filter != _Activity.expenses)
        for (final item in state.recentTransfers)
          (
            date: item.transfer.date,
            row: LedgerRow(
              "${() {
                final name = cleanLabel(item.fromAccount?.name ?? '');
                return name.isNotEmpty ? name : (item.fromAccount?.name ?? 'Account');
              }()} → ${() {
                final name = cleanLabel(item.toAccount?.name ?? '');
                return name.isNotEmpty ? name : (item.toAccount?.name ?? 'Account');
              }()}",
              Money(item.transfer.amountSen).formatted,
              detail: [
                'Transfer',
                if (cleanLabel(item.transfer.note ?? '').isNotEmpty)
                  cleanLabel(item.transfer.note!),
                date.format(item.transfer.date),
              ].join(' · '),
              icon: AppIcons.badge(
                icon: Icons.swap_horiz_rounded,
                color: colors.accent,
                size: 18,
                containerSize: 36,
                borderRadius: 12,
              ),
            ),
          ),
    ];
    return entries..sort((a, b) => b.date.compareTo(a.date));
  }
}

class _SpendingSummary extends StatefulWidget {
  const _SpendingSummary(this.state, {required this.hidden});
  final bool hidden;
  final DashboardState state;

  @override
  State<_SpendingSummary> createState() => _SpendingSummaryState();
}

class _SpendingSummaryState extends State<_SpendingSummary> {
  bool _whyExpanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final state = widget.state;
    final hidden = widget.hidden;
    final safe = state.safeToSpend;
    final spent = state.totalSpentThisCycle;
    final left = state.remainingFlexibleBudget;
    final cap = spent.sen + left.sen;
    final progress = cap > 0 ? (spent.sen / cap).clamp(0.0, 1.0) : 0.0;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 240);

    return GlassPanel(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.primary.withValues(alpha: colors.isDark ? 0.14 : 0.10),
          colors.accent.withValues(alpha: colors.isDark ? 0.08 : 0.05),
          colors.glassFill,
        ],
      ),
      borderColor: colors.primary.withValues(alpha: 0.28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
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
                icon: const Icon(Icons.calendar_today_rounded, size: 15),
                label: const Text('Calendar'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          LedgerAmount(
            (safe.todayCustomTarget ?? safe.safeDailyAmount).sen,
            primary: true,
          ),
          const SizedBox(height: 6),
          Text(
            'Payday in ${safe.daysUntilPayday} ${safe.daysUntilPayday == 1 ? "day" : "days"}',
            style: text.bodySmall,
          ),
          if (safe.todayCustomTarget != null) ...[
            const SizedBox(height: 2),
            Text(
              'Calculated pace · ${safe.safeDailyAmount.formatted}/day',
              style: text.bodySmall,
            ),
          ],
          if (safe.todayCustomTarget != null &&
              safe.todayCustomTarget!.sen > safe.safeDailyAmount.sen) ...[
            const SizedBox(height: 4),
            Text(
              '${Money(safe.todayCustomTarget!.sen - safe.safeDailyAmount.sen).formatted} above calculated pace',
              style: text.bodySmall?.copyWith(color: colors.warning),
            ),
          ],
          if (!hidden &&
              !state.planning.needsBalance &&
              state.budget.reserved > state.totalLiquidOnHand.sen) ...[
            const SizedBox(height: 6),
            Text(
              'Short by ${Money(state.budget.reserved - state.totalLiquidOnHand.sen).formatted} for bills',
              style: text.bodySmall?.copyWith(
                color: colors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (safe.isLiquidityConstrained)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Daily pace limited by cash on hand',
                style: text.bodySmall?.copyWith(
                  color: colors.warning,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              SoundFx.play(Sfx.select);
              setState(() => _whyExpanded = !_whyExpanded);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.glassFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.glassBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Why this amount?',
                      style: text.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _whyExpanded ? 0.5 : 0.0,
                    duration: animDuration,
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      Icons.expand_more_rounded,
                      size: 20,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: animDuration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child:
                _whyExpanded
                    ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: GlassPanel(
                        radius: 16,
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            LedgerRow('Flexible plan left', left.formatted),
                            const Divider(),
                            if (!state.planning.needsBalance) ...[
                              LedgerRow(
                                'Available cash',
                                hidden
                                    ? 'Hidden'
                                    : state.totalLiquidOnHand.formatted,
                              ),
                              const Divider(),
                              LedgerRow(
                                'Still due before payday',
                                Money(state.budget.reserved).formatted,
                              ),
                              const Divider(),
                            ],
                            LedgerRow(
                              'Available for spending',
                              hidden && safe.isLiquidityConstrained
                                  ? 'Hidden'
                                  : safe.effectiveDisposable.formatted,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              state.planning.needsBalance
                                  ? 'This estimate uses the flexible plan only. Set your balance to include cash and bills.'
                                  : 'The lower of flexible money and cash after bills is divided by ${safe.workdaysOnly && safe.workdaysUntilPayday > 0 ? safe.workdaysUntilPayday : safe.daysUntilPayday} days.',
                              style: text.bodySmall,
                            ),
                            if (state.budget.due.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              const LedgerHeading('Due before payday'),
                              for (final d in state.budget.due)
                                LedgerRow(
                                  cleanLabel(d.item.title).isNotEmpty
                                      ? cleanLabel(d.item.title)
                                      : d.item.title,
                                  Money(d.left).formatted,
                                  detail:
                                      '${d.date.isBefore(state.cycle.start) ? "Carried forward" : DateFormat('d MMM').format(d.date)} · ${d.status}',
                                ),
                            ],
                          ],
                        ),
                      ),
                    )
                    : const SizedBox.shrink(),
          ),
          const SizedBox(height: 14),
          Semantics(
            label:
                'This cycle, ${spent.formatted} spent, ${left.formatted} left',
            child: LayoutBuilder(
              builder: (_, box) {
                final count = (box.maxWidth / 7).floor().clamp(1, 70);
                final active = (progress * count).round();
                return Row(
                  children: [
                    for (var i = 0; i < count; i++)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1.2),
                          height: 14,
                          decoration: BoxDecoration(
                            color:
                                i < active
                                    ? colors.primary
                                    : colors.controlOutline.withValues(
                                      alpha: colors.isDark ? 0.36 : 0.28,
                                    ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 8,
            spacing: 12,
            children: [
              for (final (label, amount) in [
                ('Flexible spending', spent),
                ('Left to spend', left),
              ])
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: text.bodySmall),
                    const SizedBox(height: 2),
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
