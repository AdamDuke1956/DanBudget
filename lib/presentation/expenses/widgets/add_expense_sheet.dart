import 'payment_review.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/currency_converter.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/transaction_chips.dart';
import '../../../data/models/expense_with_category.dart';
import '../../../data/providers/automation_providers.dart';
import '../../../data/providers/database_providers.dart';
import '../../../data/providers/tax_provider.dart';
import '../../../data/repositories/pending_transaction_repository.dart';
import '../../../data/services/exchange_rate_service.dart';
import '../../../domain/engine/currency_catalog.dart';
import '../../../domain/engine/lhdn_tax_engine.dart';
import '../../../domain/engine/notification_transaction_parser.dart';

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
    if (item.expense.isCommitmentPayment) return reviewPayment(context, item);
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
  final _customMyrController = TextEditingController();
  final _noteController = TextEditingController();
  String _selectedCurrency = CurrencyCatalog.baseCurrency;
  FxQuote? _fxQuote;
  bool _loadingFx = false;
  bool _editingCustomMyr = false;
  List<String>? _availableCurrencies;
  String _selectedCategoryId = 'food';
  int? _selectedAccountId;
  DateTime _selectedDate = DateTime.now();
  bool _autoClaimTaxRelief = true;
  bool _categoryManuallyPicked = false;

  static const _quickAmounts = [5, 10, 15, 25, 50, 100];
  static const _largeQuickAmounts = [100, 500, 1000, 5000, 10000];

  bool get _isForeign => _selectedCurrency != CurrencyCatalog.baseCurrency;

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
    _customMyrController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _selectCurrency(String code, {bool forceRefresh = false}) async {
    final normalized = CurrencyCatalog.normalizeCode(code);
    setState(() {
      _selectedCurrency = normalized;
      _error = null;
      if (normalized == CurrencyCatalog.baseCurrency) {
        _fxQuote = null;
        _loadingFx = false;
        _editingCustomMyr = false;
        _customMyrController.clear();
      } else {
        _loadingFx = true;
        if (!forceRefresh) {
          _fxQuote = null;
          _editingCustomMyr = false;
          _customMyrController.clear();
        }
      }
    });
    if (normalized == CurrencyCatalog.baseCurrency) return;

    final service = ref.read(exchangeRateServiceProvider);
    final quote = await service.getQuote(
      normalized,
      forceRefresh: forceRefresh,
    );
    final codes = await service.getAvailableCurrencyCodes();
    if (!mounted || _selectedCurrency != normalized) return;
    setState(() {
      _fxQuote = quote;
      _availableCurrencies = codes;
      _loadingFx = false;
      if (quote == null) {
        _editingCustomMyr = true;
      }
    });
  }

  Money? _resolvedMyrAmount() {
    if (!_isForeign) {
      return Money.tryParse(_amountController.text);
    }
    if (_editingCustomMyr) {
      final custom = Money.tryParse(_customMyrController.text);
      if (custom != null && custom.sen > 0) return custom;
    }
    final foreign = CurrencyCatalog.tryParseAmount(_amountController.text);
    if (foreign == null || foreign <= 0 || _fxQuote == null) return null;
    final sen = _fxQuote!.convertToMyrSen(foreign);
    return sen > 0 ? Money(sen) : null;
  }

  void _onQuickAmountTap(int value) {
    final current =
        CurrencyCatalog.tryParseAmount(_amountController.text) ?? 0;
    final next = current + value;
    setState(() {
      _amountController.text = next.toStringAsFixed(
        next.truncateToDouble() == next ? 0 : 2,
      );
      _error = null;
    });
  }

  void _onNoteChanged(String note) {
    setState(() {
      if (widget.isEditing || _categoryManuallyPicked) return;
      final suggestion = NotificationTransactionParser.suggestCategoryId(note);
      if (suggestion.confidence >= 0.75) {
        _selectedCategoryId = suggestion.categoryId;
      }
    });
  }

  void _usePreset(FrequentExpensePreset preset) {
    final accounts = ref.read(accountsStreamProvider).value ?? [];
    setState(() {
      _selectedCurrency = CurrencyCatalog.baseCurrency;
      _fxQuote = null;
      _loadingFx = false;
      _editingCustomMyr = false;
      _customMyrController.clear();
      _amountController.text = Money(
        preset.amountSen,
      ).ringgit.toStringAsFixed(2);
      _noteController.text = preset.note;
      _selectedCategoryId = preset.categoryId;
      _categoryManuallyPicked = true;
      if (accounts.any((account) => account.id == preset.accountId)) {
        _selectedAccountId = preset.accountId;
      }
      _error = null;
    });
  }

  bool _saving = false;
  String? _error;

  Future<void> _saveExpense() async {
    if (_saving) return;
    if (_selectedDate.isAfter(DateTime.now())) {
      setState(
        () =>
            _error =
                'Choose today or earlier. Plan future spending in Calendar.',
      );
      return;
    }
    final foreignAmount =
        _isForeign
            ? CurrencyCatalog.tryParseAmount(_amountController.text)
            : null;
    if (_isForeign && (foreignAmount == null || foreignAmount <= 0)) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    final amount = _resolvedMyrAmount();
    if (amount == null || amount.sen <= 0) {
      setState(
        () =>
            _error =
                _isForeign
                    ? 'Wait for the live rate or enter the MYR amount.'
                    : 'Enter an amount greater than zero.',
      );
      return;
    }
    final rawNote = _noteController.text.trim();
    final note =
        _isForeign && foreignAmount != null
            ? CurrencyCatalog.appendForeignTag(
              rawNote,
              currencyCode: _selectedCurrency,
              amount: foreignAmount,
            )
            : rawNote;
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
    final foreignLabel =
        _isForeign && foreignAmount != null
            ? ' (${CurrencyCatalog.formatAmount(foreignAmount, _selectedCurrency)})'
            : '';
    var message =
        widget.isEditing
            ? 'Changes saved'
            : 'Logged ${amount.formatted}$foreignLabel';
    try {
      if (widget.isEditing) {
        var syncReceipt = false;
        final linked = await repo.hasLinkedClaim(
          widget.existingExpense!.expense.id,
        );
        if (!mounted) return;
        if (linked) {
          final choice = await showDialog<bool>(
            context: context,
            builder:
                (context) => AlertDialog(
                  scrollable: true,
                  title: const Text('Update linked receipt?'),
                  content: Text(
                    'Set the linked amount to ${amount.formatted} for ${DateFormat("d MMM yyyy").format(_selectedDate)}. Check its category in Income tax.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Keep separate'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Update receipt'),
                    ),
                  ],
                ),
          );
          if (choice == null) {
            if (mounted) setState(() => _saving = false);
            return;
          }
          syncReceipt = choice;
        }
        final updated = await repo.updateExpense(
          syncReceipt: syncReceipt,
          id: widget.existingExpense!.expense.id,
          amountSen: amount.sen,
          categoryId: _selectedCategoryId,
          date: _selectedDate,
          note: note.isEmpty ? null : note,
          accountId: _selectedAccountId,
        );
        if (!updated) throw StateError('Expense missing');
        if (linked) taxRepo.notifyChanged();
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
    final end = now;
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(end) ? end : _selectedDate,
      firstDate: _selectedDate.isBefore(start) ? _selectedDate : start,
      lastDate: end,
    );
    if (mounted && picked != null) setState(() => _selectedDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesStreamProvider);
    final presets =
        widget.isEditing
            ? const <FrequentExpensePreset>[]
            : ref.watch(frequentExpensePresetsStreamProvider).value ?? [];
    final categoryMap = {for (final cat in categories.value ?? []) cat.id: cat};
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
    final currencyInfo = CurrencyCatalog.info(_selectedCurrency);
    final quickAmounts =
        currencyInfo.decimalDigits == 0 ? _largeQuickAmounts : _quickAmounts;
    final foreignAmount =
        _isForeign
            ? CurrencyCatalog.tryParseAmount(_amountController.text)
            : null;
    final resolvedMyr = _resolvedMyrAmount();
    final saveLabel =
        _saving
            ? 'Saving…'
            : widget.isEditing
            ? 'Save changes'
            : _isForeign && resolvedMyr != null && resolvedMyr.sen > 0
            ? 'Save ${resolvedMyr.formatted}'
            : 'Save expense';

    return PopScope(
      canPop: !_saving,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: inset),
          child: AbsorbPointer(
            absorbing: _saving,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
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
                          autofocus: false,
                          onChanged: (_) => setState(() => _error = null),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: Theme.of(context).textTheme.headlineSmall,
                          decoration: InputDecoration(
                            labelText:
                                _isForeign
                                    ? 'Amount ($_selectedCurrency)'
                                    : 'Amount',
                            prefixText:
                                _isForeign ? '$_selectedCurrency ' : 'RM ',
                            hintText:
                                currencyInfo.decimalDigits == 0 ? '0' : '0.00',
                          ),
                        ),
                        const SizedBox(height: 8),
                        CurrencySelectorRow(
                          selectedCode: _selectedCurrency,
                          availableCodes: _availableCurrencies,
                          onChanged: (code) => _selectCurrency(code),
                        ),
                        if (_isForeign) ...[
                          const SizedBox(height: 10),
                          LiveFxConversionCard(
                            currencyCode: _selectedCurrency,
                            foreignAmount: foreignAmount,
                            quote: _fxQuote,
                            loading: _loadingFx,
                            customMyrSen:
                                _editingCustomMyr
                                    ? Money.tryParse(
                                      _customMyrController.text,
                                    )?.sen
                                    : null,
                            editingCustomMyr: _editingCustomMyr,
                            onRefresh:
                                () => _selectCurrency(
                                  _selectedCurrency,
                                  forceRefresh: true,
                                ),
                            onToggleCustomMyr: () {
                              setState(() {
                                _editingCustomMyr = !_editingCustomMyr;
                                if (_editingCustomMyr &&
                                    _customMyrController.text.isEmpty &&
                                    foreignAmount != null &&
                                    _fxQuote != null) {
                                  final sen = _fxQuote!.convertToMyrSen(
                                    foreignAmount,
                                  );
                                  _customMyrController.text = (sen / 100)
                                      .toStringAsFixed(2);
                                } else if (!_editingCustomMyr) {
                                  _customMyrController.clear();
                                }
                              });
                            },
                          ),
                          if (_editingCustomMyr) ...[
                            const SizedBox(height: 8),
                            TextField(
                              controller: _customMyrController,
                              onChanged: (_) => setState(() => _error = null),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Billed MYR amount',
                                prefixText: 'RM ',
                                hintText: '0.00',
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 4,
                          children: [
                            for (final value in quickAmounts)
                              TextButton(
                                onPressed: () => _onQuickAmountTap(value),
                                child: Text('+$value'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (presets.isNotEmpty)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final preset in presets)
                                  if (categoryMap[preset.categoryId]
                                      case final category?)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        right: 8,
                                        bottom: 12,
                                      ),
                                      child: ActionChip(
                                        onPressed: () => _usePreset(preset),
                                        label: Text(
                                          '${category.icon} ${preset.note.isEmpty ? category.name : preset.note} · ${Money(preset.amountSen).formattedCompact}',
                                        ),
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        categories.when(
                          loading: () => const LinearProgressIndicator(),
                          error:
                              (_, __) => TextButton(
                                onPressed:
                                    () => ref.invalidate(
                                      categoriesStreamProvider,
                                    ),
                                child: const Text('Reload categories'),
                              ),
                          data:
                              (list) => CategoryChips(
                                categories: list,
                                selected: _selectedCategoryId,
                                onChanged:
                                    (id) => setState(() {
                                      _categoryManuallyPicked = true;
                                      _selectedCategoryId = id;
                                    }),
                              ),
                        ),
                        if (accounts.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          AccountChips(
                            label: 'Paid from',
                            accounts: accounts,
                            selected: _selectedAccountId,
                            allowUnlinked:
                                widget.isEditing &&
                                widget.existingExpense!.expense.accountId ==
                                    null,
                            onChanged:
                                (id) => setState(() => _selectedAccountId = id),
                          ),
                        ],
                        if (accountsAsync.hasError)
                          TextButton(
                            onPressed:
                                () => ref.invalidate(accountsStreamProvider),
                            child: const Text('Reload accounts'),
                          ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(
                              Icons.calendar_today_outlined,
                              size: 18,
                            ),
                            label: Text(
                              DateFormat('d MMM yyyy').format(_selectedDate),
                            ),
                          ),
                        ),
                        TextField(
                          controller: _noteController,
                          onChanged: _onNoteChanged,
                          decoration: const InputDecoration(
                            labelText: 'Note (optional)',
                            hintText: 'Lunch, toll or groceries',
                          ),
                        ),
                        _buildLhdnTaxPreviewBanner(),
                        if (_error != null)
                          Text(_error!, style: TextStyle(color: colors.danger)),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: FilledButton(
                    onPressed:
                        _saving ||
                                !categories.hasValue ||
                                !accountsAsync.hasValue
                            ? null
                            : _saveExpense,
                    child: Text(saveLabel),
                  ),
                ),
              ],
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

    final amount = _resolvedMyrAmount();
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
