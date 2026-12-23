import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/commitment_labels.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../data/models/cycle_budget.dart';
import '../../../data/models/expense_with_category.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../data/providers/database_providers.dart';
import '../../../domain/engine/pay_cycle.dart';

class PlanningTools extends ConsumerWidget {
  const PlanningTools(this.state, {super.key});
  final DashboardState state;

  Future<void> _editSavings(BuildContext context, WidgetRef ref) async {
    var saved = state.profile.currentSavingsSen;
    var target = state.savingsTarget;
    final ok = await showGlassSheet<bool>(
      context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, refresh) {
              final colors = AppColors.of(context);
              final valid = saved >= 0 && target > 0;
              return GlassSheetScaffold(
                title: 'Emergency fund',
                subtitle:
                    'Track your progress here. Your account balances stay unchanged.',
                leadingIcon: Icons.savings_rounded,
                trailing: IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
                bottom: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PressableScale(
                        child: FilledButton(
                          onPressed:
                              valid ? () => Navigator.pop(context, true) : null,
                          child: const Text('Save progress'),
                        ),
                      ),
                    ),
                  ],
                ),
                children: [
                  FormSection(
                    title: 'Savings tracker',
                    children: [
                      TextFormField(
                        initialValue: (saved / 100).toStringAsFixed(2),
                        decoration: InputDecoration(
                          labelText: 'Already saved (RM)',
                          prefixIcon: Icon(
                            Icons.savings_outlined,
                            size: 20,
                            color: colors.savings,
                          ),
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged:
                            (v) => refresh(
                              () => saved = Money.tryParse(v)?.sen ?? -1,
                            ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: (target / 100).toStringAsFixed(2),
                        decoration: InputDecoration(
                          labelText: 'Target (RM)',
                          prefixIcon: Icon(
                            Icons.flag_rounded,
                            size: 20,
                            color: colors.primary,
                          ),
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
                ],
              );
            },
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
    SoundFx.play(Sfx.success);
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
          '${diff > 0 ? "Added" : "Moved out"} · ${CommitmentLabels.display(c)} · ${Money(c.monthlyPaymentSen).formatted}',
        );
      }
    }
    final confirmed = await showGlassSheet<bool>(
      context,
      builder: (context) {
        final colors = AppColors.of(context);
        return GlassSheetScaffold(
          title: 'Next payday · ${DateFormat.yMMMd().format(selected)}',
          subtitle: 'One-off payday adjustment',
          leadingIcon: Icons.event_repeat_rounded,
          trailing: IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
          bottom: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PressableScale(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Change once'),
                  ),
                ),
              ),
            ],
          ),
          children: [
            FormSection(
              title: 'Schedule impact',
              children: [
                if (changes.isEmpty)
                  const Text('No bills move.')
                else
                  for (final (idx, line) in changes.indexed) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(line),
                    ),
                    if (idx < changes.length - 1) const Divider(height: 1),
                  ],
              ],
            ),
            const SizedBox(height: 12),
            InlineNote(
              icon: Icons.info_outline_rounded,
              color: colors.accent,
              text:
                  'Your regular payday resumes after this date. No salary deposit will be recorded.',
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) return;
    final repo = ref.read(profileRepositoryProvider);
    await repo.movePayday(regular, selected);
    SoundFx.play(Sfx.success);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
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
            icon: AppIcons.badge(
              icon: Icons.savings_rounded,
              color: colors.savings,
              size: 18,
              containerSize: 36,
              borderRadius: 11,
            ),
            color: colors.savings,
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio),
              duration:
                  MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder:
                  (_, value, __) => LinearProgressIndicator(
                    value: value,
                    minHeight: 7,
                    backgroundColor: colors.outline.withValues(alpha: 0.4),
                    color: colors.savings,
                  ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            target == 0
                ? 'Set a target'
                : saved >= target
                ? 'Target reached'
                : '${Money(target - saved).formatted} left',
            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (updated != null) ...[
            const SizedBox(height: 2),
            Text(
              'Updated ${DateFormat.yMMMd().format(updated)}',
              style: text.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          const Divider(),
          LedgerRow(
            'Next payday',
            DateFormat('d MMM').format(state.cycle.end),
            icon: AppIcons.badge(
              icon: Icons.event_repeat_rounded,
              color: colors.accent,
              size: 18,
              containerSize: 36,
              borderRadius: 11,
            ),
            detail: 'Change once',
            onTap: () => _move(context, ref),
          ),
          const Divider(),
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
    final colors = AppColors.of(context);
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
        changes.add((name: cleanLabel(category.name), delta: delta, rows: rows));
      }
    }
    changes.sort((a, b) => b.delta.abs().compareTo(a.delta.abs()));

    void showRows(String title, List<ExpenseWithCategory> rows) {
      showGlassSheet<void>(
        context,
        builder:
            (context) => GlassSheetScaffold(
              title: title,
              subtitle:
                  '${rows.length} ${rows.length == 1 ? "entry" : "entries"}',
              leadingIcon: Icons.receipt_long_rounded,
              trailing: IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
              bottom: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
              children: [
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: Text('No entries')),
                  )
                else
                  FormSection(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    children: [
                      for (final (idx, e) in rows.indexed) ...[
                        LedgerRow(
                          (e.expense.note != null &&
                                  cleanLabel(e.expense.note!).isNotEmpty)
                              ? cleanLabel(e.expense.note!)
                              : cleanLabel(e.category.name),
                          Money(e.expense.amountSen).formatted,
                          icon: AppIcons.badge(
                            icon: AppIcons.getCategoryIcon(e.category.id),
                            color: colors.primary,
                            size: 16,
                            containerSize: 32,
                            borderRadius: 10,
                          ),
                          detail: DateFormat.yMMMd().format(e.expense.date),
                        ),
                        if (idx < rows.length - 1) const Divider(height: 1),
                      ],
                    ],
                  ),
              ],
            ),
      );
    }

    final variable =
        previous.where((e) => !e.expense.isCommitmentPayment).toList();
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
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
              CommitmentLabels.display(due.item),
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
              cleanLabel(
                categories
                        .where((c) => c.id == current!['category'])
                        .firstOrNull
                        ?.name ??
                    'Category',
              ),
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
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.flag_outlined, size: 18),
                onPressed: () async {
                  var category = categories.first.id;
                  var amount = 0;
                  final ok = await showGlassSheet<bool>(
                    context,
                    builder:
                        (context) => StatefulBuilder(
                          builder:
                              (context, refresh) => GlassSheetScaffold(
                                title: 'This cycle’s limit',
                                subtitle:
                                    'Track a spending cap for one category this cycle',
                                leadingIcon: Icons.flag_rounded,
                                trailing: IconButton(
                                  tooltip: 'Close',
                                  onPressed: () => Navigator.pop(context),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                                bottom: Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('Cancel'),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: PressableScale(
                                        child: FilledButton(
                                          onPressed:
                                              amount <= 0
                                                  ? null
                                                  : () => Navigator.pop(
                                                    context,
                                                    true,
                                                  ),
                                          child: const Text('Save limit'),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                children: [
                                  FormSection(
                                    title: 'Category cap',
                                    children: [
                                      DropdownButtonFormField<String>(
                                        isExpanded: true,
                                        value: category,
                                        decoration: const InputDecoration(
                                          labelText: 'Category',
                                          prefixIcon: Icon(
                                            Icons.category_rounded,
                                            size: 20,
                                          ),
                                        ),
                                        items: [
                                          for (final c in categories)
                                            DropdownMenuItem(
                                              value: c.id,
                                              child: Text(cleanLabel(c.name)),
                                            ),
                                        ],
                                        onChanged: (v) {
                                          if (v != null) {
                                            SoundFx.play(Sfx.select);
                                            refresh(() => category = v);
                                          }
                                        },
                                      ),
                                      const SizedBox(height: 12),
                                      TextFormField(
                                        decoration: const InputDecoration(
                                          labelText: 'Limit (RM)',
                                          prefixText: 'RM ',
                                        ),
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        onChanged:
                                            (v) => refresh(
                                              () =>
                                                  amount =
                                                      Money.tryParse(v)?.sen ??
                                                      0,
                                            ),
                                      ),
                                    ],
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
                    SoundFx.play(Sfx.success);
                    if (context.mounted) {
                      ref.invalidate(cyclePlansProvider(start));
                    }
                  }
                },
                label: const Text('Set a category limit'),
              ),
            ),
        ],
      ),
    );
  }
}
