import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../data/providers/database_providers.dart';
import '../../expenses/widgets/spending_calendar_view.dart';

class DailySpendingCalendarSheet extends ConsumerStatefulWidget {
  const DailySpendingCalendarSheet({super.key, this.initialTab = 0});

  /// 0 = interactive spending calendar, 1 = cycle daily pace planner.
  final int initialTab;

  static Future<void> show(BuildContext context, {int initialTab = 0}) {
    return showGlassSheet<void>(
      context,
      builder: (_) => DailySpendingCalendarSheet(initialTab: initialTab),
    );
  }

  @override
  ConsumerState<DailySpendingCalendarSheet> createState() =>
      _DailySpendingCalendarSheetState();
}

class _DailySpendingCalendarSheetState
    extends ConsumerState<DailySpendingCalendarSheet> {
  late int _tab;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final dashAsync = ref.watch(dashboardStateProvider);

    return dashAsync.when(
      loading:
          () => const GlassSheetScaffold(
            title: 'Daily spending',
            leadingIcon: Icons.calendar_month_rounded,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
      error:
          (_, __) => GlassSheetScaffold(
            title: 'Daily spending',
            leadingIcon: Icons.calendar_month_rounded,
            children: [
              LoadFailure(
                'Couldn’t load your budget.',
                retry: () => ref.invalidate(dashboardStateProvider),
              ),
            ],
          ),
      data: (dash) {
        final profile = dash.profile;
        final safe = dash.safeToSpend;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final payday =
            safe.nextPaydayDate ??
            DateTime(now.year, now.month, profile.paydayDayOfMonth);

        final daysUntil = safe.daysUntilPayday;
        final workdays = safe.workdaysUntilPayday;
        final weekends = safe.weekendDaysUntilPayday;

        final daysList = <DateTime>[];
        var cur = today;
        while (cur.isBefore(payday)) {
          daysList.add(cur);
          cur = cur.add(const Duration(days: 1));
        }

        final plansStream = ref
            .watch(dailyPlanRepositoryProvider)
            .watchPlansForRange(today, payday);

        return StreamBuilder<List<DailySpendingPlansTableData>>(
          stream: plansStream,
          builder: (context, snapshot) {
            final plans = snapshot.data ?? [];
            final planMap = {
              for (final p in plans)
                DateTime(p.date.year, p.date.month, p.date.day): p,
            };

            int totalPlannedSen = 0;
            for (final d in daysList) {
              final p = planMap[d];
              if (p != null) {
                totalPlannedSen += p.targetAmountSen;
              }
            }

            final remainingUnallocatedSen =
                (safe.effectiveDisposable.sen - totalPlannedSen)
                    .clamp(0, double.infinity)
                    .toInt();

            return GlassSheetScaffold(
              title: _tab == 0 ? 'Spending calendar' : 'Daily pace',
              subtitle:
                  _tab == 0
                      ? 'Tap any day to inspect spends, debts due, and activity'
                      : 'Payday · ${DateFormat('d MMM').format(payday)} · $daysUntil days left',
              leadingIcon: Icons.calendar_month_rounded,
              trailing:
                  _tab == 1
                      ? IconButton(
                        tooltip: 'About your pay cycle',
                        icon: const Icon(Icons.info_outline_rounded),
                        onPressed:
                            () => _showCycleExplanation(
                              context,
                              profile.paydayDayOfMonth,
                              daysUntil,
                              workdays,
                              weekends,
                            ),
                      )
                      : null,
              children: [
                LedgerFilters<int>(
                  options: const {0: 'Calendar', 1: 'Daily pace'},
                  selected: _tab,
                  onChanged: (value) => setState(() => _tab = value),
                ),
                const SizedBox(height: 14),
                if (_tab == 0)
                  const SpendingCalendarView()
                else ...[
                  GlassPanel(
                    radius: 20,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        colors.primary.withValues(
                          alpha: colors.isDark ? 0.13 : 0.09,
                        ),
                        colors.accent.withValues(
                          alpha: colors.isDark ? 0.08 : 0.05,
                        ),
                        colors.glassFill,
                      ],
                    ),
                    borderColor: colors.primary.withValues(alpha: 0.28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LedgerRow(
                          'Remaining budget',
                          safe.effectiveDisposable.formatted,
                        ),
                        const Divider(),
                        LedgerRow('Planned', Money(totalPlannedSen).formatted),
                        const Divider(),
                        LedgerRow(
                          'Unallocated',
                          Money(remainingUnallocatedSen).formatted,
                          color:
                              remainingUnallocatedSen == 0
                                  ? colors.warning
                                  : colors.primary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FormSection(
                    title: 'Cycle preferences',
                    children: [
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Workdays only'),
                        value: profile.workdaysOnlySafeToSpend,
                        activeColor: colors.primary,
                        onChanged: (_) => _toggleWorkdaysOnlyPreference(profile),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed:
                            () => _bulkSetWorkdayLunch(context, today, payday),
                        icon: const Icon(Icons.lunch_dining_outlined, size: 18),
                        label: const Text('Set weekday lunch budget'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (snapshot.hasError)
                    InlineNote(
                      text: 'Couldn’t load daily plans.',
                      icon: Icons.error_outline_rounded,
                      color: colors.danger,
                    )
                  else if (daysList.isNotEmpty)
                    SurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, date) in daysList.indexed) ...[
                            _day(
                              context,
                              date,
                              today,
                              payday,
                              profile,
                              planMap[date],
                            ),
                            if (i < daysList.length - 1) const Divider(),
                          ],
                        ],
                      ),
                    ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _day(
    BuildContext context,
    DateTime date,
    DateTime today,
    DateTime payday,
    UserProfileTableData profile,
    DailySpendingPlansTableData? plan,
  ) {
    final colors = AppColors.of(context);
    final weekday = date.weekday <= DateTime.friday;
    final target =
        plan?.targetAmountSen ??
        (weekday
            ? profile.defaultWorkdayTargetSen
            : profile.defaultWeekendTargetSen);
    final rawItem =
        plan?.whatToSpendOn ?? (weekday ? 'Lunch' : 'Personal / Weekend');
    final item = cleanLabel(rawItem).isNotEmpty ? cleanLabel(rawItem) : rawItem;
    final rawReason =
        plan?.reason ?? (weekday ? 'Workday meal budget' : 'Free spending');
    final reason =
        cleanLabel(rawReason).isNotEmpty ? cleanLabel(rawReason) : rawReason;
    final isToday = date == today;
    final badgeColor =
        isToday
            ? colors.primary
            : plan != null
            ? colors.accent
            : colors.textSecondary;

    return LedgerRow(
      [
        if (isToday) 'Today',
        DateFormat('EEE, d MMM').format(date),
        if (date == payday) 'Payday',
      ].join(' · '),
      Money(target).formatted,
      detail: '$item · $reason · ${plan == null ? "Default" : "Custom"}',
      color: isToday ? colors.primary : null,
      icon: AppIcons.badge(
        icon:
            isToday
                ? Icons.today_rounded
                : weekday
                ? Icons.work_outline_rounded
                : Icons.weekend_outlined,
        color: badgeColor,
        size: 16,
        containerSize: 32,
        borderRadius: 10,
      ),
      onTap:
          () => _showEditDaySheet(
            context,
            date,
            plan,
            weekday,
            target,
            item,
            reason,
          ),
    );
  }

  void _showCycleExplanation(
    BuildContext context,
    int paydayDayOfMonth,
    int totalDays,
    int workdays,
    int weekends,
  ) {
    SoundFx.play(Sfx.select);
    showDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog(
            scrollable: true,
            title: const Text('Pay cycle'),
            content: Text(
              'Regular payday · ${paydayDayOfMonth == 31 ? 'last day' : 'day $paydayDayOfMonth'}. The next $totalDays days include $workdays weekdays and $weekends weekend days. Set a weekday lunch budget to apply a target from Monday to Friday.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
    );
  }

  Future<void> _toggleWorkdaysOnlyPreference(
    UserProfileTableData profile,
  ) async {
    SoundFx.play(Sfx.select);
    final newValue = !profile.workdaysOnlySafeToSpend;
    await ref
        .read(profileRepositoryProvider)
        .updateProfile(
          UserProfileTableCompanion(workdaysOnlySafeToSpend: Value(newValue)),
        );
  }

  Future<void> _bulkSetWorkdayLunch(
    BuildContext context,
    DateTime start,
    DateTime end,
  ) async {
    final form = GlobalKey<FormState>();
    var target = const Money(1000);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            scrollable: true,
            title: const Text('Weekday lunch budget'),
            content: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Apply this lunch target to weekdays before payday. It replaces existing plans for those days.',
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    initialValue: '10.00',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Daily target',
                      prefixText: 'RM ',
                    ),
                    validator: (value) {
                      final amount = Money.tryParse(value ?? '');
                      if (amount == null) return 'Enter a valid amount.';
                      target = amount;
                      return null;
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (form.currentState!.validate()) Navigator.pop(ctx, true);
                },
                child: const Text('Apply target'),
              ),
            ],
          ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(dailyPlanRepositoryProvider)
          .bulkSetWorkdays(
            startDate: start,
            endDate: DateTime(end.year, end.month, end.day - 1),
            targetSen: target.sen,
            whatToSpendOn: 'Lunch',
            reason: 'Workday lunch allowance',
          );
      SoundFx.play(Sfx.success);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Weekday lunch target set to ${target.formatted}.'),
          ),
        );
      }
    } catch (_) {
      SoundFx.play(Sfx.error);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t update weekday targets. Try again.'),
          ),
        );
      }
    }
  }

  void _showEditDaySheet(
    BuildContext context,
    DateTime date,
    DailySpendingPlansTableData? plan,
    bool isWorkdayDefault,
    int currentTargetSen,
    String currentWhatToSpend,
    String currentReason,
  ) {
    final amountCtrl = TextEditingController(
      text: (currentTargetSen / 100).toStringAsFixed(2),
    );
    final whatCtrl = TextEditingController(text: currentWhatToSpend);
    final reasonCtrl = TextEditingController(text: currentReason);
    bool isWorkday = plan?.isWorkday ?? isWorkdayDefault;
    bool saving = false;
    String? error;

    showGlassSheet<void>(
      context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setSheetState) {
              final colors = AppColors.of(ctx);
              return GlassSheetScaffold(
                title: 'Plan ${DateFormat('EEE, d MMM').format(date)}',
                subtitle: 'Set a custom spending target for this day.',
                leadingIcon: Icons.edit_calendar_rounded,
                trailing:
                    plan != null
                        ? TextButton(
                          onPressed:
                              saving
                                  ? null
                                  : () async {
                                    setSheetState(() => saving = true);
                                    try {
                                      await ref
                                          .read(dailyPlanRepositoryProvider)
                                          .deletePlanForDate(date);
                                      SoundFx.play(Sfx.delete);
                                      if (ctx.mounted) Navigator.pop(ctx);
                                    } catch (_) {
                                      SoundFx.play(Sfx.error);
                                      if (ctx.mounted) {
                                        setSheetState(() {
                                          saving = false;
                                          error = 'Couldn’t reset this plan.';
                                        });
                                      }
                                    }
                                  },
                          child: Text(
                            'Reset',
                            style: TextStyle(color: colors.danger),
                          ),
                        )
                        : null,
                bottom: PressableScale(
                  child: FilledButton(
                    onPressed:
                        saving
                            ? null
                            : () async {
                              final amount = Money.tryParse(amountCtrl.text);
                              if (amount == null) {
                                SoundFx.play(Sfx.error);
                                setSheetState(
                                  () => error = 'Enter a valid amount.',
                                );
                                return;
                              }
                              setSheetState(() {
                                saving = true;
                                error = null;
                              });
                              try {
                                await ref
                                    .read(dailyPlanRepositoryProvider)
                                    .setPlanForDate(
                                      date: date,
                                      targetAmountSen: amount.sen,
                                      whatToSpendOn:
                                          whatCtrl.text.trim().isEmpty
                                              ? null
                                              : whatCtrl.text.trim(),
                                      reason:
                                          reasonCtrl.text.trim().isEmpty
                                              ? null
                                              : reasonCtrl.text.trim(),
                                      isWorkday: isWorkday,
                                    );
                                SoundFx.play(Sfx.success);
                                if (ctx.mounted) Navigator.pop(ctx);
                              } catch (_) {
                                SoundFx.play(Sfx.error);
                                if (ctx.mounted) {
                                  setSheetState(() {
                                    saving = false;
                                    error = 'Couldn’t save this plan.';
                                  });
                                }
                              }
                            },
                    child: Text(saving ? 'Saving…' : 'Save plan'),
                  ),
                ),
                children: [
                  AmountHeroField(
                    controller: amountCtrl,
                    label: 'Spending target',
                    hint: '0.00',
                    errorText: error,
                    onChanged: (_) {
                      if (error != null) setSheetState(() => error = null);
                    },
                  ),
                  const SizedBox(height: 16),
                  FormSection(
                    title: 'Quick presets',
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            [
                              'Lunch',
                              'Coffee',
                              'Petrol',
                              'Groceries',
                              'Hangout',
                            ].map((preset) {
                              return ActionChip(
                                label: Text(preset),
                                onPressed: () {
                                  SoundFx.play(Sfx.select);
                                  setSheetState(() {
                                    whatCtrl.text = preset;
                                    if (preset == 'Lunch') {
                                      reasonCtrl.text = 'Workday office meal';
                                    } else if (preset == 'Coffee') {
                                      reasonCtrl.text = 'Cafe / treat';
                                    } else if (preset == 'Petrol') {
                                      reasonCtrl.text = 'Fuel refill';
                                    } else if (preset == 'Groceries') {
                                      reasonCtrl.text =
                                          'Weekly household staples';
                                    } else if (preset == 'Hangout') {
                                      reasonCtrl.text =
                                          'Weekend gathering with friends';
                                    }
                                  });
                                },
                              );
                            }).toList(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FormSection(
                    title: 'Plan details',
                    children: [
                      TextField(
                        controller: whatCtrl,
                        decoration: const InputDecoration(
                          labelText: 'What to spend on',
                          hintText: 'e.g. Lunch at office, Mixed rice',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: reasonCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Reason (optional)',
                          hintText: 'e.g. Workday meal, Dinner with team',
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Workday',
                          style: Theme.of(ctx).textTheme.titleMedium,
                        ),
                        value: isWorkday,
                        activeColor: colors.primary,
                        onChanged: (val) {
                          SoundFx.play(Sfx.select);
                          setSheetState(() => isWorkday = val);
                        },
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
    ).whenComplete(() {
      amountCtrl.dispose();
      whatCtrl.dispose();
      reasonCtrl.dispose();
    });
  }
}
