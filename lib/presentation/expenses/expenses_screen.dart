import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/app_icons.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/ledger.dart';
import '../../data/models/expense_with_category.dart';
import '../../data/providers/dashboard_provider.dart';
import '../../data/providers/database_providers.dart';
import '../tax/tax_optimizer_screen.dart';
import 'widgets/add_expense_sheet.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});
  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  bool _byCategory = false;
  String _period = 'all';
  String _category = 'all';
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _delete(ExpenseWithCategory item) async {
    if (item.expense.isCommitmentPayment) {
      return AddExpenseSheet.edit(context, item);
    }
    final linked = await ref
        .read(expenseRepositoryProvider)
        .hasLinkedClaim(item.expense.id);
    if (!mounted) return;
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
              '${item.expense.note ?? item.category.name} · ${Money(item.expense.amountSen).formatted}',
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
                  style: TextStyle(color: AppColors.of(context).danger),
                ),
              ),
            ],
          ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await ref.read(expenseRepositoryProvider).deleteExpense(item.expense.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Expense deleted')));
      }
    } catch (_) {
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
    return Scaffold(
      bottomNavigationBar: LedgerAction(
        'Log expense',
        onPressed: () => AddExpenseSheet.show(context),
      ),
      body: SafeArea(
        bottom: false,
        child: ref
            .watch(allExpensesStreamProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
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
                  padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 16),
                  children: [
                    LedgerHeading(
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
                    const SizedBox(height: 12),
                    Text(
                      '${filtering ? "Matching expenses" : "Expenses in range"} · ${items.length} ${items.length == 1 ? "entry" : "entries"}',
                      style: text.bodySmall,
                    ),
                    LedgerAmount(total, primary: true),
                    LedgerFilters(
                      options: const {
                        'this': 'This cycle',
                        'last': 'Last cycle',
                        'all': 'All time',
                      },
                      selected: _period,
                      onChanged: (v) => setState(() => _period = v),
                    ),
                    if (dashboard != null && _period != 'last')
                      Text(
                        'This cycle · ${dashboard.safeToSpend.safeDailyAmount.formatted}/day safe pace',
                        style: text.bodySmall,
                      ),
                    const SizedBox(height: 16),
                    LedgerFilters(
                      options: const {false: 'Ledger', true: 'By category'},
                      selected: _byCategory,
                      onChanged: (value) => setState(() => _byCategory = value),
                    ),
                    const SizedBox(height: 12),
                    if (!_byCategory || filtering) ...[
                      TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search expenses',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon:
                              _search.text.isEmpty
                                  ? null
                                  : IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: () => setState(_search.clear),
                                    icon: const Icon(Icons.close),
                                  ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (categories.hasValue)
                        DropdownButtonFormField<String>(
                          value: _category,
                          isExpanded: true,
                          itemHeight: null,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.tune_outlined),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: 'all',
                              child: Text('All categories'),
                            ),
                            for (final cat in categories.requireValue)
                              DropdownMenuItem(
                                value: cat.id,
                                child: Text(
                                  '${cat.name} · ${Money(totals[cat.id] ?? 0).formatted}',
                                ),
                              ),
                          ],
                          onChanged:
                              (value) =>
                                  setState(() => _category = value ?? 'all'),
                        ),
                    ],
                    if (categories.hasError)
                      TextButton(
                        onPressed:
                            () => ref.invalidate(categoriesStreamProvider),
                        child: const Text('Retry loading categories'),
                      ),
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 32),
                        child: Center(
                          child: Text(
                            filtering
                                ? 'No matching expenses'
                                : 'No expenses yet',
                            style: text.titleMedium,
                          ),
                        ),
                      ),
                    if (filtering && items.isEmpty)
                      TextButton(
                        onPressed:
                            () => setState(() {
                              _search.clear();
                              _category = 'all';
                            }),
                        child: const Text('Clear filters'),
                      ),
                    if (_byCategory && items.isNotEmpty) ...[
                      if (categories.isLoading) const LinearProgressIndicator(),
                      for (final cat in categories.value ?? []) ...[
                        LedgerRow(
                          cat.name,
                          Money(totals[cat.id] ?? 0).formatted,
                          icon: Icon(
                            AppIcons.getCategoryIcon(cat.id),
                            size: 20,
                          ),
                          detail:
                              '${counts[cat.id] ?? 0} entries · ${total == 0 ? "0" : ((totals[cat.id] ?? 0) * 100 / total).toStringAsFixed(1)}%',
                          onTap:
                              () => setState(() {
                                _category = cat.id;
                                _byCategory = false;
                              }),
                        ),
                        LinearProgressIndicator(
                          value: total == 0 ? 0 : (totals[cat.id] ?? 0) / total,
                          backgroundColor: colors.outline,
                        ),
                      ],
                    ] else
                      for (final group in groups.entries) ...[
                        const SizedBox(height: 20),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 8,
                          children: [
                            Text(
                              DateFormat('EEE, d MMM yyyy').format(group.key),
                              style: text.bodySmall,
                            ),
                            Text(
                              Money(
                                group.value.fold<int>(
                                  0,
                                  (sum, e) => sum + e.expense.amountSen,
                                ),
                              ).formatted,
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                        for (final item in group.value) ...[
                          _expenseRow(item),
                          const Divider(),
                        ],
                      ],
                  ],
                );
              },
            ),
      ),
    );
  }

  Widget _expenseRow(ExpenseWithCategory item) {
    final colors = AppColors.of(context);
    return Dismissible(
      key: ValueKey(item.expense.id),
      direction: DismissDirection.endToStart,
      background: Align(
        alignment: Alignment.centerRight,
        child: Icon(Icons.delete_outline, color: colors.danger),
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
              item.expense.note ?? item.category.name,
              '−${Money(item.expense.amountSen).formatted}',
              icon: Icon(
                AppIcons.getCategoryIcon(item.category.id),
                size: 20,
                color: colors.textSecondary,
              ),
              detail: [
                if (item.expense.note != null) item.category.name,
                if (item.account != null) item.account!.name,
              ].join(' · '),
              onTap: () => AddExpenseSheet.edit(context, item),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Expense actions',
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
