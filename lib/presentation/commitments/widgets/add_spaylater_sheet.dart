import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/commitment_labels.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/local/app_database.dart';
import '../../../data/models/cycle_budget.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../data/providers/database_providers.dart';
import '../../../domain/engine/pay_cycle.dart';

class _ShopeeCycle {
  const _ShopeeCycle({
    required this.index,
    required this.billLabel,
    required this.dueLabel,
    required this.statementDay,
    required this.dueDay,
  });

  final int index;
  final String billLabel;
  final String dueLabel;
  final int statementDay;
  final int dueDay;
}

const _shopeeCycles = [
  _ShopeeCycle(
    index: 0,
    billLabel: 'Bill 1st',
    dueLabel: 'Due 10th',
    statementDay: 1,
    dueDay: 10,
  ),
  _ShopeeCycle(
    index: 1,
    billLabel: 'Bill 11th',
    dueLabel: 'Due 20th',
    statementDay: 11,
    dueDay: 20,
  ),
  _ShopeeCycle(
    index: 2,
    billLabel: 'Bill 21st',
    dueLabel: 'Due 1st',
    statementDay: 21,
    dueDay: 1,
  ),
  _ShopeeCycle(
    index: 3,
    billLabel: 'Bill 25th',
    dueLabel: 'Due 5th',
    statementDay: 25,
    dueDay: 5,
  ),
];

class AddSpayLaterSheet extends ConsumerStatefulWidget {
  final CommitmentsTableData? existingItem;
  final DateTime? initialPostedDate;

  const AddSpayLaterSheet({
    super.key,
    this.existingItem,
    this.initialPostedDate,
  });

  bool get isEditing => existingItem != null;

  static Future<void> show(
    BuildContext context, {
    DateTime? initialPostedDate,
  }) {
    return showGlassSheet(
      context,
      builder: (_) => AddSpayLaterSheet(initialPostedDate: initialPostedDate),
    );
  }

  static Future<void> edit(BuildContext context, CommitmentsTableData item) {
    return showGlassSheet(
      context,
      builder: (_) => AddSpayLaterSheet(existingItem: item),
    );
  }

  @override
  ConsumerState<AddSpayLaterSheet> createState() => _AddSpayLaterSheetState();
}

class _AddSpayLaterSheetState extends ConsumerState<AddSpayLaterSheet> {
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _customMonthlyController = TextEditingController();

  String _selectedTag = SpayLaterTitle.tags.first;
  int _selectedTenure = 3; // 1, 3, 6, 12
  int _monthsAlreadyPaid = 0;
  bool _includeShopeeFee = true;
  late DateTime _postedDate;
  int _shopeeCycle = 0; // 0..3 preset, 4 custom
  int _dueDay = 10;
  int _manualDueDay = 10;
  DateTime? _manualFirstDue;

  String? _nameError;
  String? _priceError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingItem;
    if (existing != null) {
      final parsed = SpayLaterTitle.parse(existing.title);
      _selectedTag = parsed.tag ?? SpayLaterTitle.tags.first;
      _nameController.text = parsed.name;
      _priceController.text = (existing.totalAmountSen / 100).toStringAsFixed(2);
      _customMonthlyController.text = (existing.monthlyPaymentSen / 100)
          .toStringAsFixed(2);
      _selectedTenure = existing.totalTenureMonths;
      _monthsAlreadyPaid =
          (existing.totalTenureMonths - existing.remainingTenureMonths).clamp(
            0,
            (_selectedTenure - 1).clamp(0, 999),
          );
      _includeShopeeFee = existing.interestRateAnnual > 0;
      _postedDate = existing.createdAt.toLocal();
      _dueDay = existing.dueDayOfMonth;
      _manualDueDay = existing.dueDayOfMonth;
      _shopeeCycle = _cycleIndexForDueDay(_dueDay);
      // Preserve the existing stored/legacy first payment month unless the user
      // changes the posted date or billing cycle.
      _manualFirstDue = existing.firstDue;
    } else {
      final now = widget.initialPostedDate ?? DateTime.now();
      _postedDate = DateTime(now.year, now.month, now.day);
      final preferredDueDay = _inferCommonSpayLaterDueDay();
      if (preferredDueDay != null) {
        _dueDay = preferredDueDay;
        _manualDueDay = preferredDueDay;
        _shopeeCycle = _cycleIndexForDueDay(preferredDueDay);
      }
    }
  }

  int _cycleIndexForDueDay(int day) {
    for (final c in _shopeeCycles) {
      if (c.dueDay == day) return c.index;
    }
    return 4;
  }

  int? _inferCommonSpayLaterDueDay() {
    final active =
        ref.read(activeCommitmentsStreamProvider).value ??
        ref.read(dashboardStateProvider).value?.activeCommitments;
    if (active == null) return null;
    final counts = <int, int>{};
    for (final c in active) {
      if (c.type.toLowerCase() == 'spaylater') {
        counts.update(c.dueDayOfMonth, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    if (counts.isEmpty) return null;
    final sorted =
        counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _customMonthlyController.dispose();
    super.dispose();
  }

  double get _purchasePrice {
    return Money.tryParse(_priceController.text)?.ringgit ?? 0.0;
  }

  double get _calculatedMonthly {
    if (_purchasePrice <= 0) return 0.0;
    if (_selectedTenure == 1) return _purchasePrice;
    final feeMultiplier =
        _includeShopeeFee ? (1 + (0.015 * _selectedTenure)) : 1.0;
    return (_purchasePrice * feeMultiplier) / _selectedTenure;
  }

  double get _activeMonthly {
    final customText = _customMonthlyController.text.trim();
    if (customText.isNotEmpty) {
      final manual = Money.tryParse(customText)?.ringgit ?? 0.0;
      if (manual > 0) return manual;
    }
    return _calculatedMonthly;
  }

  double get _totalCost {
    if (_selectedTenure == 1) return _purchasePrice;
    if (_includeShopeeFee) {
      return _purchasePrice * (1 + (0.015 * _selectedTenure));
    }
    return _purchasePrice;
  }

  int get _remainingTenure {
    final remaining = _selectedTenure - _monthsAlreadyPaid;
    return remaining > 0 ? remaining : 1;
  }

  double get _remainingCost => _activeMonthly * _remainingTenure;

  DateTime get _calculatedFirstDue {
    if (_shopeeCycle >= 0 && _shopeeCycle < _shopeeCycles.length) {
      final cycle = _shopeeCycles[_shopeeCycle];
      return CommitmentSchedule.firstDueAfterStatement(
        _postedDate,
        statementDay: cycle.statementDay,
        dueDay: cycle.dueDay,
      );
    }
    return CommitmentSchedule.firstSpayLaterDue(_postedDate, _dueDay);
  }

  DateTime get _effectiveFirstDue {
    if (_manualFirstDue != null) {
      return PayCycle.dayInMonth(
        _manualFirstDue!.year,
        _manualFirstDue!.month,
        _dueDay,
      );
    }
    return _calculatedFirstDue;
  }

  bool get _isFirstDueOverridden {
    if (_manualFirstDue == null) return false;
    final eff = _effectiveFirstDue;
    final calc = _calculatedFirstDue;
    return eff.year != calc.year || eff.month != calc.month;
  }

  bool _validate() {
    final rawName = _nameController.text.trim();
    final price = Money.tryParse(_priceController.text);
    setState(() {
      _nameError = rawName.isEmpty ? 'Enter the item name' : null;
      _priceError =
          price == null || price.sen <= 0 ? 'Enter a valid price' : null;
    });
    return _nameError == null && _priceError == null;
  }

  Future<void> _saveSpayLaterItem() async {
    final rawName = _nameController.text.trim();
    final formattedTitle = SpayLaterTitle.compose(_selectedTag, rawName);
    final totalSen = Money.fromRinggit(_totalCost).sen;
    final monthlySen = Money.fromRinggit(_activeMonthly).sen;
    final remainingSen = Money.fromRinggit(_remainingCost).sen;
    final firstDue = _effectiveFirstDue;

    if (widget.isEditing) {
      await ref
          .read(commitmentRepositoryProvider)
          .updateCommitment(
            id: widget.existingItem!.id,
            title: formattedTitle,
            type: 'spaylater',
            totalAmountSen: totalSen,
            monthlyPaymentSen: monthlySen,
            remainingAmountSen: remainingSen,
            interestRateAnnual: _includeShopeeFee ? 0.18 : 0.0,
            totalTenureMonths: _selectedTenure,
            remainingTenureMonths: _remainingTenure,
            dueDayOfMonth: _dueDay,
            firstDueDate: firstDue,
            isActive: remainingSen > 0 && _remainingTenure > 0,
          );
    } else {
      await ref
          .read(commitmentRepositoryProvider)
          .addCommitment(
            title: formattedTitle,
            type: 'spaylater',
            totalAmountSen: totalSen,
            monthlyPaymentSen: monthlySen,
            remainingAmountSen: remainingSen,
            interestRateAnnual: _includeShopeeFee ? 0.18 : 0.0,
            totalTenureMonths: _selectedTenure,
            remainingTenureMonths: _remainingTenure,
            dueDayOfMonth: _dueDay,
            firstDueDate: firstDue,
          );
    }

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isEditing
                ? 'Updated $rawName (RM ${_activeMonthly.toStringAsFixed(2)}/mo · first due ${DateFormat('d MMM yyyy').format(firstDue)})'
                : 'Added $rawName (RM ${_activeMonthly.toStringAsFixed(2)}/mo · first due ${DateFormat('d MMM yyyy').format(firstDue)})',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final dashboardAsync = ref.watch(dashboardStateProvider);
    final firstDue = _effectiveFirstDue;
    final previewDates = CommitmentSchedule.schedule(
      firstDue,
      _dueDay,
      _remainingTenure,
      skip: _monthsAlreadyPaid,
    );
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return GlassSheetScaffold(
      title:
          widget.isEditing
              ? 'Edit SPayLater purchase'
              : 'Add SPayLater purchase',
      subtitle: 'Statement-aware first payment and instalment preview',
      leadingIcon: Icons.shopping_bag_rounded,
      bottom: SaveButton(
        label: widget.isEditing ? 'Save changes' : 'Add SPayLater purchase',
        onValidate: _validate,
        onPressed: _saveSpayLaterItem,
      ),
      children: [
        FormSection(
          title: 'Item',
          children: [
            ChoicePills<String>(
              options: {for (final tag in SpayLaterTitle.tags) tag: tag},
              selected: _selectedTag,
              iconBuilder: AppIcons.getSpayLaterTagIcon,
              wrap: false,
              onChanged: (tag) => setState(() => _selectedTag = tag),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              decoration: InputDecoration(
                labelText: 'Item name',
                hintText: 'e.g. PopMart League of Legends, Sneakers',
                errorText: _nameError,
                prefixIcon: Icon(
                  AppIcons.getSpayLaterTagIcon(_selectedTag),
                  size: 20,
                  color: colors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AmountHeroField(
          controller: _priceController,
          label: 'Total purchase price',
          errorText: _priceError,
          onChanged: (_) {
            setState(() {
              if (_priceError != null) _priceError = null;
            });
          },
          footer:
              _activeMonthly > 0
                  ? Text(
                    'Est. ${Money.fromRinggit(_activeMonthly).formatted}/mo across $_selectedTenure ${_selectedTenure == 1 ? 'month' : 'months'}',
                    textAlign: TextAlign.center,
                    style: text.bodySmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                  : null,
        ),
        const SizedBox(height: 16),
        FormSection(
          title: 'Plan',
          children: [
            Text('Repayment period', style: text.titleMedium),
            const SizedBox(height: 10),
            ChoicePills<int>(
              options: const {1: '1 mo', 3: '3 mo', 6: '6 mo', 12: '12 mo'},
              selected: _selectedTenure,
              onChanged: (months) {
                setState(() {
                  _selectedTenure = months;
                  if (_monthsAlreadyPaid >= months) _monthsAlreadyPaid = 0;
                  if (months == 1) _includeShopeeFee = false;
                });
              },
            ),
            AnimatedSize(
              duration:
                  reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child:
                  _selectedTenure > 1
                      ? Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: _includeShopeeFee,
                          activeColor: colors.primary,
                          title: Text(
                            'Shopee 1.5%/mo processing fee',
                            style: text.titleMedium?.copyWith(fontSize: 14),
                          ),
                          subtitle: Text(
                            'Standard Shopee BNPL instalment charge',
                            style: text.bodySmall?.copyWith(fontSize: 12),
                          ),
                          onChanged: (val) {
                            SoundFx.play(Sfx.select);
                            setState(() => _includeShopeeFee = val);
                          },
                        ),
                      )
                      : const SizedBox.shrink(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _customMonthlyController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Monthly amount (optional)',
                hintText:
                    _calculatedMonthly > 0
                        ? _calculatedMonthly.toStringAsFixed(2)
                        : 'Auto-calculated',
                prefixText: 'RM ',
                prefixIcon: Icon(
                  Icons.edit_note_rounded,
                  size: 20,
                  color: colors.accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FormSection(
          title: 'Billing',
          children: [
            DateField(
              label: 'Posted on',
              helper: 'Day SPayLater posted it (usually 1–2 days after delivery)',
              date: _postedDate,
              onChanged: (picked) {
                setState(() {
                  _postedDate = DateTime(picked.year, picked.month, picked.day);
                  _manualFirstDue = null;
                });
              },
            ),
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 14),
            Text('Shopee billing cycle', style: text.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in _shopeeCycles) _buildCycleTile(context, c),
                _buildCustomCycleTile(context),
              ],
            ),
            AnimatedSize(
              duration:
                  reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child:
                  _shopeeCycle == 4
                      ? Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: StepperField(
                          label: 'Custom due day',
                          subtitle: 'Day of each month (1–31)',
                          value: _manualDueDay,
                          min: 1,
                          max: 31,
                          onChanged: (day) {
                            setState(() {
                              _manualDueDay = day;
                              _dueDay = day;
                              _manualFirstDue = null;
                            });
                          },
                        ),
                      )
                      : const SizedBox.shrink(),
            ),
            const SizedBox(height: 14),
            GlassPanel(
              radius: 18,
              padding: const EdgeInsets.all(14),
              tint: colors.primary.withValues(
                alpha: colors.isDark ? 0.10 : 0.08,
              ),
              borderColor: colors.primary.withValues(alpha: 0.32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        'First payment',
                        style: text.bodySmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_isFirstDueOverridden)
                        TextButton(
                          onPressed: () {
                            SoundFx.play(Sfx.select);
                            setState(() => _manualFirstDue = null);
                          },
                          style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Reset to calculated',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  MonthStepper(
                    date: firstDue,
                    dueDay: _dueDay,
                    onChanged: (d) => setState(() => _manualFirstDue = d),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Doesn't match your Shopee app? Use the arrows.",
                    textAlign: TextAlign.center,
                    style: text.bodySmall?.copyWith(fontSize: 11.5),
                  ),
                ],
              ),
            ),
            if (previewDates.isNotEmpty) ...[
              const SizedBox(height: 14),
              SchedulePreview(
                dates: previewDates,
                totalCount: _remainingTenure,
              ),
            ],
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 12),
            StepperField(
              label: 'Months already paid',
              subtitle: '$_remainingTenure ${_remainingTenure == 1 ? 'month' : 'months'} remaining',
              value: _monthsAlreadyPaid,
              min: 0,
              max: (_selectedTenure - 1).clamp(0, 99),
              onChanged: (val) => setState(() => _monthsAlreadyPaid = val),
            ),
          ],
        ),
        const SizedBox(height: 16),
        dashboardAsync.maybeWhen(
          data: (dash) => _buildImpactCard(context, dash),
          orElse: () => const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildCycleTile(BuildContext context, _ShopeeCycle cycle) {
    final colors = AppColors.of(context);
    final isSelected = _shopeeCycle == cycle.index;
    return PressableScale(
      onTap: () {
        if (!isSelected) {
          SoundFx.play(Sfx.select);
          setState(() {
            _shopeeCycle = cycle.index;
            _dueDay = cycle.dueDay;
            _manualFirstDue = null;
          });
        }
      },
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration:
            MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color:
              isSelected
                  ? colors.primary.withValues(alpha: 0.16)
                  : colors.glassFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? colors.primary : colors.glassBorder,
            width: isSelected ? 1.4 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              cycle.billLabel,
              style: TextStyle(
                fontSize: 10.5,
                color: isSelected ? colors.primary : colors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              cycle.dueLabel,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomCycleTile(BuildContext context) {
    final colors = AppColors.of(context);
    final isSelected = _shopeeCycle == 4;
    return PressableScale(
      onTap: () {
        if (!isSelected) {
          SoundFx.play(Sfx.select);
          setState(() {
            _shopeeCycle = 4;
            _dueDay = _manualDueDay;
            _manualFirstDue = null;
          });
        }
      },
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration:
            MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color:
              isSelected
                  ? colors.accent.withValues(alpha: 0.18)
                  : colors.glassFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? colors.accent : colors.glassBorder,
            width: isSelected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.tune_rounded,
              size: 14,
              color: isSelected ? colors.accent : colors.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              'Custom',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? colors.accent : colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImpactCard(BuildContext context, DashboardState dash) {
    final colors = AppColors.of(context);
    final incomeSen = dash.netSalary.netSalary.sen;
    final monthlySen = Money.fromRinggit(_activeMonthly).sen;

    final currentSpayLaterMonthlySen = dash.activeCommitments
        .where(
          (c) =>
              c.type.toLowerCase() == 'spaylater' &&
              c.id != widget.existingItem?.id,
        )
        .fold<int>(0, (sum, c) => sum + c.monthlyPaymentSen);

    final newTotalSpayLaterSen = currentSpayLaterMonthlySen + monthlySen;
    final itemImpactRatio =
        incomeSen > 0 ? (monthlySen / incomeSen) * 100 : 0.0;
    final totalImpactRatio =
        incomeSen > 0 ? (newTotalSpayLaterSen / incomeSen) * 100 : 0.0;

    final (impactStatus, impactColor) =
        totalImpactRatio <= 10
            ? ('Low', colors.success)
            : totalImpactRatio <= 20
            ? ('Moderate', colors.warning)
            : ('High', colors.danger);

    return GlassPanel(
      radius: 20,
      padding: const EdgeInsets.all(16),
      tint: impactColor.withValues(alpha: colors.isDark ? 0.10 : 0.07),
      borderColor: impactColor.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'Monthly impact',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              AnimatedSwitcher(
                duration:
                    MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                child: Container(
                  key: ValueKey(impactStatus),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: impactColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    impactStatus,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: impactColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LedgerRow('Monthly payment', Money(monthlySen).formatted),
          const Divider(),
          LedgerRow('Total with fees', Money.fromRinggit(_totalCost).formatted),
          const SizedBox(height: 6),
          Text(
            'Uses ${itemImpactRatio.toStringAsFixed(1)}% of income. Total SPayLater: ${totalImpactRatio.toStringAsFixed(1)}% (${Money(newTotalSpayLaterSen).formatted}/mo).',
            style: TextStyle(fontSize: 12, height: 1.35, color: impactColor),
          ),
        ],
      ),
    );
  }
}
