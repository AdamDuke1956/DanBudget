import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback/sound_fx.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_icons.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/text_clean.dart';
import '../../../core/widgets/currency_converter.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/local/app_database.dart';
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
    return showGlassSheet<void>(
      context,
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

  String _accountLabel(AccountsTableData account) {
    final cleaned = cleanLabel(account.name);
    return cleaned.isNotEmpty ? cleaned : account.name;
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
    SoundFx.play(Sfx.select);
    _amountController.text = value.toStringAsFixed(0);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final accountsAsync = ref.watch(accountsStreamProvider);

    return accountsAsync.when(
      loading:
          () => const GlassSheetScaffold(
            title: 'Transfer',
            leadingIcon: Icons.swap_horiz_rounded,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
      error:
          (_, __) => GlassSheetScaffold(
            title: 'Transfer',
            leadingIcon: Icons.swap_horiz_rounded,
            children: [
              Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(accountsStreamProvider),
                  child: const Text('Reload accounts'),
                ),
              ),
            ],
          ),
      data: (accounts) {
        if (accounts.length < 2) {
          return const GlassSheetScaffold(
            title: 'Transfer',
            leadingIcon: Icons.swap_horiz_rounded,
            children: [
              InlineNote(
                text: 'You need at least 2 accounts to make a transfer.',
              ),
            ],
          );
        }

        _fromAccountId ??= accounts.first.id;
        _toAccountId ??= accounts.firstWhere((a) => a.id != _fromAccountId).id;

        final fromAccount = accounts.firstWhere((a) => a.id == _fromAccountId);
        final toAccount = accounts.firstWhere((a) => a.id == _toAccountId);

        final transferSen = _resolvedTransferSen();
        final foreignAmount =
            _isForeign
                ? CurrencyCatalog.tryParseAmount(_amountController.text)
                : null;

        return GlassSheetScaffold(
          title: 'Transfer',
          subtitle:
              'Move money between accounts without recording an expense.',
          leadingIcon: Icons.swap_horiz_rounded,
          trailing: TextButton.icon(
            onPressed: () {
              final navigator = Navigator.of(context);
              navigator.pop();
              AccountDetailsHistorySheet.show(navigator.context);
            },
            icon: const Icon(Icons.history_rounded, size: 16),
            label: const Text('History'),
            style: TextButton.styleFrom(
              foregroundColor: colors.accent,
              visualDensity: VisualDensity.compact,
            ),
          ),
          bottom: SaveButton(
            label: 'Transfer ${Money(transferSen).formatted}',
            onValidate: () {
              if (transferSen <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter an amount to transfer'),
                  ),
                );
                return false;
              }
              if (_fromAccountId == _toAccountId) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Source and destination must be different'),
                  ),
                );
                return false;
              }
              return true;
            },
            onPressed: () async {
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
                final destinationName = _accountLabel(toAccount);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Transferred ${Money(transferSen).formatted} to $destinationName${effectiveNote.isNotEmpty ? " · \"$effectiveNote\"" : ""}',
                          ),
                        ),
                      ],
                    ),
                    action: SnackBarAction(
                      label: 'History',
                      textColor: colors.accent,
                      onPressed: () => AccountDetailsHistorySheet.show(parent),
                    ),
                  ),
                );
              }
            },
          ),
          children: [
            AmountHeroField(
              controller: _amountController,
              prefix: _isForeign ? _selectedCurrency : 'RM',
              label: _isForeign ? 'Amount ($_selectedCurrency)' : 'Amount',
              hint: '0.00',
              onChanged: (_) => setState(() {}),
              footer: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final amt in _quickAmounts)
                    ActionChip(
                      label: Text(
                        _isForeign ? '$_selectedCurrency $amt' : 'RM $amt',
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _onQuickAmountTap(amt),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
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
                    () => _selectCurrency(_selectedCurrency, forceRefresh: true),
                onToggleCustomMyr: () {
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
            const SizedBox(height: 16),
            FormSection(
              title: 'Accounts',
              children: [
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  itemHeight: null,
                  value: fromAccount.id,
                  decoration: const InputDecoration(labelText: 'From'),
                  items: [
                    for (final account in accounts)
                      DropdownMenuItem(
                        value: account.id,
                        child: Row(
                          children: [
                            Icon(
                              AppIcons.getAccountIcon(account.type),
                              size: 18,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${_accountLabel(account)} · ${Money(account.balanceSen).formatted}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    SoundFx.play(Sfx.select);
                    setState(() {
                      if (value == _toAccountId) {
                        _toAccountId = _fromAccountId;
                      }
                      _fromAccountId = value;
                    });
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Center(
                    child: IconButton(
                      tooltip: 'Swap accounts',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        SoundFx.play(Sfx.select);
                        setState(() {
                          final prevFrom = _fromAccountId;
                          _fromAccountId = _toAccountId;
                          _toAccountId = prevFrom;
                        });
                      },
                      icon: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.primary.withValues(alpha: 0.14),
                          border: Border.all(
                            color: colors.primary.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Icon(
                          Icons.swap_vert_rounded,
                          size: 18,
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  itemHeight: null,
                  value: toAccount.id,
                  decoration: const InputDecoration(labelText: 'To'),
                  items: [
                    for (final account in accounts)
                      DropdownMenuItem(
                        value: account.id,
                        child: Row(
                          children: [
                            Icon(
                              AppIcons.getAccountIcon(account.type),
                              size: 18,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${_accountLabel(account)} · ${Money(account.balanceSen).formatted}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    SoundFx.play(Sfx.select);
                    setState(() {
                      if (value == _fromAccountId) {
                        _fromAccountId = _toAccountId;
                      }
                      _toAccountId = value;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            FormSection(
              title: 'Note',
              children: [
                TextField(
                  controller: _noteController,
                  decoration: InputDecoration(
                    hintText: 'e.g. DuitNow QR topup, ATM withdrawal',
                    prefixIcon: Icon(
                      Icons.sync_alt_rounded,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
