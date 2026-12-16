import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/ledger.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../core/widgets/transaction_chips.dart';
import '../../../data/providers/automation_providers.dart';
import '../../../data/providers/database_providers.dart';
import '../../../data/repositories/pending_transaction_repository.dart';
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
  late final _note = TextEditingController(text: widget.item?.merchant);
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

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save({bool ignore = false}) async {
    if (_saving) return;
    final item = widget.item;
    final amount = item?.amountSen ?? Money.tryParse(_amount.text)?.sen ?? 0;
    if (!ignore && amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final repository = ref.read(pendingTransactionRepositoryProvider);
    final accounts = ref.read(accountRepositoryProvider);
    final date = item?.detectedAt ?? DateTime.now();
    final note = _note.text.trim();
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
              note: note.isEmpty ? item.merchant : note,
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
    final amount = item == null ? '' : Money(item.amountSen).formatted;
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
                  _account != null &&
                  e.expense.accountId == _account &&
                  e.expense.amountSen == item.amountSen &&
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
      DetectedDirection.income => item == null ? 'Add money in' : 'Add $amount',
    };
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
                          _DetectedSummary(item),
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
                        ] else
                          TextField(
                            controller: _amount,
                            decoration: const InputDecoration(
                              labelText: 'Amount',
                              prefixText: 'RM ',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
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
  const _DetectedSummary(this.item);
  final PendingTransactionData item;

  @override
  Widget build(BuildContext context) {
    final time = item.detectedAt;
    final day =
        DateUtils.isSameDay(time, DateTime.now())
            ? 'Today'
            : DateFormat('d MMM yyyy').format(time);
    final text = Theme.of(context).textTheme;
    return SurfaceCard(
      raised: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(label: Text(item.sourceAppName)),
              Text(
                '$day · ${DateFormat('h:mm a').format(time)}',
                style: text.bodySmall,
              ),
            ],
          ),
          LedgerAmount(item.amountSen, primary: true),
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
