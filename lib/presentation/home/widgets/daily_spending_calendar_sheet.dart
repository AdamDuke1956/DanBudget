import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/ledger.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../data/providers/database_providers.dart';

class DailySpendingCalendarSheet extends ConsumerStatefulWidget {
  const DailySpendingCalendarSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const DailySpendingCalendarSheet(),
    );
  }

  @override
  ConsumerState<DailySpendingCalendarSheet> createState() =>
      _DailySpendingCalendarSheetState();
}

class _DailySpendingCalendarSheetState
    extends ConsumerState<DailySpendingCalendarSheet> {
  @override
  Widget build(BuildContext context) {
    final dashAsync = ref.watch(dashboardStateProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return dashAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error:
          (_, __) => LoadFailure(
            'Couldn’t load your budget.',
            retry: () => ref.invalidate(dashboardStateProvider),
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

            return SafeArea(
              top: false,
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * .9,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
                  children: [
                    LedgerHeading(
                      'Daily spending',
                      action: IconButton(
                        tooltip: 'About your pay cycle',
                        icon: const Icon(Icons.info_outline),
                        onPressed:
                            () => _showCycleExplanation(
                              context,
                              profile.paydayDayOfMonth,
                              daysUntil,
                              workdays,
                              weekends,
                            ),
                      ),
                    ),
                    Text(
                      'Payday · ${DateFormat('d MMM').format(payday)} · $daysUntil days left',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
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
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Workdays only'),
                      value: profile.workdaysOnlySafeToSpend,
                      onChanged: (_) => _toggleWorkdaysOnlyPreference(profile),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          () => _bulkSetWorkdayLunch(context, today, payday),
                      icon: const Icon(Icons.lunch_dining_outlined, size: 18),
                      label: const Text('Set weekday lunch budget'),
                    ),
                    const SizedBox(height: 16),
                    if (snapshot.hasError)
                      const Text('Couldn’t load daily plans.')
                    else
                      for (final date in daysList) ...[
                        _day(
                          context,
                          date,
                          today,
                          payday,
                          profile,
                          planMap[date],
                        ),
                        const Divider(),
                      ],
                  ],
                ),
              ),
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
    final weekday = date.weekday <= DateTime.friday;
    final target =
        plan?.targetAmountSen ??
        (weekday
            ? profile.defaultWorkdayTargetSen
            : profile.defaultWeekendTargetSen);
    final item =
        plan?.whatToSpendOn ?? (weekday ? 'Lunch' : 'Personal / Weekend');
    final reason =
        plan?.reason ?? (weekday ? 'Workday meal budget' : 'Free spending');
    return LedgerRow(
      [
        if (date == today) 'Today',
        DateFormat('EEE, d MMM').format(date),
        if (date == payday) 'Payday',
      ].join(' · '),
      Money(target).formatted,
      detail: '$item · $reason · ${plan == null ? "Default" : "Custom"}',
      color: date == today ? AppColors.of(context).primary : null,
      onTap:
          () => _showEditDayDialog(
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
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Weekday lunch target set to ${target.formatted}.'),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t update weekday targets. Try again.'),
          ),
        );
      }
    }
  }

  void _showEditDayDialog(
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

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setDialogState) => AlertDialog(
                  backgroundColor: AppColors.surface,
                  scrollable: true,
                  title: Text(
                    'Plan ${DateFormat('EEEE, dd MMM').format(date)}',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                    ),
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (error != null)
                          Text(
                            error!,
                            style: TextStyle(color: AppColors.danger),
                          ),
                        TextField(
                          controller: amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Spending target',
                            labelStyle: TextStyle(
                              color: AppColors.textSecondary,
                            ),
                            prefixText: 'RM ',
                            filled: true,
                            fillColor: AppColors.surfaceHigh,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        Wrap(
                          spacing: 6,
                          children:
                              [
                                'Lunch',
                                'Coffee',
                                'Petrol',
                                'Groceries',
                                'Hangout',
                              ].map((preset) {
                                return ActionChip(
                                  label: Text(
                                    preset,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  backgroundColor: AppColors.surfaceHigh,
                                  onPressed: () {
                                    setDialogState(() {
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
                        const SizedBox(height: 8),

                        TextField(
                          controller: whatCtrl,
                          style: TextStyle(color: AppColors.textPrimary),
                          decoration: InputDecoration(
                            labelText: 'What to spend on',
                            labelStyle: TextStyle(
                              color: AppColors.textSecondary,
                            ),
                            hintText: 'e.g. Lunch at office, Mixed rice',
                            filled: true,
                            fillColor: AppColors.surfaceHigh,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: reasonCtrl,
                          style: TextStyle(color: AppColors.textPrimary),
                          decoration: InputDecoration(
                            labelText: 'Reason (optional)',
                            labelStyle: TextStyle(
                              color: AppColors.textSecondary,
                            ),
                            hintText: 'e.g. Workday meal, Dinner with team',
                            filled: true,
                            fillColor: AppColors.surfaceHigh,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Workday',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          value: isWorkday,
                          activeColor: AppColors.primary,
                          onChanged:
                              (val) => setDialogState(() => isWorkday = val),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    if (plan != null)
                      TextButton(
                        onPressed:
                            saving
                                ? null
                                : () async {
                                  setDialogState(() => saving = true);
                                  try {
                                    await ref
                                        .read(dailyPlanRepositoryProvider)
                                        .deletePlanForDate(date);
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  } catch (_) {
                                    if (ctx.mounted) {
                                      setDialogState(() {
                                        saving = false;
                                        error = 'Couldn’t reset this plan.';
                                      });
                                    }
                                  }
                                },
                        child: Text(
                          'Reset',
                          style: TextStyle(color: AppColors.danger),
                        ),
                      ),
                    TextButton(
                      onPressed: saving ? null : () => Navigator.pop(ctx),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed:
                          saving
                              ? null
                              : () async {
                                final amount = Money.tryParse(amountCtrl.text);
                                if (amount == null) {
                                  setDialogState(
                                    () => error = 'Enter a valid amount.',
                                  );
                                  return;
                                }
                                setDialogState(() {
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
                                  if (ctx.mounted) Navigator.pop(ctx);
                                } catch (_) {
                                  if (ctx.mounted) {
                                    setDialogState(() {
                                      saving = false;
                                      error = 'Couldn’t save this plan.';
                                    });
                                  }
                                }
                              },
                      child: Text(saving ? 'Saving…' : 'Save plan'),
                    ),
                  ],
                ),
          ),
    );
  }
}
