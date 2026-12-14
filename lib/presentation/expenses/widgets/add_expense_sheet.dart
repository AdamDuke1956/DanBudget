import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/ledger.dart';
import '../../../data/models/expense_with_category.dart';
import '../../../data/providers/database_providers.dart';
import '../../../data/providers/tax_provider.dart';
import '../../../domain/engine/lhdn_tax_engine.dart';

class AddExpenseSheet extends ConsumerStatefulWidget {
  final ExpenseWithCategory? existingExpense;

  const AddExpenseSheet({super.key, this.existingExpense});

  bool get isEditing => existingExpense != null;

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AddExpenseSheet(),
    );
  }

  static Future<void> edit(BuildContext context, ExpenseWithCategory item) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AddExpenseSheet(existingExpense: item),
    );
  }

  @override
  ConsumerState<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends ConsumerState<AddExpenseSheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  String _selectedCategoryId = 'food';
  int? _selectedAccountId;
  DateTime _selectedDate = DateTime.now();
  bool _autoClaimTaxRelief = true;

  static const _quickAmounts = [5, 10, 15, 25, 50, 100];

  @override
  void initState() {
    super.initState();
    if (widget.existingExpense != null) {
      final exp = widget.existingExpense!.expense;
      _amountController.text = (exp.amountSen / 100).toStringAsFixed(2);
      _noteController.text = exp.note ?? '';
      _selectedCategoryId = exp.categoryId;
      _selectedAccountId = exp.accountId;
      _selectedDate = exp.date;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _onQuickAmountTap(int ringgit) {
    final currentSen = Money.tryParse(_amountController.text)?.sen ?? 0;
    final newRinggit = (currentSen / 100) + ringgit;
    setState(() {
      _amountController.text = newRinggit.toStringAsFixed(
        newRinggit.truncateToDouble() == newRinggit ? 0 : 2,
      );
    });
  }

  bool _saving = false;
  String? _error;

  Future<void> _saveExpense() async {
    if (_saving) return;
    final amount = Money.tryParse(_amountController.text);
    if (amount == null || amount.sen <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    final note = _noteController.text.trim();
    final repo = ref.read(expenseRepositoryProvider);
    final taxRepo = ref.read(taxRepositoryProvider);
    final claim =
        _autoClaimTaxRelief &&
        note.isNotEmpty &&
        ref.read(userProfileStreamProvider).value?.employmentType != 'intern';
    setState(() {
      _saving = true;
      _error = null;
    });
    var message =
        widget.isEditing ? 'Changes saved' : 'Logged ${amount.formatted}';
    try {
      if (widget.isEditing) {
        final updated = await repo.updateExpense(
          id: widget.existingExpense!.expense.id,
          amountSen: amount.sen,
          categoryId: _selectedCategoryId,
          date: _selectedDate,
          note: note.isEmpty ? null : note,
          accountId: _selectedAccountId,
        );
        if (!updated) throw StateError('Expense missing');
      } else {
        final id = await repo.addExpense(
          amountSen: amount.sen,
          categoryId: _selectedCategoryId,
          date: _selectedDate,
          note: note.isEmpty ? null : note,
          accountId: _selectedAccountId,
        );
        if (claim) {
          try {
            final match = LhdnTaxEngine.classifyTransaction(description: note);
            if (match.bucket != null && !match.isExcludedWarn) {
              await taxRepo.addReceiptClaim(
                assessmentYear: _selectedDate.year,
                expenseId: id,
                title: note,
                amountSen: amount.sen,
                bucket: match.bucket!,
                subBucketId: match.subBucketId,
                claimedDate: _selectedDate,
                isAutoClassified: true,
              );
            }
          } catch (_) {
            message =
                'Expense saved. Add the receipt separately in Income tax.';
          }
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Couldn’t save this expense. Try again.';
        });
      }
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    Navigator.pop(context);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final start = now.subtract(const Duration(days: 365));
    final end = now.add(const Duration(days: 7));
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: _selectedDate.isBefore(start) ? _selectedDate : start,
      lastDate: _selectedDate.isAfter(end) ? _selectedDate : end,
    );
    if (mounted && picked != null) setState(() => _selectedDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesStreamProvider);
    final accountsAsync = ref.watch(accountsStreamProvider);
    final accounts = accountsAsync.value ?? [];
    if (!widget.isEditing &&
        _selectedAccountId == null &&
        accounts.isNotEmpty) {
      _selectedAccountId =
          accounts
              .firstWhere((a) => a.isDefault, orElse: () => accounts.first)
              .id;
    }
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final colors = AppColors.of(context);
    return PopScope(
      canPop: !_saving,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: inset),
          child: AbsorbPointer(
            absorbing: _saving,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LedgerHeading(
                    widget.isEditing ? 'Edit expense' : 'Log expense',
                    action: IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                  TextField(
                    controller: _amountController,
                    autofocus: true,
                    onChanged: (_) => setState(() => _error = null),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: Theme.of(context).textTheme.headlineSmall,
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      prefixText: 'RM ',
                      hintText: '0.00',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final value in _quickAmounts)
                        TextButton(
                          onPressed: () => _onQuickAmountTap(value),
                          child: Text('+$value'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  categories.when(
                    loading: () => const LinearProgressIndicator(),
                    error:
                        (_, __) => TextButton(
                          onPressed:
                              () => ref.invalidate(categoriesStreamProvider),
                          child: const Text('Reload categories'),
                        ),
                    data:
                        (list) => DropdownButtonFormField<String>(
                          value:
                              list.any((c) => c.id == _selectedCategoryId)
                                  ? _selectedCategoryId
                                  : null,
                          isExpanded: true,
                          itemHeight: null,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                          ),
                          items: [
                            for (final cat in list)
                              DropdownMenuItem(
                                value: cat.id,
                                child: Text('${cat.icon}  ${cat.name}'),
                              ),
                          ],
                          onChanged:
                              (id) => setState(
                                () =>
                                    _selectedCategoryId =
                                        id ?? _selectedCategoryId,
                              ),
                        ),
                  ),
                  if (accounts.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      value:
                          accounts.any((a) => a.id == _selectedAccountId)
                              ? _selectedAccountId
                              : null,
                      isExpanded: true,
                      itemHeight: null,
                      decoration: const InputDecoration(labelText: 'Paid from'),
                      items: [
                        if (widget.isEditing &&
                            widget.existingExpense!.expense.accountId == null)
                          const DropdownMenuItem<int>(
                            value: null,
                            child: Text('No linked account'),
                          ),
                        for (final account in accounts)
                          DropdownMenuItem(
                            value: account.id,
                            child: Text('${account.icon}  ${account.name}'),
                          ),
                      ],
                      onChanged:
                          (id) => setState(() => _selectedAccountId = id),
                    ),
                  ],
                  if (accountsAsync.hasError)
                    TextButton(
                      onPressed: () => ref.invalidate(accountsStreamProvider),
                      child: const Text('Reload accounts'),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(
                        DateFormat('d MMM yyyy').format(_selectedDate),
                      ),
                    ),
                  ),
                  TextField(
                    controller: _noteController,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      hintText: 'Lunch, toll or groceries',
                    ),
                  ),
                  _buildLhdnTaxPreviewBanner(),
                  if (_error != null)
                    Text(_error!, style: TextStyle(color: colors.danger)),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed:
                        _saving ||
                                !categories.hasValue ||
                                !accountsAsync.hasValue
                            ? null
                            : _saveExpense,
                    child: Text(
                      _saving
                          ? 'Saving…'
                          : widget.isEditing
                          ? 'Save changes'
                          : 'Save expense',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLhdnTaxPreviewBanner() {
    if (ref.watch(userProfileStreamProvider).value?.employmentType ==
        'intern') {
      return const SizedBox.shrink();
    }

    final note = _noteController.text.trim();
    if (note.isEmpty) return const SizedBox.shrink();

    final cls = LhdnTaxEngine.classifyTransaction(description: note);
    if (cls.bucket == null && !cls.isZakatRebate && !cls.isExcludedWarn) {
      return const SizedBox.shrink();
    }

    final amount = Money.tryParse(_amountController.text);
    final data = ref.watch(taxDashboardProvider).value;
    final impact =
        amount != null &&
                amount.sen > 0 &&
                data != null &&
                data.assessmentYear == _selectedDate.year
            ? LhdnTaxEngine.simulateExpenseImpact(
              currentInput: data.taxInput,
              description: note,
              amount: amount,
            )
            : null;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            cls.isExcludedWarn
                ? AppColors.danger.withValues(alpha: 0.12)
                : AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              cls.isExcludedWarn
                  ? AppColors.danger.withValues(alpha: 0.45)
                  : AppColors.primary.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                cls.isExcludedWarn
                    ? Icons.warning_amber_rounded
                    : Icons.account_balance_rounded,
                size: 16,
                color:
                    cls.isExcludedWarn ? AppColors.danger : AppColors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  cls.isExcludedWarn
                      ? 'Excluded from tax relief'
                      : 'Tax relief · ${cls.subBucketTitle ?? cls.bucket?.shortTitle ?? "Zakat Rebate"}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (impact != null) ...[
            Text(
              impact.capStatusSummary,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.success,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              impact.marginalImpactStatement,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.35,
              ),
            ),
          ],
          if (!widget.isEditing && cls.bucket != null && !cls.isExcludedWarn)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primary,
              value: _autoClaimTaxRelief,
              onChanged: (v) => setState(() => _autoClaimTaxRelief = v ?? true),
              title: Text(
                'Include in tax relief',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
