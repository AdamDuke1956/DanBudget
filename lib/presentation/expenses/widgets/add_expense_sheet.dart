import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/currency_converter.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../data/local/app_database.dart';
import '../../../data/models/expense_with_category.dart';
import '../../../data/providers/automation_providers.dart';
import '../../../data/providers/database_providers.dart';
import '../../../data/providers/tax_provider.dart';
import '../../../data/repositories/pending_transaction_repository.dart';
import '../../../data/services/exchange_rate_service.dart';
import '../../../domain/engine/currency_catalog.dart';
import '../../../domain/engine/lhdn_tax_engine.dart';
import '../../../domain/engine/notification_transaction_parser.dart';
import 'payment_review.dart';

class AddExpenseSheet extends ConsumerStatefulWidget {
  final ExpenseWithCategory? existingExpense;
  final DateTime? initialDate;

  const AddExpenseSheet({super.key, this.existingExpense, this.initialDate});

  bool get isEditing => existingExpense != null;

  static Future<void> show(BuildContext context, {DateTime? initialDate}) {
    return showGlassSheet(
      context,
      builder: (_) => AddExpenseSheet(initialDate: initialDate),
    );
  }

  static Future<void> edit(BuildContext context, ExpenseWithCategory item) {
    if (item.expense.isCommitmentPayment) return reviewPayment(context, item);
    return showGlassSheet(
      context,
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
  bool _saving = false;
  String? _error;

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
    } else if (widget.initialDate != null) {
      final d = widget.initialDate!;
      final now = DateTime.now();
      final candidate = DateTime(d.year, d.month, d.day, now.hour, now.minute);
      _selectedDate = candidate.isAfter(now) ? now : candidate;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _customMyrController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Color _bucketColor(AppPalette colors, String bucket) {
    switch (bucket.toLowerCase()) {
      case 'needs':
        return colors.needs;
      case 'wants':
        return colors.wants;
      case 'savings':
        return colors.savings;
      case 'giving':
        return colors.giving;
      default:
        return colors.primary;
    }
  }

  Future<void> _selectCurrency(String code, {bool forceRefresh = false}) async {
    final normalized = CurrencyCatalog.normalizeCode(code);
    if (!forceRefresh) {
      SoundFx.play(Sfx.select);
    }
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
    SoundFx.play(Sfx.tap);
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
    SoundFx.play(Sfx.select);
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
      _noteController.text = cleanLabel(preset.note);
      _selectedCategoryId = preset.categoryId;
      _categoryManuallyPicked = true;
      if (accounts.any((account) => account.id == preset.accountId)) {
        _selectedAccountId = preset.accountId;
      }
      _error = null;
    });
  }

  Future<void> _saveExpense() async {
    if (_saving) return;
    if (_selectedDate.isAfter(DateTime.now())) {
      SoundFx.play(Sfx.error);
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
      SoundFx.play(Sfx.error);
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    final amount = _resolvedMyrAmount();
    if (amount == null || amount.sen <= 0) {
      SoundFx.play(Sfx.error);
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
      SoundFx.play(Sfx.error);
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Couldn’t save this expense. Try again.';
        });
      }
      return;
    }
    if (!mounted) return;
    SoundFx.play(Sfx.success);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    Navigator.pop(context);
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

    final now = DateTime.now();
    final minDate = now.subtract(const Duration(days: 365));

    return PopScope(
      canPop: !_saving,
      child: AbsorbPointer(
        absorbing: _saving,
        child: GlassSheetScaffold(
          title: widget.isEditing ? 'Edit expense' : 'Log expense',
          subtitle:
              widget.isEditing
                  ? 'Update amount, category, or linked account'
                  : 'Track spending in MYR or live foreign currency',
          leadingIcon:
              widget.isEditing
                  ? Icons.edit_note_rounded
                  : Icons.receipt_long_rounded,
          trailing: IconButton(
            tooltip: 'Close',
            onPressed: _saving ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
          bottom: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                InlineNote(
                  text: _error!,
                  icon: Icons.error_outline_rounded,
                  color: colors.danger,
                ),
                const SizedBox(height: 10),
              ],
              PressableScale(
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
          children: [
            AmountHeroField(
              controller: _amountController,
              prefix: _isForeign ? _selectedCurrency : 'RM',
              label: _isForeign ? 'Amount ($_selectedCurrency)' : 'Amount',
              hint: currencyInfo.decimalDigits == 0 ? '0' : '0.00',
              onChanged: (_) => setState(() => _error = null),
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final value in quickAmounts)
                        _QuickAmountPill(
                          label: '+$value',
                          onTap: () => _onQuickAmountTap(value),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  CurrencySelectorRow(
                    selectedCode: _selectedCurrency,
                    availableCodes: _availableCurrencies,
                    onChanged: (code) => _selectCurrency(code),
                  ),
                ],
              ),
            ),
            if (_isForeign) ...[
              const SizedBox(height: 12),
              LiveFxConversionCard(
                currencyCode: _selectedCurrency,
                foreignAmount: foreignAmount,
                quote: _fxQuote,
                loading: _loadingFx,
                customMyrSen:
                    _editingCustomMyr
                        ? Money.tryParse(_customMyrController.text)?.sen
                        : null,
                editingCustomMyr: _editingCustomMyr,
                onRefresh:
                    () => _selectCurrency(
                      _selectedCurrency,
                      forceRefresh: true,
                    ),
                onToggleCustomMyr: () {
                  SoundFx.play(Sfx.select);
                  setState(() {
                    _editingCustomMyr = !_editingCustomMyr;
                    if (_editingCustomMyr &&
                        _customMyrController.text.isEmpty &&
                        foreignAmount != null &&
                        _fxQuote != null) {
                      final sen = _fxQuote!.convertToMyrSen(foreignAmount);
                      _customMyrController.text = (sen / 100).toStringAsFixed(
                        2,
                      );
                    } else if (!_editingCustomMyr) {
                      _customMyrController.clear();
                    }
                  });
                },
              ),
              if (_editingCustomMyr) ...[
                const SizedBox(height: 10),
                FormSection(
                  title: 'Billed amount',
                  children: [
                    TextField(
                      controller: _customMyrController,
                      onChanged: (_) => setState(() => _error = null),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Billed MYR amount',
                        prefixText: 'RM ',
                        hintText: '0.00',
                      ),
                    ),
                  ],
                ),
              ],
            ],
            if (presets.isNotEmpty) ...[
              const SizedBox(height: 14),
              FormSection(
                title: 'Frequent',
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final preset in presets)
                          if (categoryMap[preset.categoryId]
                              case final category?)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ActionChip(
                                avatar: Icon(
                                  AppIcons.getCategoryIcon(category.id),
                                  size: 16,
                                  color: _bucketColor(colors, category.bucket),
                                ),
                                onPressed: () => _usePreset(preset),
                                label: Text(
                                  '${cleanLabel(preset.note).isEmpty ? cleanLabel(category.name) : cleanLabel(preset.note)} · ${Money(preset.amountSen).formattedCompact}',
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            FormSection(
              title: 'Details',
              children: [
                TextField(
                  controller: _noteController,
                  onChanged: _onNoteChanged,
                  decoration: InputDecoration(
                    labelText: 'Note (optional)',
                    hintText: 'Lunch, toll or groceries',
                    prefixIcon: Icon(
                      Icons.notes_rounded,
                      size: 20,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                _buildLhdnTaxPreviewBanner(),
                const Divider(height: 22),
                DateField(
                  label: 'Date',
                  date: _selectedDate,
                  firstDate:
                      _selectedDate.isBefore(minDate) ? _selectedDate : minDate,
                  lastDate: now,
                  onChanged: (picked) => setState(() => _selectedDate = picked),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FormSection(
              title: 'Category',
              children: [
                categories.when(
                  loading: () => const LinearProgressIndicator(),
                  error:
                      (_, __) => TextButton(
                        onPressed:
                            () => ref.invalidate(categoriesStreamProvider),
                        child: const Text('Reload categories'),
                      ),
                  data: (list) => _buildCategoryGrid(context, list),
                ),
              ],
            ),
            if (accounts.isNotEmpty) ...[
              const SizedBox(height: 16),
              FormSection(
                title: 'Paid from',
                children: [
                  _buildAccountPills(
                    context,
                    accounts: accounts,
                    allowUnlinked:
                        widget.isEditing &&
                        widget.existingExpense!.expense.accountId == null,
                  ),
                ],
              ),
            ],
            if (accountsAsync.hasError)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => ref.invalidate(accountsStreamProvider),
                  child: const Text('Reload accounts'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryGrid(
    BuildContext context,
    List<ExpenseCategoriesTableData> categories,
  ) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final columns = maxWidth >= 420 ? 4 : (maxWidth >= 260 ? 3 : 2);
        const spacing = 8.0;
        final tileWidth = (maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final cat in categories)
              Builder(
                builder: (context) {
                  final selected = cat.id == _selectedCategoryId;
                  final tone = _bucketColor(colors, cat.bucket);
                  final label = cleanLabel(cat.name);
                  return SizedBox(
                    width: tileWidth,
                    child: Semantics(
                      selected: selected,
                      button: true,
                      label: label,
                      child: PressableScale(
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              if (!selected) {
                                SoundFx.play(Sfx.select);
                                setState(() {
                                  _categoryManuallyPicked = true;
                                  _selectedCategoryId = cat.id;
                                });
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    selected
                                        ? tone.withValues(
                                          alpha: colors.isDark ? 0.22 : 0.14,
                                        )
                                        : colors.glassFill,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: selected ? tone : colors.glassBorder,
                                  width: selected ? 1.4 : 1.0,
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppIcons.badge(
                                    icon: AppIcons.getCategoryIcon(cat.id),
                                    color:
                                        selected ? tone : colors.textSecondary,
                                    size: 18,
                                    containerSize: 34,
                                    borderRadius: 11,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: text.bodySmall?.copyWith(
                                      fontSize: 11.5,
                                      height: 1.2,
                                      fontWeight:
                                          selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                      color:
                                          selected
                                              ? colors.textPrimary
                                              : colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }

  Widget _buildAccountPills(
    BuildContext context, {
    required List<AccountsTableData> accounts,
    required bool allowUnlinked,
  }) {
    final colors = AppColors.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (allowUnlinked)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(
                  Icons.link_off_rounded,
                  size: 16,
                  color:
                      _selectedAccountId == null
                          ? colors.primary
                          : colors.textSecondary,
                ),
                label: const Text('No linked account'),
                selected: _selectedAccountId == null,
                showCheckmark: false,
                selectedColor: colors.primary.withValues(alpha: 0.18),
                backgroundColor: colors.glassFill,
                side: BorderSide(
                  color:
                      _selectedAccountId == null
                          ? colors.primary
                          : colors.glassBorder,
                  width: _selectedAccountId == null ? 1.3 : 1.0,
                ),
                onSelected: (_) {
                  if (_selectedAccountId != null) {
                    SoundFx.play(Sfx.select);
                    setState(() => _selectedAccountId = null);
                  }
                },
              ),
            ),
          for (final account in accounts)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(
                  AppIcons.getAccountIcon('${account.type} ${account.name}'),
                  size: 16,
                  color:
                      account.id == _selectedAccountId
                          ? colors.primary
                          : colors.textSecondary,
                ),
                label: Text(cleanLabel(account.name)),
                selected: account.id == _selectedAccountId,
                showCheckmark: false,
                selectedColor: colors.primary.withValues(alpha: 0.18),
                backgroundColor: colors.glassFill,
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      account.id == _selectedAccountId
                          ? FontWeight.w700
                          : FontWeight.w500,
                  color:
                      account.id == _selectedAccountId
                          ? colors.primary
                          : colors.textPrimary,
                ),
                side: BorderSide(
                  color:
                      account.id == _selectedAccountId
                          ? colors.primary
                          : colors.glassBorder,
                  width: account.id == _selectedAccountId ? 1.3 : 1.0,
                ),
                onSelected: (_) {
                  if (_selectedAccountId != account.id) {
                    SoundFx.play(Sfx.select);
                    setState(() => _selectedAccountId = account.id);
                  }
                },
              ),
            ),
        ],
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

    final colors = AppColors.of(context);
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
    final tone = cls.isExcludedWarn ? colors.danger : colors.primary;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: colors.isDark ? 0.14 : 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.35)),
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
                color: tone,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  cls.isExcludedWarn
                      ? 'Excluded from tax relief'
                      : 'Tax relief · ${cls.subBucketTitle ?? cls.bucket?.shortTitle ?? "Zakat Rebate"}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (impact != null) ...[
            const SizedBox(height: 6),
            Text(
              impact.capStatusSummary,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.success,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              impact.marginalImpactStatement,
              style: TextStyle(
                fontSize: 12.5,
                color: colors.textSecondary,
                height: 1.35,
              ),
            ),
          ],
          if (!widget.isEditing && cls.bucket != null && !cls.isExcludedWarn)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: colors.primary,
              value: _autoClaimTaxRelief,
              onChanged: (v) {
                SoundFx.play(Sfx.select);
                setState(() => _autoClaimTaxRelief = v ?? true);
              },
              title: Text(
                'Include in tax relief',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _QuickAmountPill extends StatelessWidget {
  const _QuickAmountPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return PressableScale(
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: colors.glassFill,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.glassBorder),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
