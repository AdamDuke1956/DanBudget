import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../data/providers/database_providers.dart';
import '../../../data/models/expense_with_category.dart';
import '../../../data/models/cycle_budget.dart';
import '../../../domain/engine/pay_cycle.dart';

class PlanningTools extends ConsumerWidget {
  const PlanningTools(this.state, {super.key});
  final DashboardState state;

  Future<void> _editSavings(BuildContext context, WidgetRef ref) async {
    var saved = state.profile.currentSavingsSen;
    var target = state.savingsTarget;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, refresh) => AlertDialog(
                  scrollable: true,
                  title: const Text('Emergency fund'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Track your progress here. Your account balances stay unchanged.',
                      ),
                      TextFormField(
                        initialValue: (saved / 100).toStringAsFixed(2),
                        decoration: const InputDecoration(
                          labelText: 'Already saved (RM)',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged:
                            (v) => refresh(
                              () => saved = Money.tryParse(v)?.sen ?? -1,
                            ),
                      ),
                      TextFormField(
                        initialValue: (target / 100).toStringAsFixed(2),
                        decoration: const InputDecoration(
                          labelText: 'Target (RM)',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged:
                            (v) => refresh(
                              () => target = Money.tryParse(v)?.sen ?? 0,
                            ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed:
                          saved < 0 || target <= 0
                              ? null
                              : () => Navigator.pop(context, true),
                      child: const Text('Save progress'),
                    ),
                  ],
                ),
          ),
    );
    if (ok != true || !context.mounted) return;
    final db = ref.read(databaseProvider);
    final repo = ref.read(profileRepositoryProvider);
    await db.transaction(() async {
      await db.customStatement(
        'UPDATE planning SET savings_target=?,savings_updated=?',
        [target, DateTime.now().millisecondsSinceEpoch],
      );
      await repo.updateSavings(saved);
    });
  }

  Future<void> _move(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final day = state.profile.paydayDayOfMonth;
    final cycle = state.cycle;
    final settings = state.planning;
    final regular = settings.moved == cycle.end ? settings.regular! : cycle.end;
    final following = PayCycle.at(regular, day).end;
    final selected = await showDatePicker(
      context: context,
      initialDate: cycle.end,
      firstDate: DateTime(now.year, now.month, now.day + 1),
      lastDate: following.subtract(const Duration(days: 1)),
    );
    if (!context.mounted || selected == null || selected == cycle.end) return;
    final preview = PayCycle(cycle.previous, cycle.start, selected);
    final changes = <String>[];
    for (final c in state.activeCommitments) {
      final diff = c.dueDatesIn(preview).length - c.dueDatesIn(cycle).length;
      if (diff != 0) {
        changes.add(
          '${diff > 0 ? "Added" : "Moved out"} · ${c.title} · ${Money(c.monthlyPaymentSen).formatted}',
        );
      }
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            scrollable: true,
            title: Text('Next payday · ${DateFormat.yMMMd().format(selected)}'),
            content: Text(
              '${changes.isEmpty ? "No bills move." : changes.join("\n")}\n\nYour regular payday resumes after this date. No salary deposit will be recorded.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Change once'),
              ),
            ],
          ),
    );
    if (confirmed != true || !context.mounted) return;
    final repo = ref.read(profileRepositoryProvider);
    await repo.movePayday(regular, selected);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = state.profile.currentSavingsSen;
    final target = state.savingsTarget;
    final ratio = target > 0 ? (saved / target).clamp(0.0, 1.0) : 0.0;
    final updated = state.planning.savingsUpdated;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LedgerHeading(
            'Emergency fund',
            action: TextButton(
              onPressed: () => _editSavings(context, ref),
              child: const Text('Edit savings'),
            ),
          ),
          LedgerRow(
            '${Money(saved).formatted} of ${Money(target).formatted}',
            '${(ratio * 100).round()}%',
          ),
          LinearProgressIndicator(value: ratio),
          Text(
            target == 0
                ? 'Set a target'
                : saved >= target
                ? 'Target reached'
                : '${Money(target - saved).formatted} left',
          ),
          if (updated != null)
            Text(
              'Updated ${DateFormat.yMMMd().format(updated)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const Divider(),
          LedgerRow(
            'Next payday',
            DateFormat('d MMM').format(state.cycle.end),
            detail: 'Change once',
            onTap: () => _move(context, ref),
          ),
          _Review(state),
        ],
      ),
    );
  }
}

class _Review extends ConsumerWidget {
  const _Review(this.state);
  final DashboardState state;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cycle = state.cycle;
    final start = cycle.start.millisecondsSinceEpoch;
    final plans = ref.watch(cyclePlansProvider(start)).value;
    final last = plans?[cycle.previous.millisecondsSinceEpoch];
    final current = plans?[start];
    final expenses = ref.watch(allExpensesStreamProvider).value ?? [];
    final before =
        PayCycle.at(
          cycle.previous.subtract(const Duration(days: 1)),
          state.profile.paydayDayOfMonth,
        ).start;
    final previous =
        expenses
            .where(
              (e) =>
                  !e.expense.date.isBefore(cycle.previous) &&
                  e.expense.date.isBefore(cycle.start),
            )
            .toList();
    int sum(Iterable<ExpenseWithCategory> rows) =>
        rows.fold<int>(0, (n, e) => n + e.expense.amountSen);
    final categories = ref.watch(categoriesStreamProvider).value ?? [];
    final changes =
        <({String name, int delta, List<ExpenseWithCategory> rows})>[];
    for (final category in categories) {
      final rows = previous.where((e) => e.category.id == category.id).toList();
      final old = expenses.where(
        (e) =>
            e.category.id == category.id &&
            !e.expense.date.isBefore(before) &&
            e.expense.date.isBefore(cycle.previous),
      );
      final delta = sum(rows) - sum(old);
      if (delta != 0) {
        changes.add((name: category.name, delta: delta, rows: rows));
      }
    }
    changes.sort((a, b) => b.delta.abs().compareTo(a.delta.abs()));
    void showRows(String title, List<ExpenseWithCategory> rows) {
      showDialog<void>(
        context: context,
        builder:
            (context) => SimpleDialog(
              title: Text(title),
              children: [
                if (rows.isEmpty) const Text('No entries'),
                for (final e in rows)
                  ListTile(
                    title: Text(e.expense.note ?? e.category.name),
                    subtitle: Text(
                      '${DateFormat.yMMMd().format(e.expense.date)} · ${Money(e.expense.amountSen).formatted}',
                    ),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            ),
      );
    }

    final variable =
        previous.where((e) => !e.expense.isCommitmentPayment).toList();
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text('Payday review'),
      subtitle: Text(
        'Last cycle · ${DateFormat('d MMM').format(cycle.previous)} – ${DateFormat('d MMM').format(cycle.start.subtract(const Duration(days: 1)))}',
      ),
      children: [
        LedgerRow(
          'All outflows',
          Money(sum(previous)).formatted,
          onTap: () => showRows('Last cycle', previous),
        ),
        LedgerRow(
          'Everyday spending',
          Money(sum(variable)).formatted,
          detail:
              last == null
                  ? 'No saved plan for this cycle'
                  : 'Original flexible plan · ${Money(last['flexible'] as int).formatted}',
          onTap: () => showRows('Everyday spending', variable),
        ),
        for (final due in state.budget.due.where(
          (d) => d.date.isBefore(cycle.start),
        ))
          LedgerRow(
            due.item.title,
            Money(due.left).formatted,
            detail: 'Carried forward · ${due.status}',
          ),
        for (final c in changes.take(2))
          LedgerRow(
            c.name,
            '${c.delta > 0 ? "+" : "−"}${Money(c.delta.abs()).formatted}',
            detail: 'Change from cycle before',
            onTap: () => showRows(c.name, c.rows),
          ),
        if (current?['category'] != null)
          LedgerRow(
            categories
                    .where((c) => c.id == current!['category'])
                    .firstOrNull
                    ?.name ??
                'Category',
            Money(
              sum(
                expenses.where(
                  (e) =>
                      cycle.contains(e.expense.date) &&
                      e.category.id == current!['category'],
                ),
              ),
            ).formatted,
            detail:
                'This cycle · limit ${Money(current!['amount'] as int).formatted}',
          ),
        if (categories.isNotEmpty)
          TextButton(
            onPressed: () async {
              String category = categories.first.id;
              int amount = 0;
              final ok = await showDialog<bool>(
                context: context,
                builder:
                    (context) => StatefulBuilder(
                      builder:
                          (context, refresh) => AlertDialog(
                            scrollable: true,
                            title: const Text('This cycle’s limit'),
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  value: category,
                                  items: [
                                    for (final c in categories)
                                      DropdownMenuItem(
                                        value: c.id,
                                        child: Text(c.name),
                                      ),
                                  ],
                                  onChanged:
                                      (v) => refresh(() => category = v!),
                                ),
                                TextFormField(
                                  decoration: const InputDecoration(
                                    labelText: 'Limit (RM)',
                                  ),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged:
                                      (v) => refresh(
                                        () =>
                                            amount =
                                                Money.tryParse(v)?.sen ?? 0,
                                      ),
                                ),
                              ],
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed:
                                    amount <= 0
                                        ? null
                                        : () => Navigator.pop(context, true),
                                child: const Text('Save limit'),
                              ),
                            ],
                          ),
                    ),
              );
              if (ok == true && context.mounted) {
                await ref.read(databaseProvider).customStatement(
                  'UPDATE cycle_plans SET category=?,amount=? WHERE start=?',
                  [category, amount, start],
                );
                if (context.mounted) ref.invalidate(cyclePlansProvider(start));
              }
            },
            child: const Text('Set a category limit'),
          ),
      ],
    );
  }
}
