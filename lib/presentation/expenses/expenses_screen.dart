import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/feedback/sound_fx.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/money.dart';
import '../../core/utils/text_clean.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/ledger.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/surface_card.dart';
import '../../data/models/expense_with_category.dart';
import '../../data/providers/dashboard_provider.dart';
import '../../data/providers/database_providers.dart';
import '../tax/tax_optimizer_screen.dart';
import 'widgets/add_expense_sheet.dart';
import 'widgets/spending_calendar_view.dart';

enum _ExpensesView { ledger, calendar, category }

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});
  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  _ExpensesView _view = _ExpensesView.ledger;
  String _period = 'all';
  String _category = 'all';
  bool _filtersExpanded = false;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Color _bucketColor(AppPalette colors, String bucket) {
    switch (bucket.toLowerCase()) {
      case 'needs':
        return colors.needs;
      case 'wants':
        return colors.wants;
      case 'savings':
        return colors.savings;
      case 'giving':
        return colors.giving;
      default:
        return colors.primary;
    }
  }

  String _displayTitle(ExpenseWithCategory item) {
    final raw = item.expense.note;
    if (raw != null && raw.trim().isNotEmpty) {
      final cleaned = cleanLabel(raw);
      if (cleaned.isNotEmpty) return cleaned;
    }
    return cleanLabel(item.category.name);
  }

  Future<void> _delete(ExpenseWithCategory item) async {
    if (item.expense.isCommitmentPayment) {
      return AddExpenseSheet.edit(context, item);
    }
    final linked = await ref
        .read(expenseRepositoryProvider)
        .hasLinkedClaim(item.expense.id);
    if (!mounted) return;
    final colors = AppColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            scrollable: true,
            title: Text(
              linked
                  ? 'Delete expense and keep receipt in Income tax?'
                  : 'Delete expense?',
            ),
            content: Text(
              '${_displayTitle(item)} · ${Money(item.expense.amountSen).formatted}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  'Delete',
                  style: TextStyle(color: colors.danger),
                ),
              ),
            ],
          ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await ref.read(expenseRepositoryProvider).deleteExpense(item.expense.id);
      SoundFx.play(Sfx.delete);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Expense deleted')));
      }
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t delete this expense. Try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(dashboardStateProvider).value;
    final categories = ref.watch(categoriesStreamProvider);
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final gutter = pageGutter(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 220);
    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: LedgerAction(
        'Log expense',
        onPressed: () => AddExpenseSheet.show(context),
      ),
      body: SafeArea(
        bottom: false,
        child: ref
            .watch(allExpensesStreamProvider)
            .when(
              loading: () => const ListSkeleton(),
              error:
                  (_, __) => LoadFailure(
                    'Couldn’t load expenses.',
                    retry: () => ref.invalidate(allExpensesStreamProvider),
                  ),
              data: (all) {
                final cycle = dashboard?.cycle;
                final range =
                    all.where((row) {
                      if (cycle == null || _period == 'all') return true;
                      final d = row.expense.date;
                      return _period == 'this'
                          ? cycle.contains(d) && !d.isAfter(DateTime.now())
                          : !d.isBefore(cycle.previous) &&
                              d.isBefore(cycle.start);
                    }).toList();
                final query = _search.text.trim().toLowerCase();
                final filtering = (_category != 'all' || query.isNotEmpty);
                final items =
                    filtering
                        ? range
                            .where(
                              (item) =>
                                  (_category == 'all' ||
                                      _category == item.category.id) &&
                                  [
                                    item.expense.note,
                                    item.category.name,
                                    item.account?.name,
                                  ].any(
                                    (value) =>
                                        value?.toLowerCase().contains(query) ??
                                        false,
                                  ),
                            )
                            .toList()
                        : range;
                final total = items.fold<int>(
                  0,
                  (sum, item) => sum + item.expense.amountSen,
                );
                final groups = <DateTime, List<ExpenseWithCategory>>{};
                for (final item in items) {
                  (groups[DateUtils.dateOnly(item.expense.date)] ??= []).add(
                    item,
                  );
                }
                final totals = <String, int>{};
                final counts = <String, int>{};
                for (final item in items) {
                  final id = item.category.id;
                  totals[id] = (totals[id] ?? 0) + item.expense.amountSen;
                  counts[id] = (counts[id] ?? 0) + 1;
                }
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    16,
                    gutter,
                    16 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    FadeSlideIn(
                      index: 0,
                      child: LedgerHeading(
                        'Expenses',
                        page: true,
                        action:
                            dashboard != null &&
                                    !dashboard.employmentType.isIntern
                                ? TextButton.icon(
                                  onPressed:
                                      () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (_) => const TaxOptimizerScreen(),
                                        ),
                                      ),
                                  icon: const Icon(
                                    Icons.account_balance_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Income tax'),
                                )
                                : null,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (_view != _ExpensesView.calendar) ...[
                      FadeSlideIn(
                        index: 1,
                        child: GlassSheenOverlay(
                          radius: 24,
                          child: GlassPanel(
                            radius: 24,
                            padding: const EdgeInsets.all(20),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                colors.primary.withValues(
                                  alpha: colors.isDark ? 0.14 : 0.10,
                                ),
                                colors.accent.withValues(
                                  alpha: colors.isDark ? 0.08 : 0.06,
                                ),
                                colors.glassFill,
                              ],
                            ),
                            borderColor: colors.primary.withValues(alpha: 0.28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  '${filtering ? "Matching" : "Total"} · ${items.length} ${items.length == 1 ? "entry" : "entries"}',
                                  style: text.bodySmall,
                                ),
                                const SizedBox(height: 4),
                                LedgerAmount(total, primary: true),
                                if (dashboard != null && _period != 'last') ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.speed_rounded,
                                        size: 15,
                                        color: colors.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Safe pace · ${dashboard.safeToSpend.safeDailyAmount.formatted}/day',
                                          style: text.bodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 14),
                                LedgerFilters(
                                  options: const {
                                    'this': 'This cycle',
                                    'last': 'Last cycle',
                                    'all': 'All time',
                                  },
                                  selected: _period,
                                  onChanged: (v) => setState(() => _period = v),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    FadeSlideIn(
                      index: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: LedgerFilters<_ExpensesView>(
                                    options: const {
                                      _ExpensesView.ledger: 'Ledger',
                                      _ExpensesView.calendar: 'Calendar',
                                      _ExpensesView.category: 'By category',
                                    },
                                    selected: _view,
                                    onChanged:
                                        (value) =>
                                            setState(() => _view = value),
                                  ),
                                ),
                              ),
                              if (_view != _ExpensesView.calendar) ...[
                                const SizedBox(width: 8),
                                Semantics(
                                  button: true,
                                  toggled: _filtersExpanded || filtering,
                                  label: 'Filter expenses',
                                  child: InkWell(
                                    key: const Key('expenses_filter_toggle'),
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () {
                                      SoundFx.play(Sfx.select);
                                      setState(
                                        () =>
                                            _filtersExpanded =
                                                !_filtersExpanded,
                                      );
                                    },
                                    child: AnimatedContainer(
                                      duration: animDuration,
                                      curve: Curves.easeOutCubic,
                                      constraints: const BoxConstraints(
                                        minHeight: 38,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            _filtersExpanded || filtering
                                                ? colors.primary.withValues(
                                                  alpha: 0.16,
                                                )
                                                : colors.glassFill,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color:
                                              _filtersExpanded || filtering
                                                  ? colors.primary.withValues(
                                                    alpha: 0.45,
                                                  )
                                                  : colors.glassBorder,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _filtersExpanded
                                                ? Icons.close_rounded
                                                : Icons.search_rounded,
                                            size: 16,
                                            color:
                                                _filtersExpanded || filtering
                                                    ? colors.primary
                                                    : colors.textSecondary,
                                          ),
                                          if (filtering && !_filtersExpanded) ...[
                                            const SizedBox(width: 4),
                                            Container(
                                              width: 7,
                                              height: 7,
                                              decoration: BoxDecoration(
                                                color: colors.primary,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (_view != _ExpensesView.calendar &&
                              filtering &&
                              !_filtersExpanded) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (query.isNotEmpty)
                                  InputChip(
                                    label: Text('“${_search.text.trim()}”'),
                                    onDeleted: () => setState(_search.clear),
                                  ),
                                if (_category != 'all')
                                  InputChip(
                                    label: Text(
                                      cleanLabel(
                                        categories.value
                                                ?.where(
                                                  (c) => c.id == _category,
                                                )
                                                .firstOrNull
                                                ?.name ??
                                            _category,
                                      ),
                                    ),
                                    onDeleted:
                                        () => setState(() => _category = 'all'),
                                  ),
                              ],
                            ),
                          ],
                          AnimatedDisclosure(
                            expanded:
                                _view != _ExpensesView.calendar &&
                                _filtersExpanded,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: GlassPanel(
                                radius: 20,
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    TextField(
                                      controller: _search,
                                      onChanged: (_) => setState(() {}),
                                      decoration: InputDecoration(
                                        hintText: 'Search expenses',
                                        isDense: true,
                                        prefixIcon: const Icon(
                                          Icons.search_rounded,
                                        ),
                                        suffixIcon:
                                            _search.text.isEmpty
                                                ? null
                                                : IconButton(
                                                  tooltip: 'Clear search',
                                                  onPressed:
                                                      () => setState(
                                                        _search.clear,
                                                      ),
                                                  icon: const Icon(
                                                    Icons.close_rounded,
                                                  ),
                                                ),
                                      ),
                                    ),
                                    if (categories.hasValue) ...[
                                      const SizedBox(height: 8),
                                      DropdownButtonFormField<String>(
                                        value: _category,
                                        isExpanded: true,
                                        itemHeight: null,
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          prefixIcon: Icon(Icons.tune_rounded),
                                        ),
                                        items: [
                                          const DropdownMenuItem(
                                            value: 'all',
                                            child: Text('All categories'),
                                          ),
                                          for (final cat
                                              in categories.requireValue)
                                            DropdownMenuItem(
                                              value: cat.id,
                                              child: Text(
                                                '${cleanLabel(cat.name)} · ${Money(totals[cat.id] ?? 0).formatted}',
                                              ),
                                            ),
                                        ],
                                        onChanged: (value) {
                                          SoundFx.play(Sfx.select);
                                          setState(
                                            () => _category = value ?? 'all',
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (categories.hasError)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed:
                                    () => ref.invalidate(
                                      categoriesStreamProvider,
                                    ),
                                child: const Text('Retry loading categories'),
                              ),
                            ),
                        ],
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: animDuration,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeIn,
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
                      child: KeyedSubtree(
                        key: ValueKey(_view),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_view == _ExpensesView.calendar) ...[
                              const SizedBox(height: 12),
                              SpendingCalendarView(
                                categoryFilterId:
                                    _category == 'all' ? null : _category,
                              ),
                            ] else if (items.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 20),
                                child: SurfaceCard(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 28,
                                  ),
                                  child: Column(
                                    children: [
                                      AppIcons.badge(
                                        icon:
                                            filtering
                                                ? Icons.search_off_rounded
                                                : Icons.receipt_long_rounded,
                                        color: colors.textSecondary,
                                        size: 24,
                                        containerSize: 48,
                                        borderRadius: 16,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        filtering
                                            ? 'No matching expenses'
                                            : 'No expenses yet',
                                        style: text.titleMedium,
                                        textAlign: TextAlign.center,
                                      ),
                                      if (filtering) ...[
                                        const SizedBox(height: 8),
                                        TextButton(
                                          onPressed: () {
                                            SoundFx.play(Sfx.select);
                                            setState(() {
                                              _search.clear();
                                              _category = 'all';
                                            });
                                          },
                                          child: const Text('Clear filters'),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              )
                            else if (_view == _ExpensesView.category) ...[
                              const SizedBox(height: 12),
                              if (categories.isLoading)
                                const LinearProgressIndicator(),
                              for (final cat in (categories.value ?? []))
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _categoryCard(
                                    catName: cleanLabel(cat.name),
                                    catId: cat.id,
                                    bucket: cat.bucket,
                                    spentSen: totals[cat.id] ?? 0,
                                    entryCount: counts[cat.id] ?? 0,
                                    totalSen: total,
                                  ),
                                ),
                            ] else
                              for (final group in groups.entries)
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const SizedBox(height: 18),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      child: Wrap(
                                        alignment:
                                            WrapAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: 8,
                                        children: [
                                          Text(
                                            DateFormat(
                                              'EEE, d MMM yyyy',
                                            ).format(group.key),
                                            style: text.bodySmall?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                          Text(
                                            Money(
                                              group.value.fold<int>(
                                                0,
                                                (sum, e) =>
                                                    sum + e.expense.amountSen,
                                              ),
                                            ).formatted,
                                            style: AppTypography.moneyAmount(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: colors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    GlassPanel(
                                      radius: 20,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 4,
                                      ),
                                      child: Column(
                                        children: [
                                          for (final (rowIdx, item)
                                              in group.value.indexed) ...[
                                            _expenseRow(item),
                                            if (rowIdx <
                                                group.value.length - 1)
                                              const Divider(height: 1),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
      ),
    );
  }

  Widget _categoryCard({
    required String catName,
    required String catId,
    required String bucket,
    required int spentSen,
    required int entryCount,
    required int totalSen,
  }) {
    final colors = AppColors.of(context);
    final accent = _bucketColor(colors, bucket);
    final ratio = totalSen == 0 ? 0.0 : (spentSen / totalSen).clamp(0.0, 1.0);
    return GlassPanel(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
      onTap: () {
        SoundFx.play(Sfx.select);
        setState(() {
          _category = catId;
          _view = _ExpensesView.ledger;
        });
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LedgerRow(
            catName,
            Money(spentSen).formatted,
            icon: AppIcons.badge(
              icon: AppIcons.getCategoryIcon(catId),
              color: accent,
              size: 18,
              containerSize: 36,
              borderRadius: 11,
            ),
            detail:
                '$entryCount ${entryCount == 1 ? "entry" : "entries"} · ${(ratio * 100).toStringAsFixed(1)}%',
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio),
              duration:
                  MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              builder:
                  (_, value, __) => LinearProgressIndicator(
                    value: value,
                    minHeight: 6,
                    backgroundColor: colors.outline.withValues(alpha: 0.4),
                    color: accent,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _expenseRow(ExpenseWithCategory item) {
    final colors = AppColors.of(context);
    final hasNote =
        item.expense.note != null && cleanLabel(item.expense.note!).isNotEmpty;
    final title = _displayTitle(item);
    final badgeColor =
        item.expense.isCommitmentPayment
            ? colors.accent
            : _bucketColor(colors, item.category.bucket);
    final detail = [
      if (hasNote) cleanLabel(item.category.name),
      if (item.account != null) cleanLabel(item.account!.name),
    ].join(' · ');

    return Dismissible(
      key: ValueKey(item.expense.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: colors.danger.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.centerRight,
        child: Icon(Icons.delete_outline_rounded, color: colors.danger),
      ),
      // The database stream owns row removal, including during a slow delete.
      confirmDismiss: (_) async {
        await _delete(item);
        return false;
      },
      child: Row(
        children: [
          Expanded(
            child: LedgerRow(
              title,
              '−${Money(item.expense.amountSen).formatted}',
              icon: AppIcons.badge(
                icon:
                    item.expense.isCommitmentPayment
                        ? Icons.account_balance_rounded
                        : AppIcons.getCategoryIcon(item.category.id),
                color: badgeColor,
                size: 18,
                containerSize: 36,
                borderRadius: 11,
              ),
              detail: detail,
              onTap: () => AddExpenseSheet.edit(context, item),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Expense actions',
            icon: Icon(
              Icons.more_horiz_rounded,
              color: colors.textSecondary,
              size: 20,
            ),
            onSelected: (action) {
              if (action == 'edit') {
                AddExpenseSheet.edit(context, item);
              } else {
                _delete(item);
              }
            },
            itemBuilder:
                (_) =>
                    item.expense.isCommitmentPayment
                        ? const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('View payment'),
                          ),
                        ]
                        : const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
          ),
        ],
      ),
    );
  }
}
