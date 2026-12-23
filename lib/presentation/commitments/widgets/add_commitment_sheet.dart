import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/commitment_labels.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/local/app_database.dart';
import '../../../data/models/cycle_budget.dart';
import '../../../data/providers/database_providers.dart';
import '../../../domain/engine/pay_cycle.dart';
import 'add_spaylater_sheet.dart';

class AddCommitmentSheet extends ConsumerStatefulWidget {
  final CommitmentsTableData? existingCommitment;

  const AddCommitmentSheet({super.key, this.existingCommitment});

  bool get isEditing => existingCommitment != null;

  static Future<void> show(BuildContext context) {
    return showGlassSheet(context, builder: (_) => const AddCommitmentSheet());
  }

  static Future<void> edit(
    BuildContext context,
    CommitmentsTableData commitment,
  ) {
    return showGlassSheet(
      context,
      builder: (_) => AddCommitmentSheet(existingCommitment: commitment),
    );
  }

  @override
  ConsumerState<AddCommitmentSheet> createState() => _AddCommitmentSheetState();
}

class _AddCommitmentSheetState extends ConsumerState<AddCommitmentSheet> {
  final _titleController = TextEditingController();
  final _totalAmountController = TextEditingController();
  final _remainingAmountController = TextEditingController();
  final _monthlyPaymentController = TextEditingController();

  String _selectedType = 'other';
  int _tenureMonths = 12;
  int _remainingTenureMonths = 12;
  int _dueDay = 10;
  bool _startsLater = false;
  late DateTime _firstDueDate;

  String? _titleError;
  String? _monthlyError;

  static const _commitmentTypes = [
    ('bill', 'Recurring bill'),
    ('other', 'Other loan'),
    ('spaylater', 'SPayLater'),
    ('ptptn', 'PTPTN'),
    ('mara', 'MARA'),
    ('car_loan', 'Car Loan'),
    ('sloan', 'SLoan'),
    ('credit_card', 'Credit Card'),
    ('personal_loan', 'Personal'),
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _firstDueDate = PayCycle.dayInMonth(now.year, now.month + 1, _dueDay);

    if (widget.existingCommitment != null) {
      final c = widget.existingCommitment!;
      _titleController.text = CommitmentLabels.display(c);
      _selectedType = c.type;
      _totalAmountController.text = (c.totalAmountSen / 100).toStringAsFixed(2);
      _remainingAmountController.text = (c.remainingAmountSen / 100)
          .toStringAsFixed(2);
      _monthlyPaymentController.text = (c.monthlyPaymentSen / 100)
          .toStringAsFixed(2);
      _tenureMonths = c.totalTenureMonths.clamp(1, 360);
      _remainingTenureMonths = c.remainingTenureMonths.clamp(1, 360);
      _dueDay = c.dueDayOfMonth.clamp(1, 31);
      if (c.firstDueDate != null) {
        _startsLater = true;
        final l = c.firstDueDate!.toLocal();
        _firstDueDate = PayCycle.dayInMonth(l.year, l.month, _dueDay);
      } else {
        _firstDueDate = PayCycle.dayInMonth(now.year, now.month + 1, _dueDay);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _totalAmountController.dispose();
    _remainingAmountController.dispose();
    _monthlyPaymentController.dispose();
    super.dispose();
  }

  bool _validate() {
    final title = _titleController.text.trim();
    final monthly = Money.tryParse(_monthlyPaymentController.text);
    setState(() {
      _titleError = title.isEmpty ? 'Enter a commitment name' : null;
      _monthlyError =
          monthly == null || monthly.sen <= 0
              ? 'Enter a valid monthly amount'
              : null;
    });
    return _titleError == null && _monthlyError == null;
  }

  Future<void> _saveCommitment() async {
    final title = _titleController.text.trim();
    final monthlyMoney = Money.tryParse(_monthlyPaymentController.text)!;
    final totalMoney = Money.tryParse(_totalAmountController.text);
    final remainingMoney = Money.tryParse(_remainingAmountController.text);

    final bill = _selectedType == 'bill';
    final monthlySen = monthlyMoney.sen;
    final totalSen =
        (totalMoney != null && totalMoney.sen > 0)
            ? totalMoney.sen
            : monthlySen * _tenureMonths;

    final remainingSen =
        (remainingMoney != null && remainingMoney.sen >= 0)
            ? remainingMoney.sen
            : (widget.isEditing
                ? widget.existingCommitment!.remainingAmountSen
                : totalSen);

    final firstDueToSave =
        _startsLater
            ? PayCycle.dayInMonth(
              _firstDueDate.year,
              _firstDueDate.month,
              _dueDay,
            )
            : null;

    if (widget.isEditing && bill && widget.existingCommitment!.type != 'bill') {
      final accepted = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              scrollable: true,
              title: const Text('Convert to a recurring bill?'),
              content: const Text(
                'Remove the loan balance and term from debt totals. Keep past payments and reserve this cost each cycle.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Convert'),
                ),
              ],
            ),
      );
      if (!mounted || accepted != true) return;
    }

    if (widget.isEditing) {
      await ref
          .read(commitmentRepositoryProvider)
          .updateCommitment(
            id: widget.existingCommitment!.id,
            title: title,
            type: _selectedType,
            totalAmountSen: bill ? 0 : totalSen,
            monthlyPaymentSen: monthlySen,
            remainingAmountSen: bill ? 0 : remainingSen,
            totalTenureMonths: _tenureMonths,
            remainingTenureMonths: _remainingTenureMonths,
            dueDayOfMonth: _dueDay,
            firstDueDate: firstDueToSave,
            isActive: bill || (remainingSen > 0 && _remainingTenureMonths > 0),
          );
    } else {
      await ref
          .read(commitmentRepositoryProvider)
          .addCommitment(
            title: title,
            type: _selectedType,
            totalAmountSen: bill ? 0 : totalSen,
            monthlyPaymentSen: monthlySen,
            remainingAmountSen: bill ? 0 : totalSen,
            totalTenureMonths: _tenureMonths,
            remainingTenureMonths: _tenureMonths,
            dueDayOfMonth: _dueDay,
            firstDueDate: firstDueToSave,
          );
    }

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isEditing
                ? 'Updated $title (${monthlyMoney.formatted}/mo)'
                : 'Added $title (${monthlyMoney.formatted}/mo)',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bill = _selectedType == 'bill';
    final now = DateTime.now();
    final previewStart =
        _startsLater
            ? PayCycle.dayInMonth(
              _firstDueDate.year,
              _firstDueDate.month,
              _dueDay,
            )
            : CommitmentSchedule.firstSpayLaterDue(
              DateTime(now.year, now.month, now.day).subtract(
                const Duration(days: 1),
              ),
              _dueDay,
            );
    final previewDates = CommitmentSchedule.schedule(
      previewStart,
      _dueDay,
      3,
    );

    return GlassSheetScaffold(
      title:
          widget.isEditing
              ? 'Edit commitment'
              : 'Add commitment',
      subtitle: 'Loans, bills, and fixed monthly obligations',
      leadingIcon: AppIcons.getCommitmentIcon(_selectedType),
      bottom: SaveButton(
        label: widget.isEditing ? 'Save changes' : 'Save commitment',
        onValidate: _validate,
        onPressed: _saveCommitment,
      ),
      children: [
        FormSection(
          title: 'Type',
          padding: const EdgeInsets.all(12),
          children: [
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _commitmentTypes.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.25,
              ),
              itemBuilder: (context, index) {
                final (typeKey, label) = _commitmentTypes[index];
                final isSelected = typeKey == _selectedType;
                return PressableScale(
                  onTap: () {
                    if (!isSelected) {
                      SoundFx.play(Sfx.select);
                      setState(() {
                        _selectedType = typeKey;
                        if (_titleController.text.isEmpty) {
                          _titleController.text = label;
                        }
                      });
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration:
                        reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color:
                          isSelected
                              ? colors.primary.withValues(alpha: 0.16)
                              : colors.glassFill,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected ? colors.primary : colors.glassBorder,
                        width: isSelected ? 1.4 : 1.0,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          AppIcons.getCommitmentIcon(typeKey),
                          size: 20,
                          color:
                              isSelected
                                  ? colors.primary
                                  : colors.textSecondary,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color:
                                isSelected
                                    ? colors.primary
                                    : colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        AnimatedSize(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child:
              _selectedType == 'spaylater'
                  ? Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: GlassPanel(
                      radius: 18,
                      padding: const EdgeInsets.all(14),
                      tint: colors.warning.withValues(alpha: 0.12),
                      borderColor: colors.warning.withValues(alpha: 0.35),
                      child: Row(
                        children: [
                          Icon(
                            Icons.tips_and_updates_outlined,
                            size: 20,
                            color: colors.warning,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Use SPayLater tracker',
                                  style: text.titleMedium?.copyWith(
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Handles statement cutoffs, first payment dates, and Shopee fees automatically.',
                                  style: text.bodySmall?.copyWith(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              AddSpayLaterSheet.show(context);
                            },
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(64, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                            child: const Text('Open'),
                          ),
                        ],
                      ),
                    ),
                  )
                  : const SizedBox.shrink(),
        ),
        const SizedBox(height: 16),
        AmountHeroField(
          controller: _monthlyPaymentController,
          label: bill ? 'Monthly bill amount' : 'Monthly instalment',
          errorText: _monthlyError,
          onChanged: (_) {
            if (_monthlyError != null) setState(() => _monthlyError = null);
          },
        ),
        const SizedBox(height: 16),
        FormSection(
          title: 'Details',
          children: [
            TextField(
              controller: _titleController,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) {
                if (_titleError != null) setState(() => _titleError = null);
              },
              decoration: InputDecoration(
                labelText: 'Commitment name',
                hintText: 'e.g. Myvi Hire Purchase, PTPTN, Wi-Fi Bill',
                errorText: _titleError,
                prefixIcon: Icon(
                  Icons.label_outline_rounded,
                  size: 20,
                  color: colors.primary,
                ),
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          child:
              bill
                  ? const SizedBox.shrink()
                  : Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: FormSection(
                      title: 'Loan details',
                      children: [
                        TextField(
                          controller: _totalAmountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Original principal (optional)',
                            hintText: 'e.g. 3000.00',
                            prefixText: 'RM ',
                            prefixIcon: Icon(
                              Icons.account_balance_rounded,
                              size: 20,
                              color: colors.accent,
                            ),
                          ),
                        ),
                        if (widget.isEditing) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _remainingAmountController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Current remaining balance',
                              hintText: 'e.g. 1500.00',
                              prefixText: 'RM ',
                              prefixIcon: Icon(
                                Icons.price_change_outlined,
                                size: 20,
                                color: colors.accent,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        StepperField(
                          label: 'Total tenure',
                          subtitle: 'Months',
                          value: _tenureMonths,
                          min: 1,
                          max: 360,
                          valueLabel: (v) => '${v}m',
                          onChanged: (v) {
                            setState(() {
                              _tenureMonths = v;
                              if (!widget.isEditing ||
                                  _remainingTenureMonths > v) {
                                _remainingTenureMonths = v;
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 10),
                        ChoicePills<int>(
                          options: const {
                            6: '6m',
                            12: '12m',
                            24: '24m',
                            36: '36m',
                            60: '60m',
                            84: '84m',
                          },
                          selected: _tenureMonths,
                          wrap: false,
                          onChanged: (v) {
                            setState(() {
                              _tenureMonths = v;
                              if (!widget.isEditing ||
                                  _remainingTenureMonths > v) {
                                _remainingTenureMonths = v;
                              }
                            });
                          },
                        ),
                        if (widget.isEditing) ...[
                          const SizedBox(height: 14),
                          const Divider(),
                          const SizedBox(height: 12),
                          StepperField(
                            label: 'Months left',
                            value: _remainingTenureMonths,
                            min: 1,
                            max: _tenureMonths.clamp(1, 360),
                            valueLabel: (v) => '${v}m',
                            onChanged:
                                (v) =>
                                    setState(() => _remainingTenureMonths = v),
                          ),
                        ],
                      ],
                    ),
                  ),
        ),
        const SizedBox(height: 16),
        FormSection(
          title: 'Schedule',
          children: [
            StepperField(
              label: 'Due day of month',
              subtitle: 'Clamps cleanly on shorter months',
              value: _dueDay,
              min: 1,
              max: 31,
              onChanged: (day) {
                setState(() {
                  _dueDay = day;
                  _firstDueDate = PayCycle.dayInMonth(
                    _firstDueDate.year,
                    _firstDueDate.month,
                    day,
                  );
                });
              },
            ),
            const SizedBox(height: 12),
            const Divider(),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _startsLater,
              activeColor: colors.primary,
              title: Text(
                'Starts later than this cycle',
                style: text.titleMedium?.copyWith(fontSize: 14),
              ),
              subtitle: Text(
                'Pick the exact first payment month',
                style: text.bodySmall?.copyWith(fontSize: 12),
              ),
              onChanged: (val) {
                SoundFx.play(Sfx.select);
                setState(() => _startsLater = val);
              },
            ),
            AnimatedSize(
              duration:
                  reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child:
                  _startsLater
                      ? Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 10),
                        child: GlassPanel(
                          radius: 16,
                          padding: const EdgeInsets.all(12),
                          tint: colors.primary.withValues(alpha: 0.08),
                          borderColor: colors.primary.withValues(alpha: 0.25),
                          child: MonthStepper(
                            date: _firstDueDate,
                            dueDay: _dueDay,
                            onChanged: (d) => setState(() => _firstDueDate = d),
                          ),
                        ),
                      )
                      : const SizedBox.shrink(),
            ),
            const SizedBox(height: 8),
            Text(
              'Upcoming payments',
              style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            SchedulePreview(
              dates: previewDates,
              totalCount: bill ? 3 : _remainingTenureMonths,
            ),
          ],
        ),
      ],
    );
  }
}
