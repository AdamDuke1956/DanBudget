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
  static const int _activityPageSize = 5;

  bool _balancesHidden = false;
  _Activity _filter = _Activity.all;
  int _activityPage = 0;

  void _setActivityPage(int page) {
    if (page == _activityPage) return;
    SoundFx.play(Sfx.select);
    setState(() => _activityPage = page);
  }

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
                final totalPages =
                    items.isEmpty
                        ? 1
                        : (items.length + _activityPageSize - 1) ~/
                            _activityPageSize;
                final currentPage = _activityPage.clamp(0, totalPages - 1);
                final startIndex = currentPage * _activityPageSize;
                final endIndex = (startIndex + _activityPageSize).clamp(
                  0,
                  items.length,
                );
                final pageItems = items.sublist(startIndex, endIndex);
                final reduceMotion = MediaQuery.disableAnimationsOf(context);
                return RefreshIndicator.adaptive(
                  color: colors.primary,
                  onRefresh: () async {
                    SoundFx.play(Sfx.select);
                    ref.invalidate(dashboardStateProvider);
                    ref.invalidate(pendingTransactionsStreamProvider);
                    ref.invalidate(recentInflowsStreamProvider);
                    ref.invalidate(
                      cyclePlansProvider(
                        state.cycle.start.millisecondsSinceEpoch,
                      ),
                    );
                    try {
                      await ref
                          .read(notificationSyncControllerProvider.notifier)
                          .syncNow();
                    } catch (_) {}
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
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
                                      'Enter available cash for an accurate pace.',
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
                            action: TextButton(
                              onPressed: () {
                                SoundFx.play(Sfx.select);
                                widget.onNavigateToTab?.call(1);
                              },
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('See all'),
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
                                (value) => setState(() {
                                  _filter = value;
                                  _activityPage = 0;
                                }),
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
                                  AnimatedSwitcher(
                                    duration:
                                        reduceMotion
                                            ? Duration.zero
                                            : const Duration(milliseconds: 200),
                                    switchInCurve: Curves.easeOutCubic,
                                    switchOutCurve: Curves.easeInCubic,
                                    layoutBuilder:
                                        (currentChild, previousChildren) =>
                                            Stack(
                                              alignment: Alignment.topCenter,
                                              children: [
                                                ...previousChildren,
                                                if (currentChild != null)
                                                  currentChild,
                                              ],
                                            ),
                                    transitionBuilder: (child, animation) {
                                      if (reduceMotion) return child;
                                      return FadeTransition(
                                        opacity: animation,
                                        child: SlideTransition(
                                          position: Tween<Offset>(
                                            begin: const Offset(0, 0.03),
                                            end: Offset.zero,
                                          ).animate(animation),
                                          child: child,
                                        ),
                                      );
                                    },
                                    child: Column(
                                      key: ValueKey((_filter, currentPage)),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (final (i, item)
                                            in pageItems.indexed) ...[
                                          item.row,
                                          if (i < pageItems.length - 1)
                                            const Divider(),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (totalPages > 1) ...[
                                    const Divider(),
                                    _ActivityPaginationBar(
                                      currentPage: currentPage,
                                      totalPages: totalPages,
                                      startItem: startIndex + 1,
                                      endItem: endIndex,
                                      totalItems: items.length,
                                      onPageSelected: _setActivityPage,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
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
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => DailySpendingCalendarSheet.show(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(
                      alpha: colors.isDark ? 0.16 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 13.5,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Calendar',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          LedgerAmount(
            (safe.todayCustomTarget ?? safe.safeDailyAmount).sen,
            primary: true,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _HeroStatusPill(
                icon: Icons.schedule_rounded,
                label:
                    'Payday in ${safe.daysUntilPayday} ${safe.daysUntilPayday == 1 ? "day" : "days"}',
                color: colors.textSecondary,
                filled: false,
              ),
              if (safe.todayCustomTarget != null)
                _HeroStatusPill(
                  icon: Icons.speed_rounded,
                  label: 'Pace ${safe.safeDailyAmount.formatted}/d',
                  color: colors.accent,
                ),
              if (safe.todayCustomTarget != null &&
                  safe.todayCustomTarget!.sen > safe.safeDailyAmount.sen)
                _HeroStatusPill(
                  icon: Icons.trending_up_rounded,
                  label:
                      '+${Money(safe.todayCustomTarget!.sen - safe.safeDailyAmount.sen).formatted} over pace',
                  color: colors.warning,
                ),
              if (!hidden &&
                  !state.planning.needsBalance &&
                  state.budget.reserved > state.totalLiquidOnHand.sen)
                _HeroStatusPill(
                  icon: Icons.warning_amber_rounded,
                  label:
                      'Short ${Money(state.budget.reserved - state.totalLiquidOnHand.sen).formatted} for bills',
                  color: colors.danger,
                ),
              if (safe.isLiquidityConstrained)
                _HeroStatusPill(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Cash-limited pace',
                  color: colors.warning,
                ),
            ],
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
          AnimatedDisclosure(
            expanded: _whyExpanded,
            duration: const Duration(milliseconds: 240),
            fade: false,
            child: Padding(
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
                        hidden ? 'Hidden' : state.totalLiquidOnHand.formatted,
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
                          ? 'Based on flexible plan. Set balance to include cash & bills.'
                          : 'Lower of flexible plan & cash after bills ÷ ${safe.workdaysOnly && safe.workdaysUntilPayday > 0 ? safe.workdaysUntilPayday : safe.daysUntilPayday} days.',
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
            ),
          ),
          const SizedBox(height: 14),
          Semantics(
            label:
                'This cycle, ${spent.formatted} spent, ${left.formatted} left',
            child: LayoutBuilder(
              builder: (_, box) {
                final count = (box.maxWidth / 7).floor().clamp(1, 70);
                final inactiveColor = colors.controlOutline.withValues(
                  alpha: colors.isDark ? 0.36 : 0.28,
                );
                return TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: progress),
                  duration:
                      reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 520),
                  curve: Curves.easeOutCubic,
                  builder: (_, animatedProgress, __) {
                    final exactActive = animatedProgress * count;
                    return Row(
                      children: [
                        for (var i = 0; i < count; i++)
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 1.2,
                              ),
                              height: 14,
                              decoration: BoxDecoration(
                                color: Color.lerp(
                                  inactiveColor,
                                  colors.primary,
                                  (exactActive - i).clamp(0.0, 1.0),
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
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

class _HeroStatusPill extends StatelessWidget {
  const _HeroStatusPill({
    required this.icon,
    required this.label,
    required this.color,
    this.filled = true,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color:
            filled
                ? color.withValues(alpha: colors.isDark ? 0.16 : 0.11)
                : colors.glassFill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: filled ? color.withValues(alpha: 0.32) : colors.glassBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityPaginationBar extends StatelessWidget {
  const _ActivityPaginationBar({
    required this.currentPage,
    required this.totalPages,
    required this.startItem,
    required this.endItem,
    required this.totalItems,
    required this.onPageSelected,
  });

  final int currentPage;
  final int totalPages;
  final int startItem;
  final int endItem;
  final int totalItems;
  final ValueChanged<int> onPageSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 200);
    final canPrev = currentPage > 0;
    final canNext = currentPage < totalPages - 1;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          IconButton(
            key: const Key('recent_activity_prev_page'),
            tooltip: 'Previous page',
            onPressed: canPrev ? () => onPageSelected(currentPage - 1) : null,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            color: colors.textPrimary,
            disabledColor: colors.textSecondary.withValues(alpha: 0.35),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child:
                  totalPages <= 7
                      ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 2,
                            runSpacing: 2,
                            children: [
                              for (var i = 0; i < totalPages; i++)
                                Semantics(
                                  button: true,
                                  selected: i == currentPage,
                                  label: 'Page ${i + 1} of $totalPages',
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap:
                                        i == currentPage
                                            ? null
                                            : () => onPageSelected(i),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 8,
                                      ),
                                      child: AnimatedContainer(
                                        duration: animDuration,
                                        curve: Curves.easeOutCubic,
                                        width: i == currentPage ? 18 : 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color:
                                              i == currentPage
                                                  ? colors.primary
                                                  : colors.controlOutline
                                                      .withValues(
                                                        alpha:
                                                            colors.isDark
                                                                ? 0.65
                                                                : 0.5,
                                                      ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          Text(
                            '${currentPage + 1} / $totalPages',
                            key: const Key('recent_activity_page_label'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: text.labelSmall?.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      )
                      : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primary.withValues(
                                alpha: colors.isDark ? 0.16 : 0.10,
                              ),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: colors.primary.withValues(alpha: 0.30),
                              ),
                            ),
                            child: Text(
                              '${currentPage + 1} / $totalPages',
                              key: const Key('recent_activity_page_label'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: text.labelSmall?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$startItem-$endItem of $totalItems',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: text.labelSmall?.copyWith(
                              color: colors.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
            ),
          ),
          IconButton(
            key: const Key('recent_activity_next_page'),
            tooltip: 'Next page',
            onPressed: canNext ? () => onPageSelected(currentPage + 1) : null,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            color: colors.textPrimary,
            disabledColor: colors.textSecondary.withValues(alpha: 0.35),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}
