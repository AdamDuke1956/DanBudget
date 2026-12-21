import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/currency_converter.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../core/widgets/transaction_chips.dart';
import '../../../data/providers/automation_providers.dart';
import '../../../data/providers/database_providers.dart';
import '../../../data/repositories/pending_transaction_repository.dart';
import '../../../data/services/exchange_rate_service.dart';
import '../../../domain/engine/currency_catalog.dart';
import '../../../domain/engine/lhdn_tax_engine.dart';
import '../../../domain/engine/notification_transaction_parser.dart';

class PendingTriageSheet extends ConsumerStatefulWidget {
  const PendingTriageSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const PendingTriageSheet(),
  );

  static Future<void> showManualInflow(BuildContext context) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const _TransactionForm(),
      );

  @override
  ConsumerState<PendingTriageSheet> createState() => _PendingTriageSheetState();
}

class _PendingTriageSheetState extends ConsumerState<PendingTriageSheet> {
  final _skipped = <int>{};
  final _sessionIds = <int>{};
  int? _currentId;

  @override
  Widget build(BuildContext context) {
    return ref
        .watch(pendingTransactionsStreamProvider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error:
              (_, __) => LoadFailure(
                'Couldn’t load transactions.',
                retry: () => ref.invalidate(pendingTransactionsStreamProvider),
              ),
          data: (pending) {
            _sessionIds.addAll(pending.map((item) => item.id));
            final remaining = pending.where(
              (item) => !_skipped.contains(item.id),
            );
            final item =
                remaining.where((item) => item.id == _currentId).firstOrNull ??
                remaining.firstOrNull;
            if (item == null) {
              return _FinishedReview(skipped: pending.isNotEmpty);
            }
            _currentId = item.id;
            return _TransactionForm(
              // A second notification can turn a pending payment into a transfer.
              key: ValueKey((item.id, item.direction)),
              item: item,
              progress:
                  '${_sessionIds.length - remaining.length + 1} of ${_sessionIds.length}',
              onSkip: () => setState(() => _skipped.add(item.id)),
            );
          },
        );
  }
}

class _FinishedReview extends StatefulWidget {
  const _FinishedReview({required this.skipped});
  final bool skipped;

  @override
  State<_FinishedReview> createState() => _FinishedReviewState();
}

class _FinishedReviewState extends State<_FinishedReview> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 750), () {
      if (ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        widget.skipped
            ? 'Skipped transactions are still in Home.'
            : 'All caught up',
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ),
  );
}

class _TransactionForm extends ConsumerStatefulWidget {
  const _TransactionForm({super.key, this.item, this.progress, this.onSkip});

  // Manual money-in uses the same account, source and note controls.
  final PendingTransactionData? item;
  final String? progress;
  final VoidCallback? onSkip;

  @override
  ConsumerState<_TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends ConsumerState<_TransactionForm> {
  final _amount = TextEditingController();
  final _customMyr = TextEditingController();
  late final _note = TextEditingController(text: widget.item?.defaultNote);
  late var _direction = widget.item?.direction ?? DetectedDirection.income;
  late var _category = widget.item?.suggestedCategoryId ?? 'other';
  late int? _account = widget.item?.suggestedAccountId;
  late int? _destination = widget.item?.suggestedToAccountId;
  late bool _remember = widget.item?.canRemember ?? false;
  late String _source =
      widget.item == null ||
              widget.item!.rawText.toLowerCase().contains('refund')
          ? 'refund'
          : 'income';
  bool _claim = true;
  bool _saving = false;
  String? _error;

  // Foreign-currency state for pending alert rate refresh OR manual inflow.
  String _manualCurrency = CurrencyCatalog.baseCurrency;
  FxQuote? _manualFxQuote;
  bool _loadingFx = false;
  bool _editingCustomMyr = false;
  bool _userEditedPendingMyr = false;
  List<String>? _availableCurrencies;

  bool get _isManualForeign =>
      widget.item == null && _manualCurrency != CurrencyCatalog.baseCurrency;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    if (item != null && item.isForeignCurrency) {
      if (item.amountSen > 0) {
        _amount.text = (item.amountSen / 100).toStringAsFixed(2);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _refreshPendingRate(forceRefresh: false);
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant _TransactionForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    final item = widget.item;
    if (item != null &&
        item.isForeignCurrency &&
        !_userEditedPendingMyr &&
        item.amountSen > 0 &&
        oldWidget.item?.amountSen != item.amountSen) {
      _amount.text = (item.amountSen / 100).toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _customMyr.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _refreshPendingRate({bool forceRefresh = true}) async {
    final item = widget.item;
    if (item == null || !item.isForeignCurrency || _loadingFx) return;
    setState(() {
      _loadingFx = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(pendingTransactionRepositoryProvider)
          .refreshPendingTransactionRate(
            item.id,
            ref.read(exchangeRateServiceProvider),
            forceRefresh: forceRefresh,
          );
      if (!mounted) return;
      if (result != null) {
        setState(() {
          _userEditedPendingMyr = false;
          _amount.text = (result.amountSen / 100).toStringAsFixed(2);
          _loadingFx = false;
        });
      } else {
        setState(() {
          _loadingFx = false;
          _error =
              'Couldn’t fetch live ${item.originalCurrency} rate. Enter the MYR amount below.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingFx = false;
          _error = 'Couldn’t refresh exchange rate.';
        });
      }
    }
  }

  Future<void> _selectManualCurrency(
    String code, {
    bool forceRefresh = false,
  }) async {
    final normalized = CurrencyCatalog.normalizeCode(code);
    setState(() {
      _manualCurrency = normalized;
      _error = null;
      if (normalized == CurrencyCatalog.baseCurrency) {
        _manualFxQuote = null;
        _loadingFx = false;
        _editingCustomMyr = false;
        _customMyr.clear();
      } else {
        _loadingFx = true;
        if (!forceRefresh) {
          _manualFxQuote = null;
          _editingCustomMyr = false;
          _customMyr.clear();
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
    if (!mounted || _manualCurrency != normalized) return;
    setState(() {
      _manualFxQuote = quote;
      _availableCurrencies = codes;
      _loadingFx = false;
      if (quote == null) {
        _editingCustomMyr = true;
      }
    });
  }

  int _effectiveAmountSen() {
    final item = widget.item;
    if (item != null) {
      if (item.isForeignCurrency) {
        return Money.tryParse(_amount.text)?.sen ?? item.amountSen;
      }
      return item.amountSen;
    }
    if (!_isManualForeign) {
      return Money.tryParse(_amount.text)?.sen ?? 0;
    }
    if (_editingCustomMyr) {
      final custom = Money.tryParse(_customMyr.text)?.sen;
      if (custom != null && custom > 0) return custom;
    }
    final foreign = CurrencyCatalog.tryParseAmount(_amount.text);
    if (foreign == null || foreign <= 0 || _manualFxQuote == null) return 0;
    return _manualFxQuote!.convertToMyrSen(foreign);
  }

  Future<void> _save({bool ignore = false}) async {
    if (_saving) return;
    final item = widget.item;
    final amount = _effectiveAmountSen();
    if (!ignore && amount <= 0) {
      setState(
        () =>
            _error =
                (item?.isForeignCurrency ?? false) || _isManualForeign
                    ? 'Fetch the live rate or enter an MYR amount greater than zero.'
                    : 'Enter an amount greater than zero.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final repository = ref.read(pendingTransactionRepositoryProvider);
    final accounts = ref.read(accountRepositoryProvider);
    final date = item?.detectedAt ?? DateTime.now();
    var note = _note.text.trim();
    if (item == null && _isManualForeign) {
      final foreign = CurrencyCatalog.tryParseAmount(_amount.text);
      if (foreign != null && foreign > 0) {
        note = CurrencyCatalog.appendForeignTag(
          note,
          currencyCode: _manualCurrency,
          amount: foreign,
        );
      }
    }
    try {
      if (ignore) {
        await repository.ignorePending(item!.id);
      } else if (item == null) {
        await repository.logManualInflow(
          amountSen: amount,
          accountId: _account!,
          sourceType: _source,
          note: note.isEmpty ? null : note,
          date: date,
          accountRepo: accounts,
        );
      } else {
        switch (_direction) {
          case DetectedDirection.expense:
            await repository.approveAsExpense(
              pendingId: item.id,
              amountSen: amount,
              accountId: _account,
              categoryId: _category,
              date: date,
              note: note.isEmpty ? item.defaultNote : note,
              claimTaxRelief: _claim,
              rememberMerchant: _remember,
              expenseRepo: ref.read(expenseRepositoryProvider),
              taxRepo: ref.read(taxRepositoryProvider),
              isIntern:
                  ref
                      .read(userProfileStreamProvider)
                      .requireValue
                      .employmentType ==
                  'intern',
            );
          case DetectedDirection.transfer:
            await repository.approveAsTransfer(
              pendingId: item.id,
              amountSen: amount,
              fromAccountId: _account!,
              toAccountId: _destination!,
              note: note,
              date: date,
              accountRepo: accounts,
            );
          case DetectedDirection.income:
            await repository.approveAsInflow(
              pendingId: item.id,
              amountSen: amount,
              accountId: _account!,
              sourceType: _source,
              note: note,
              date: date,
              accountRepo: accounts,
            );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Couldn’t save this transaction. Try again.';
        });
      }
      return;
    }
    // The committed inbox stream advances the review and releases this form.
    if (mounted && item == null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final effectiveSen = _effectiveAmountSen();
    final amount =
        effectiveSen > 0
            ? Money(effectiveSen).formatted
            : (item?.formattedOriginalAmount ?? '');
    final colors = AppColors.of(context);
    final accountsAsync = ref.watch(accountsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final profile = ref.watch(userProfileStreamProvider);
    final accounts = accountsAsync.value ?? [];
    final categories = categoriesAsync.value ?? [];
    final expense = _direction == DetectedDirection.expense;
    final transfer = _direction == DetectedDirection.transfer;
    if (accounts.isNotEmpty && !accounts.any((a) => a.id == _account)) {
      _account =
          accounts
              .firstWhere((a) => a.isDefault, orElse: () => accounts.first)
              .id;
    }
    final destinations = accounts.where((a) => a.id != _account).toList();
    if (transfer && !destinations.any((a) => a.id == _destination)) {
      _destination = null;
    }
    if (categories.isNotEmpty && !categories.any((c) => c.id == _category)) {
      _category =
          categories
              .firstWhere(
                (c) => c.id == 'other',
                orElse: () => categories.first,
              )
              .id;
    }
    final matches =
        ref
            .watch(allExpensesStreamProvider)
            .value
            ?.where(
              (e) =>
                  expense &&
                  item != null &&
                  effectiveSen > 0 &&
                  _account != null &&
                  e.expense.accountId == _account &&
                  e.expense.amountSen == effectiveSen &&
                  e.expense.date.difference(item.detectedAt).abs() <=
                      const Duration(hours: 24),
            )
            .toList() ??
        [];
    final canSave =
        accountsAsync.hasValue &&
        (!expense || (categories.isNotEmpty && profile.hasValue)) &&
        (expense || accounts.isNotEmpty) &&
        (!transfer || _destination != null);
    final action = switch (_direction) {
      DetectedDirection.expense =>
        matches.isEmpty ? 'Confirm $amount' : 'Separate purchase · $amount',
      DetectedDirection.transfer => 'Confirm transfer',
      DetectedDirection.income =>
        item == null
            ? (_isManualForeign && effectiveSen > 0
                ? 'Add ${Money(effectiveSen).formatted}'
                : 'Add money in')
            : 'Add $amount',
    };
    final manualForeignAmount =
        _isManualForeign ? CurrencyCatalog.tryParseAmount(_amount.text) : null;

    return PopScope(
      canPop: !_saving,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: AbsorbPointer(
            absorbing: _saving,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LedgerHeading(
                          item == null ? 'Money in' : 'Review transaction',
                          action: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (widget.progress != null)
                                Chip(label: Text(widget.progress!)),
                              IconButton(
                                tooltip: 'Close',
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                        if (item != null) ...[
                          _DetectedSummary(
                            item,
                            displaySen: effectiveSen,
                            refreshingRate: _loadingFx,
                            onRefreshRate:
                                item.isForeignCurrency
                                    ? () => _refreshPendingRate()
                                    : null,
                          ),
                          if (item.isForeignCurrency) ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: _amount,
                              onChanged: (_) {
                                _userEditedPendingMyr = true;
                                setState(() => _error = null);
                              },
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Converted MYR amount',
                                prefixText: 'RM ',
                                helperText:
                                    'Edit if your bank billed a different Ringgit amount',
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          LedgerFilters(
                            options: const {
                              DetectedDirection.expense: 'Expense',
                              DetectedDirection.transfer: 'Transfer',
                              DetectedDirection.income: 'Money in',
                            },
                            selected: _direction,
                            onChanged:
                                (value) => setState(() => _direction = value),
                          ),
                        ] else ...[
                          TextField(
                            controller: _amount,
                            onChanged: (_) => setState(() => _error = null),
                            decoration: InputDecoration(
                              labelText:
                                  _isManualForeign
                                      ? 'Amount ($_manualCurrency)'
                                      : 'Amount',
                              prefixText:
                                  _isManualForeign
                                      ? '$_manualCurrency '
                                      : 'RM ',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                          const SizedBox(height: 8),
                          CurrencySelectorRow(
                            selectedCode: _manualCurrency,
                            availableCodes: _availableCurrencies,
                            onChanged: (code) => _selectManualCurrency(code),
                          ),
                          if (_isManualForeign) ...[
                            const SizedBox(height: 10),
                            LiveFxConversionCard(
                              currencyCode: _manualCurrency,
                              foreignAmount: manualForeignAmount,
                              quote: _manualFxQuote,
                              loading: _loadingFx,
                              customMyrSen:
                                  _editingCustomMyr
                                      ? Money.tryParse(_customMyr.text)?.sen
                                      : null,
                              editingCustomMyr: _editingCustomMyr,
                              onRefresh:
                                  () => _selectManualCurrency(
                                    _manualCurrency,
                                    forceRefresh: true,
                                  ),
                              onToggleCustomMyr: () {
                                setState(() {
                                  _editingCustomMyr = !_editingCustomMyr;
                                  if (_editingCustomMyr &&
                                      _customMyr.text.isEmpty &&
                                      manualForeignAmount != null &&
                                      _manualFxQuote != null) {
                                    final sen = _manualFxQuote!.convertToMyrSen(
                                      manualForeignAmount,
                                    );
                                    _customMyr.text = (sen / 100)
                                        .toStringAsFixed(2);
                                  } else if (!_editingCustomMyr) {
                                    _customMyr.clear();
                                  }
                                });
                              },
                            ),
                            if (_editingCustomMyr) ...[
                              const SizedBox(height: 8),
                              TextField(
                                controller: _customMyr,
                                onChanged: (_) => setState(() => _error = null),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Received MYR amount',
                                  prefixText: 'RM ',
                                  hintText: '0.00',
                                ),
                              ),
                            ],
                          ],
                        ],
                        const SizedBox(height: 12),
                        if (expense && item != null) ...[
                          CategoryChips(
                            categories: categories,
                            selected: _category,
                            caption:
                                item.confidence >= 0.8 &&
                                        _category == item.suggestedCategoryId
                                    ? 'Category · Suggested'
                                    : null,
                            onChanged: (id) => setState(() => _category = id),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (accounts.isNotEmpty)
                          AccountChips(
                            label:
                                transfer
                                    ? 'From account'
                                    : expense
                                    ? 'Paid from'
                                    : 'Account',
                            accounts: accounts,
                            selected: _account,
                            onChanged: (id) => setState(() => _account = id),
                          ),
                        if (transfer && destinations.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          AccountChips(
                            label: 'To account',
                            accounts: destinations,
                            selected: _destination,
                            onChanged:
                                (id) => setState(() => _destination = id),
                          ),
                        ],
                        if (!expense &&
                            accountsAsync.hasValue &&
                            (accounts.isEmpty ||
                                (transfer && destinations.isEmpty)))
                          Text(
                            transfer
                                ? 'Add two accounts to transfer money.'
                                : 'Add an account first.',
                          ),
                        if (_direction == DetectedDirection.income)
                          LedgerFilters(
                            options: const {
                              'refund': 'Refund / Payback',
                              'income': 'Extra income',
                            },
                            selected: _source,
                            onChanged: (type) => setState(() => _source = type),
                          ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _note,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Note (optional)',
                          ),
                        ),
                        if (expense && item != null) ...[
                          for (final match in matches)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Already logged · ${match.expense.note ?? match.category.name}',
                              ),
                              subtitle: Text(
                                '${DateFormat('d MMM HH:mm').format(match.expense.date)} · Link without another debit',
                              ),
                              enabled: !_saving,
                              onTap: () async {
                                final repo = ref.read(
                                  pendingTransactionRepositoryProvider,
                                );
                                final messenger = ScaffoldMessenger.of(context);
                                setState(() => _saving = true);
                                try {
                                  await repo.matchExpense(
                                    item,
                                    _account!,
                                    match.expense.id,
                                    amountSen: effectiveSen,
                                  );
                                  if (messenger.mounted) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: const Text(
                                          'Linked existing expense',
                                        ),
                                        action: SnackBarAction(
                                          label: 'Undo',
                                          onPressed:
                                              () => repo.undoMatch(item.id),
                                        ),
                                      ),
                                    );
                                  }
                                } catch (_) {
                                  if (mounted) {
                                    setState(() {
                                      _saving = false;
                                      _error =
                                          'Check the entry. It may already be linked.';
                                    });
                                  }
                                }
                              },
                            ),
                          if (profile.hasValue &&
                              profile.value?.employmentType != 'intern')
                            _taxPreview(item),
                          if (item.canRemember)
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Remember category for “${item.merchant}”',
                              ),
                              value: _remember,
                              onChanged:
                                  (value) => setState(
                                    () => _remember = value ?? false,
                                  ),
                            ),
                        ],
                        if (accountsAsync.hasError ||
                            (expense &&
                                (categoriesAsync.hasError || profile.hasError)))
                          TextButton(
                            onPressed: () {
                              ref.invalidate(accountsStreamProvider);
                              ref.invalidate(categoriesStreamProvider);
                              ref.invalidate(userProfileStreamProvider);
                            },
                            child: const Text('Reload transaction options'),
                          ),
                        if (_error != null)
                          Text(_error!, style: TextStyle(color: colors.danger)),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: FilledButton(
                    onPressed: canSave && !_saving ? () => _save() : null,
                    child: Text(_saving ? 'Saving…' : action),
                  ),
                ),
                if (item != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: _saving ? null : () => _save(ignore: true),
                          child: const Text('Ignore'),
                        ),
                        TextButton(
                          onPressed: _saving ? null : widget.onSkip,
                          child: const Text('Skip'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _taxPreview(PendingTransactionData item) {
    final note = _note.text.trim();
    final match = LhdnTaxEngine.classifyTransaction(
      description: note.isEmpty ? item.merchant : note,
    );
    if (match.bucket == null || match.isExcludedWarn) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SurfaceCard(
        raised: true,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Include in tax relief'),
          subtitle: Text(
            'LHDN · ${match.subBucketTitle ?? match.bucket!.shortTitle}',
          ),
          value: _claim,
          onChanged: (value) => setState(() => _claim = value ?? false),
        ),
      ),
    );
  }
}

class _DetectedSummary extends StatelessWidget {
  const _DetectedSummary(
    this.item, {
    required this.displaySen,
    this.refreshingRate = false,
    this.onRefreshRate,
  });

  final PendingTransactionData item;
  final int displaySen;
  final bool refreshingRate;
  final VoidCallback? onRefreshRate;

  @override
  Widget build(BuildContext context) {
    final time = item.detectedAt;
    final day =
        DateUtils.isSameDay(time, DateTime.now())
            ? 'Today'
            : DateFormat('d MMM yyyy').format(time);
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    return SurfaceCard(
      raised: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(label: Text(item.sourceAppName)),
              if (item.isForeignCurrency)
                Chip(
                  avatar: const Icon(Icons.currency_exchange, size: 15),
                  label: Text(item.formattedOriginalAmount),
                ),
              Text(
                '$day · ${DateFormat('h:mm a').format(time)}',
                style: text.bodySmall,
              ),
            ],
          ),
          if (displaySen > 0)
            LedgerAmount(displaySen, primary: true)
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                refreshingRate
                    ? 'Fetching live MYR rate…'
                    : '${item.formattedOriginalAmount} (awaiting MYR rate)',
                style: text.titleLarge?.copyWith(color: colors.warning),
              ),
            ),
          if (item.isForeignCurrency)
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.formattedFxRate.isNotEmpty
                        ? [
                          item.formattedFxRate,
                          if (item.fxSource != null) item.fxSource!,
                        ].join(' · ')
                        : 'Tap refresh to fetch live ${item.originalCurrency} → MYR rate',
                    style: text.bodySmall?.copyWith(
                      color:
                          item.formattedFxRate.isNotEmpty
                              ? colors.textSecondary
                              : colors.warning,
                    ),
                  ),
                ),
                if (onRefreshRate != null)
                  IconButton(
                    tooltip: 'Refresh exchange rate',
                    visualDensity: VisualDensity.compact,
                    onPressed: refreshingRate ? null : onRefreshRate,
                    icon:
                        refreshingRate
                            ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Icon(Icons.refresh, size: 18),
                  ),
              ],
            ),
          Text(item.merchant, style: text.titleMedium),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Show notification text'),
            children: [
              Text(
                [
                  item.rawTitle,
                  item.rawText,
                ].where((s) => s.isNotEmpty).join('\n'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
