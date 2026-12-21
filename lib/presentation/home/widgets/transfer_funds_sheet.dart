import 'package:flutter/material.dart';
import '../../../core/widgets/currency_converter.dart';
import '../../../core/widgets/save_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../data/providers/automation_providers.dart';
import '../../../data/providers/database_providers.dart';
import '../../../data/services/exchange_rate_service.dart';
import '../../../domain/engine/currency_catalog.dart';
import 'account_details_history_sheet.dart';

class TransferFundsSheet extends ConsumerStatefulWidget {
  final int? initialFromAccountId;
  final int? initialToAccountId;

  const TransferFundsSheet({
    super.key,
    this.initialFromAccountId,
    this.initialToAccountId,
  });

  static Future<void> show(
    BuildContext context, {
    int? fromAccountId,
    int? toAccountId,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder:
          (_) => TransferFundsSheet(
            initialFromAccountId: fromAccountId,
            initialToAccountId: toAccountId,
          ),
    );
  }

  @override
  ConsumerState<TransferFundsSheet> createState() => _TransferFundsSheetState();
}

class _TransferFundsSheetState extends ConsumerState<TransferFundsSheet> {
  int? _fromAccountId;
  int? _toAccountId;
  final _amountController = TextEditingController();
  final _customMyrController = TextEditingController();
  final _noteController = TextEditingController();
  String _selectedCurrency = CurrencyCatalog.baseCurrency;
  FxQuote? _fxQuote;
  bool _loadingFx = false;
  bool _editingCustomMyr = false;
  List<String>? _availableCurrencies;

  static const _quickAmounts = [10, 20, 50, 100];

  bool get _isForeign => _selectedCurrency != CurrencyCatalog.baseCurrency;

  @override
  void initState() {
    super.initState();
    _fromAccountId = widget.initialFromAccountId;
    _toAccountId = widget.initialToAccountId;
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

  int _resolvedTransferSen() {
    if (!_isForeign) {
      return Money.tryParse(_amountController.text)?.sen ?? 0;
    }
    if (_editingCustomMyr) {
      final custom = Money.tryParse(_customMyrController.text)?.sen;
      if (custom != null && custom > 0) return custom;
    }
    final foreign = CurrencyCatalog.tryParseAmount(_amountController.text);
    if (foreign == null || foreign <= 0 || _fxQuote == null) return 0;
    return _fxQuote!.convertToMyrSen(foreign);
  }

  void _onQuickAmountTap(int value) {
    _amountController.text = value.toStringAsFixed(0);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsStreamProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return accountsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error:
          (_, __) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(accountsStreamProvider),
              child: const Text('Reload accounts'),
            ),
          ),
      data: (accounts) {
        if (accounts.length < 2) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: const Text(
              'You need at least 2 accounts to make a transfer.',
            ),
          );
        }

        // Initialize defaults if null or equal
        _fromAccountId ??= accounts.first.id;
        _toAccountId ??= accounts.firstWhere((a) => a.id != _fromAccountId).id;

        final fromAccount = accounts.firstWhere((a) => a.id == _fromAccountId);
        final toAccount = accounts.firstWhere((a) => a.id == _toAccountId);

        final transferSen = _resolvedTransferSen();
        final foreignAmount =
            _isForeign
                ? CurrencyCatalog.tryParseAmount(_amountController.text)
                : null;

        return Container(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: 24 + bottomInset,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Transfer',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        AccountDetailsHistorySheet.show(context);
                      },
                      icon: const Icon(Icons.history_rounded, size: 16),
                      label: const Text('History'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Move money between bank accounts, e-wallets, or cash without recording an expense.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),

                for (final source in [true, false]) ...[
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    itemHeight: null,
                    value: source ? fromAccount.id : toAccount.id,
                    decoration: InputDecoration(
                      labelText: source ? 'From' : 'To',
                    ),
                    items: [
                      for (final account in accounts)
                        DropdownMenuItem(
                          value: account.id,
                          child: Text(
                            '${account.name} · ${Money(account.balanceSen).formatted}',
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        if (source) {
                          if (value == _toAccountId) {
                            _toAccountId = _fromAccountId;
                          }
                          _fromAccountId = value;
                        } else {
                          if (value == _fromAccountId) {
                            _fromAccountId = _toAccountId;
                          }
                          _toAccountId = value;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                TextField(
                  controller: _amountController,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText:
                        _isForeign ? 'Amount ($_selectedCurrency)' : 'Amount',
                    prefixText: _isForeign ? '$_selectedCurrency ' : 'RM ',
                    hintText: '0.00',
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
                            ? Money.tryParse(_customMyrController.text)?.sen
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
                          final sen = _fxQuote!.convertToMyrSen(foreignAmount);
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
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Transfer amount in MYR',
                        prefixText: 'RM ',
                        hintText: '0.00',
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children:
                      _quickAmounts.map((amt) {
                        return ActionChip(
                          label: Text(
                            _isForeign ? '$_selectedCurrency $amt' : 'RM $amt',
                          ),
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                          backgroundColor: AppColors.surfaceHigh,
                          side: BorderSide(color: AppColors.outline),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          onPressed: () => _onQuickAmountTap(amt),
                        );
                      }).toList(),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _noteController,
                  style: TextStyle(color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Note (e.g. DuitNow QR topup, ATM withdrawal)',
                    hintStyle: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                    prefixIcon: Icon(
                      Icons.sync_alt_rounded,
                      color: AppColors.textSecondary,
                    ),
                    filled: true,
                    fillColor: AppColors.surfaceHigh,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.outline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.outline),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SaveButton(
                  label: 'Transfer ${Money(transferSen).formatted}',
                  onPressed: () async {
                    if (transferSen <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please enter an amount to transfer'),
                        ),
                      );
                      return;
                    }
                    if (_fromAccountId == _toAccountId) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Source and destination must be different',
                          ),
                        ),
                      );
                      return;
                    }

                    final rawNote = _noteController.text.trim();
                    final effectiveNote =
                        _isForeign && foreignAmount != null && foreignAmount > 0
                            ? CurrencyCatalog.appendForeignTag(
                              rawNote,
                              currencyCode: _selectedCurrency,
                              amount: foreignAmount,
                            )
                            : rawNote;

                    await ref
                        .read(accountRepositoryProvider)
                        .transferFunds(
                          fromAccountId: _fromAccountId!,
                          toAccountId: _toAccountId!,
                          amountSen: transferSen,
                          note: effectiveNote.isEmpty ? null : effectiveNote,
                        );

                    if (context.mounted) {
                      final parent = Navigator.of(context).context;
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: AppColors.surfaceHigh,
                          content: Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Transferred ${Money(transferSen).formatted} to ${toAccount.name}${effectiveNote.isNotEmpty ? " • \"$effectiveNote\"" : ""}',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          action: SnackBarAction(
                            label: 'History',
                            textColor: AppColors.accent,
                            onPressed:
                                () => AccountDetailsHistorySheet.show(parent),
                          ),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
