import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../data/models/cycle_budget.dart';
import '../../../core/widgets/save_button.dart';
import '../../../core/widgets/ledger.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../data/local/app_database.dart';
import '../../../data/providers/dashboard_provider.dart';
import '../../../data/providers/database_providers.dart';

class AddSpayLaterSheet extends ConsumerStatefulWidget {
  final CommitmentsTableData? existingItem;

  const AddSpayLaterSheet({super.key, this.existingItem});

  bool get isEditing => existingItem != null;

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddSpayLaterSheet(),
    );
  }

  static Future<void> edit(BuildContext context, CommitmentsTableData item) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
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

  int _selectedTenure = 3; // 1, 3, 6, 12
  int _monthsAlreadyPaid = 0;
  bool _includeShopeeFee = true;
  int _dueDay = 10; // Shopee default cycle 1
  int _shopeeCycle =
      0; // 0: 1st->10th, 1: 11th->20th, 2: 21st->1st, 3: 25th->5th, 4: manual
  int _manualDueDay = 10;
  final _manualDueDayController = TextEditingController(text: '10');
  String _selectedCategoryTag = '🎧 Tech';

  static const _categoryTags = [
    '🎧 Tech',
    '👟 Fashion',
    '🧴 Self-Care',
    '🏠 Home',
    '🎒 Study',
    '📦 Other',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.existingItem != null) {
      final item = widget.existingItem!;
      String rawName = item.title;
      for (final tag in _categoryTags) {
        if (item.title.startsWith(tag)) {
          _selectedCategoryTag = tag;
          rawName = item.title.substring(tag.length).trim();
          break;
        }
      }
      _nameController.text = rawName;
      _priceController.text = (item.totalAmountSen / 100).toStringAsFixed(2);
      _customMonthlyController.text = (item.monthlyPaymentSen / 100)
          .toStringAsFixed(2);
      _selectedTenure = item.totalTenureMonths;
      _monthsAlreadyPaid = (item.totalTenureMonths - item.remainingTenureMonths)
          .clamp(0, 999);
      _includeShopeeFee = item.interestRateAnnual > 0;
      _dueDay = item.dueDayOfMonth;
      _manualDueDay = item.dueDayOfMonth;
      _manualDueDayController.text = item.dueDayOfMonth.toString();
      if (_dueDay == 10) {
        _shopeeCycle = 0;
      } else if (_dueDay == 20) {
        _shopeeCycle = 1;
      } else if (_dueDay == 1) {
        _shopeeCycle = 2;
      } else if (_dueDay == 5) {
        _shopeeCycle = 3;
      } else {
        _shopeeCycle = 4;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _customMonthlyController.dispose();
    _manualDueDayController.dispose();
    super.dispose();
  }

  double get _purchasePrice {
    return Money.tryParse(_priceController.text)?.ringgit ?? 0.0;
  }

  double get _calculatedMonthly {
    if (_purchasePrice <= 0) return 0.0;
    if (_selectedTenure == 1) {
      return _purchasePrice;
    }
    // Shopee charges ~1.5% per month for installment plans
    final feeMultiplier =
        _includeShopeeFee ? (1 + (0.015 * _selectedTenure)) : 1.0;
    final totalWithFee = _purchasePrice * feeMultiplier;
    return totalWithFee / _selectedTenure;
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

  double get _remainingCost {
    return _activeMonthly * _remainingTenure;
  }

  Future<void> _saveSpayLaterItem() async {
    final rawName = _nameController.text.trim();
    if (rawName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the item name')),
      );
      return;
    }

    if (_purchasePrice <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid purchase price')),
      );
      return;
    }

    final formattedTitle = '$_selectedCategoryTag $rawName';
    final totalSen = Money.fromRinggit(_totalCost).sen;
    final monthlySen = Money.fromRinggit(_activeMonthly).sen;
    final remainingSen = Money.fromRinggit(_remainingCost).sen;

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
            interestRateAnnual: _includeShopeeFee ? 0.18 : 0.0, // 1.5% x 12
            totalTenureMonths: _selectedTenure,
            remainingTenureMonths: _remainingTenure,
            dueDayOfMonth: _dueDay,
          );
    }

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surfaceHigh,
          content: Text(
            widget.isEditing
                ? 'Updated $rawName (RM ${_activeMonthly.toStringAsFixed(2)}/mo, $_remainingTenure months left)'
                : 'Added $rawName (RM ${_activeMonthly.toStringAsFixed(2)}/mo, $_remainingTenure months left)',
            style: TextStyle(color: AppColors.textPrimary),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final dashboardAsync = ref.watch(dashboardStateProvider);
    final firstDue = CommitmentSchedule.firstSpayLaterDue(
      widget.existingItem?.createdAt ?? DateTime.now(),
      _dueDay,
    );

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: 24 + bottomInset,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.outline,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),
            LedgerHeading(
              widget.isEditing
                  ? 'Edit SPayLater purchase'
                  : 'Add SPayLater purchase',
            ),
            Text('Category', style: Theme.of(context).textTheme.titleMedium),
            SizedBox(
              height: 24 + MediaQuery.textScalerOf(context).scale(24),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categoryTags.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final tag = _categoryTags[i];
                  final isSelected = tag == _selectedCategoryTag;
                  return ChoiceChip(
                    avatar: Icon(
                      AppIcons.getSpayLaterTagIcon(tag),
                      size: 14,
                      color:
                          isSelected
                              ? AppColors.accent
                              : AppColors.textSecondary,
                    ),
                    label: Text(
                      tag.substring(tag.indexOf(' ') + 1),
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: isSelected,
                    selectedColor: AppColors.accent.withValues(alpha: 0.25),
                    backgroundColor: AppColors.surfaceHigh,
                    labelStyle: TextStyle(
                      color:
                          isSelected
                              ? AppColors.accent
                              : AppColors.textSecondary,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    side: BorderSide(
                      color: isSelected ? AppColors.accent : AppColors.outline,
                    ),
                    onSelected: (_) {
                      setState(() => _selectedCategoryTag = tag);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              style: TextStyle(color: AppColors.textPrimary),
              decoration: _inputDecoration(
                hint: 'e.g. Mechanical Keyboard, Sneakers, Earbuds',
                label: 'Item name',
                icon: Icons.shopping_cart_outlined,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: TextStyle(color: AppColors.textPrimary),
              onChanged: (_) => setState(() {}),
              decoration: _inputDecoration(
                hint: 'e.g. 180.00',
                label: 'Total Purchase Price (RM)',
                icon: Icons.attach_money_rounded,
                prefixText: 'RM ',
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Repayment period',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            LedgerFilters<int>(
              options: const {1: '1 mo', 3: '3 mo', 6: '6 mo', 12: '12 mo'},
              selected: _selectedTenure,
              onChanged:
                  (months) => setState(() {
                    _selectedTenure = months;
                    if (_monthsAlreadyPaid >= months) _monthsAlreadyPaid = 0;
                    if (months == 1) _includeShopeeFee = false;
                  }),
            ),
            const SizedBox(height: 12),
            if (_selectedTenure > 1)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Shopee 1.5%/mo processing fee',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Standard Shopee BNPL installment charge',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: _includeShopeeFee,
                      activeColor: AppColors.accent,
                      onChanged: (val) {
                        setState(() => _includeShopeeFee = val);
                      },
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.outline),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Payment Progress',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_monthsAlreadyPaid paid · $_remainingTenure months left',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline, size: 20),
                    color:
                        _monthsAlreadyPaid > 0
                            ? AppColors.textPrimary
                            : AppColors.textSecondary.withValues(alpha: 0.4),
                    onPressed:
                        _monthsAlreadyPaid > 0
                            ? () => setState(() => _monthsAlreadyPaid--)
                            : null,
                  ),
                  Text(
                    '$_monthsAlreadyPaid',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline, size: 20),
                    color:
                        _monthsAlreadyPaid < (_selectedTenure - 1)
                            ? AppColors.textPrimary
                            : AppColors.textSecondary.withValues(alpha: 0.4),
                    onPressed:
                        _monthsAlreadyPaid < (_selectedTenure - 1)
                            ? () => setState(() => _monthsAlreadyPaid++)
                            : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Shopee billing cycle',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'First due · ${DateFormat('d MMM yyyy').format(firstDue)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildShopeeCycleChip(0, 'Bill 1st', 'Due 10th', 10),
                      _buildShopeeCycleChip(1, 'Bill 11th', 'Due 20th', 20),
                      _buildShopeeCycleChip(2, 'Bill 21st', 'Due 1st', 1),
                      _buildShopeeCycleChip(3, 'Bill 25th', 'Due 5th', 5),
                      ChoiceChip(
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 12,
                              color:
                                  _shopeeCycle == 4
                                      ? AppColors.accent
                                      : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            const Text('Custom'),
                          ],
                        ),
                        selected: _shopeeCycle == 4,
                        selectedColor: AppColors.accent.withValues(alpha: 0.25),
                        backgroundColor: AppColors.surface,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color:
                              _shopeeCycle == 4
                                  ? AppColors.accent
                                  : AppColors.textSecondary,
                          fontWeight:
                              _shopeeCycle == 4
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                        ),
                        side: BorderSide(
                          color:
                              _shopeeCycle == 4
                                  ? AppColors.accent
                                  : AppColors.outline,
                        ),
                        onSelected:
                            (_) => setState(() {
                              _shopeeCycle = 4;
                              _dueDay = _manualDueDay;
                            }),
                      ),
                    ],
                  ),
                  if (_shopeeCycle == 4) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _manualDueDayController,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Due day (1–31)',
                        labelStyle: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                        hintText: 'e.g. 15',
                        filled: true,
                        fillColor: AppColors.surface,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onChanged: (val) {
                        final parsed = int.tryParse(val.trim());
                        if (parsed != null && parsed >= 1 && parsed <= 31) {
                          setState(() {
                            _manualDueDay = parsed;
                            _dueDay = parsed;
                          });
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _customMonthlyController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: TextStyle(color: AppColors.textPrimary),
              onChanged: (_) => setState(() {}),
              decoration: _inputDecoration(
                hint:
                    _calculatedMonthly > 0
                        ? _calculatedMonthly.toStringAsFixed(2)
                        : 'e.g. 52.25',
                label: 'Monthly amount (optional)',
                icon: Icons.edit_note_rounded,
                prefixText: 'RM ',
              ),
            ),
            const SizedBox(height: 16),
            dashboardAsync.maybeWhen(
              data: (dash) {
                final netIncome = dash.netSalary.netSalary;
                final incomeSen = netIncome.sen;
                final monthlyRinggit = _activeMonthly;
                final monthlySen = Money.fromRinggit(monthlyRinggit).sen;

                // Existing active SPayLater monthly commitments
                final currentSpayLaterMonthlySen = dash.activeCommitments
                    .where(
                      (c) =>
                          c.type.toLowerCase() == 'spaylater' &&
                          c.id != widget.existingItem?.id,
                    )
                    .fold<int>(0, (sum, c) => sum + c.monthlyPaymentSen);

                final newTotalSpayLaterSen =
                    currentSpayLaterMonthlySen + monthlySen;
                final itemImpactRatio =
                    incomeSen > 0 ? (monthlySen / incomeSen) * 100 : 0.0;
                final totalImpactRatio =
                    incomeSen > 0
                        ? (newTotalSpayLaterSen / incomeSen) * 100
                        : 0.0;

                Color impactColor;
                String impactStatus;
                if (totalImpactRatio <= 10) {
                  impactColor = AppColors.success;
                  impactStatus = 'Low';
                } else if (totalImpactRatio <= 20) {
                  impactColor = AppColors.warning;
                  impactStatus = 'Moderate';
                } else {
                  impactColor = AppColors.danger;
                  impactStatus = 'High';
                }

                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: impactColor.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: impactColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Monthly impact · $impactStatus',
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(color: impactColor),
                      ),
                      LedgerRow('Monthly payment', Money(monthlySen).formatted),
                      const Divider(),
                      LedgerRow(
                        'Total with fees',
                        Money.fromRinggit(_totalCost).formatted,
                      ),
                      Text(
                        'Uses ${itemImpactRatio.toStringAsFixed(1)}% of income. Total SPayLater: ${totalImpactRatio.toStringAsFixed(1)}% (${Money(newTotalSpayLaterSen).formatted}/mo).',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: impactColor,
                        ),
                      ),
                    ],
                  ),
                );
              },
              orElse: () => const SizedBox.shrink(),
            ),
            const SizedBox(height: 20),
            SaveButton(
              label:
                  widget.isEditing ? 'Save changes' : 'Add SPayLater purchase',
              onPressed: _saveSpayLaterItem,
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required String label,
    required IconData icon,
    String? prefixText,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 13),
      hintText: hint,
      hintStyle: TextStyle(color: AppColors.textSecondary, fontSize: 13),
      prefixText: prefixText,
      prefixStyle: TextStyle(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.bold,
      ),
      prefixIcon: Icon(icon, color: AppColors.accent, size: 20),
      filled: true,
      fillColor: AppColors.surfaceHigh,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.accent, width: 2),
      ),
    );
  }

  Widget _buildShopeeCycleChip(
    int cycleIndex,
    String billLabel,
    String dueLabel,
    int targetDueDay,
  ) {
    final isSelected = _shopeeCycle == cycleIndex;
    return ChoiceChip(
      label: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            billLabel,
            style: TextStyle(
              fontSize: 10,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
          Text(
            dueLabel,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
      selected: isSelected,
      selectedColor: AppColors.primary.withValues(alpha: 0.25),
      backgroundColor: AppColors.surface,
      side: BorderSide(
        color: isSelected ? AppColors.primary : AppColors.outline,
        width: isSelected ? 1.5 : 1.0,
      ),
      onSelected: (_) {
        setState(() {
          _shopeeCycle = cycleIndex;
          _dueDay = targetDueDay;
        });
      },
    );
  }
}
