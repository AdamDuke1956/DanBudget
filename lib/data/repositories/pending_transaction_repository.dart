import 'package:drift/drift.dart';

import '../../core/utils/money.dart';
import '../../domain/engine/currency_catalog.dart';
import '../../domain/engine/lhdn_tax_engine.dart';
import '../../domain/engine/malaysian_bank_apps.dart';
import '../../domain/engine/notification_transaction_parser.dart';
import '../local/app_database.dart';
import '../services/exchange_rate_service.dart';
import 'account_repository.dart';
import 'expense_repository.dart';
import 'tax_repository.dart';

DateTime _date(QueryRow row, String column) =>
    DateTime.fromMillisecondsSinceEpoch(row.read<int>(column));

DateTime? _nullableDate(QueryRow row, String column) {
  final value = row.readNullable<int>(column);
  return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
}

class PendingTransactionData {
  final int id;
  final String dedupKey;
  final String sourcePackage;
  final String sourceAppName;
  final String rawTitle;
  final String rawText;
  final String merchant;
  final int amountSen;
  final String originalCurrency;
  final double? originalAmount;
  final double? fxRate;
  final DateTime? fxRateUpdatedAt;
  final String? fxSource;
  final DetectedDirection direction;
  final String suggestedCategoryId;
  final int? suggestedAccountId;
  final int? suggestedToAccountId;
  final double confidence;
  final DateTime detectedAt;

  PendingTransactionData.fromRow(QueryRow row)
    : id = row.read<int>('id'),
      dedupKey = row.read<String>('dedup_key'),
      sourcePackage = row.read<String>('source_package'),
      sourceAppName = row.read<String>('source_app_name'),
      rawTitle = row.read<String>('raw_title'),
      rawText = row.read<String>('raw_text'),
      merchant = row.read<String>('merchant'),
      amountSen = row.read<int>('amount_sen'),
      originalCurrency =
          row.data.containsKey('original_currency')
              ? (row.readNullable<String>('original_currency') ??
                  CurrencyCatalog.baseCurrency)
              : CurrencyCatalog.baseCurrency,
      originalAmount =
          row.data.containsKey('original_amount')
              ? row.readNullable<double>('original_amount')
              : null,
      fxRate =
          row.data.containsKey('fx_rate')
              ? row.readNullable<double>('fx_rate')
              : null,
      fxRateUpdatedAt =
          row.data.containsKey('fx_rate_updated_at')
              ? _nullableDate(row, 'fx_rate_updated_at')
              : null,
      fxSource =
          row.data.containsKey('fx_source')
              ? row.readNullable<String>('fx_source')
              : null,
      direction = DetectedDirection.values.byName(
        row.read<String>('direction'),
      ),
      suggestedCategoryId = row.read<String>('suggested_category_id'),
      suggestedAccountId = row.readNullable<int>('suggested_account_id'),
      suggestedToAccountId = row.readNullable<int>('suggested_to_account_id'),
      confidence = row.read<double>('confidence'),
      detectedAt = _date(row, 'detected_at');

  bool get isForeignCurrency =>
      originalCurrency != CurrencyCatalog.baseCurrency && originalAmount != null;

  bool get needsConversion => isForeignCurrency && amountSen <= 0;

  String get formattedOriginalAmount =>
      isForeignCurrency
          ? CurrencyCatalog.formatAmount(originalAmount!, originalCurrency)
          : Money(amountSen).formatted;

  String get formattedFxRate =>
      fxRate != null && fxRate! > 0
          ? CurrencyCatalog.formatRate(originalCurrency, fxRate!)
          : '';

  String get defaultNote =>
      isForeignCurrency
          ? CurrencyCatalog.appendForeignTag(
            merchant,
            currencyCode: originalCurrency,
            amount: originalAmount!,
          )
          : merchant;

  bool get canRemember =>
      direction == DetectedDirection.expense &&
      merchant != sourceAppName &&
      !merchant.startsWith('Reload ') &&
      NotificationTransactionParser.normalizeMerchantKey(merchant).isNotEmpty;
}

class MerchantRuleData {
  final String merchantKey;
  final String displayLabel;
  final String categoryId;
  final int? preferredAccountId;
  final DetectedDirection direction;
  final int usageCount;
  final DateTime updatedAt;

  MerchantRuleData.fromRow(QueryRow row)
    : merchantKey = row.read<String>('merchant_key'),
      displayLabel = row.read<String>('display_label'),
      categoryId = row.read<String>('category_id'),
      preferredAccountId = row.readNullable<int>('preferred_account_id'),
      direction = DetectedDirection.values.byName(
        row.read<String>('direction'),
      ),
      usageCount = row.read<int>('usage_count'),
      updatedAt = _date(row, 'updated_at');

  Map<String, Object?> toJson() => {
    'merchantKey': merchantKey,
    'displayLabel': displayLabel,
    'categoryId': categoryId,
    'preferredAccountId': preferredAccountId,
    'direction': direction.name,
    'usageCount': usageCount,
    'updatedAt': updatedAt.toIso8601String(),
  };
}

class AccountInflowData {
  final int id;
  final int amountSen;
  final int accountId;
  final String sourceType;
  final String? note;
  final DateTime date;
  final DateTime createdAt;

  AccountInflowData.fromRow(QueryRow row)
    : id = row.read<int>('id'),
      amountSen = row.read<int>('amount_sen'),
      accountId = row.read<int>('account_id'),
      sourceType = row.read<String>('source_type'),
      note = row.readNullable<String>('note'),
      date = _date(row, 'date'),
      createdAt = _date(row, 'created_at');

  Map<String, Object?> toJson() => {
    'id': id,
    'amountSen': amountSen,
    'accountId': accountId,
    'sourceType': sourceType,
    'note': note,
    'date': date.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
  };
}

class FrequentExpensePreset {
  final String categoryId;
  final String note;
  final int amountSen;
  final int? accountId;
  final int count;

  FrequentExpensePreset.fromRow(QueryRow row)
    : categoryId = row.read<String>('category_id'),
      note = row.read<String>('label'),
      amountSen = row.read<int>('amount_sen'),
      accountId = row.readNullable<int>('account_id'),
      count = row.read<int>('uses');
}

class PendingTransactionRepository {
  PendingTransactionRepository(this._db);
  final AppDatabase _db;

  // Drift defers these updates until commit, including writes by BackupService.
  void _changed(String table) => _db.notifyUpdates({TableUpdate(table)});

  Stream<T> _watch<T>(String table, Future<T> Function() read) {
    final updates = _db.tableUpdates(TableUpdateQuery.onTableName(table));
    return Stream<void>.multi((controller) {
      final subscription = updates.listen(
        (_) => controller.add(null),
        onError: controller.addError,
        onDone: controller.close,
      );
      controller.onCancel = subscription.cancel;
      controller.add(null);
    }).asyncMap((_) => read());
  }

  Stream<List<PendingTransactionData>> watchPendingTransactions() =>
      _watch('pending_transactions', () async {
        final rows =
            await _db.customSelect('''
          SELECT * FROM pending_transactions WHERE status = 'pending'
          ORDER BY detected_at DESC, id DESC
        ''').get();
        return rows.map(PendingTransactionData.fromRow).toList();
      });

  Stream<int> watchPendingCount() =>
      watchPendingTransactions().map((items) => items.length);

  Future<List<MerchantRuleData>> getAllMerchantRules() async {
    final rows =
        await _db.customSelect('''
      SELECT * FROM merchant_rules ORDER BY usage_count DESC, updated_at DESC
    ''').get();
    return rows.map(MerchantRuleData.fromRow).toList();
  }

  Stream<List<MerchantRuleData>> watchMerchantRules() =>
      _watch('merchant_rules', getAllMerchantRules);

  Future<Map<int, String>> getAllAccountPackageLinks() async {
    final rows =
        await _db.customSelect('''
      SELECT account_id, package_name FROM account_package_links
      INNER JOIN accounts ON accounts.id = account_id
    ''').get();
    return {
      for (final row in rows)
        row.read<int>('account_id'): row.read<String>('package_name'),
    };
  }

  Stream<Map<int, String>> watchAccountPackageLinks() =>
      _watch('account_package_links', getAllAccountPackageLinks);

  Future<List<AccountInflowData>> _inflows(int limit) async {
    final rows =
        await _db
            .customSelect(
              'SELECT * FROM account_inflows ORDER BY date DESC, id DESC LIMIT ?',
              variables: [Variable.withInt(limit)],
            )
            .get();
    return rows.map(AccountInflowData.fromRow).toList();
  }

  Future<List<AccountInflowData>> getAllInflows() => _inflows(-1);

  Stream<List<AccountInflowData>> watchRecentInflows({int limit = 50}) =>
      _watch('account_inflows', () => _inflows(limit));

  Stream<List<FrequentExpensePreset>> watchFrequentExpensePresets({
    int limit = 6,
  }) {
    // SQLite selects the account from the row with the maximum date.
    return _db
        .customSelect(
          '''
      SELECT category_id, COALESCE(note, '') AS label, amount_sen, account_id,
             COUNT(*) AS uses, MAX(date) AS last_used
      FROM expenses
      WHERE date >= ? AND is_commitment_payment = 0
      GROUP BY category_id, COALESCE(note, ''), amount_sen
      HAVING COUNT(*) >= 2
      ORDER BY uses DESC, last_used DESC LIMIT ?
    ''',
          variables: [
            Variable.withDateTime(
              DateTime.now().subtract(const Duration(days: 90)),
            ),
            Variable.withInt(limit),
          ],
          readsFrom: {_db.expensesTable},
        )
        .watch()
        .map((rows) => rows.map(FrequentExpensePreset.fromRow).toList());
  }

  Future<int> ingestCapturedNotifications(
    List<RawCapturedNotification> rawList, {
    ExchangeRateService? fxService,
  }) async {
    final candidates = NotificationTransactionParser.pairReloadTransfers(
      rawList
          .map(NotificationTransactionParser.parse)
          .whereType<ParsedNotificationCandidate>()
          .toList(),
    );
    if (candidates.isEmpty) return 0;

    // Fetch live FX quotes outside the SQLite write transaction so network I/O
    // never holds a database lock.
    final quotes = <String, FxQuote?>{};
    if (fxService != null) {
      final neededCurrencies = {
        for (final item in candidates)
          if (item.isForeignCurrency && item.amountSen <= 0) item.currencyCode,
      };
      for (final code in neededCurrencies) {
        quotes[code] = await fxService.getQuote(code);
      }
    }

    return _db.transaction(() async {
      final accounts = await AccountRepository(_db).getAccounts();
      final links = await getAllAccountPackageLinks();
      final rules = {
        for (final rule in await getAllMerchantRules()) rule.merchantKey: rule,
      };
      int? guess(String package) =>
          MalaysianBankApps.guessAccountId(accounts, links, package);

      var inserted = 0;
      final newTransfers = <String, int>{};
      for (final item in candidates) {
        final key = NotificationTransactionParser.normalizeMerchantKey(
          item.merchant,
        );
        final rule =
            item.direction == DetectedDirection.expense ? rules[key] : null;
        final preferred = rule?.preferredAccountId;
        var from =
            accounts.any((a) => a.id == preferred)
                ? preferred
                : guess(item.fromPackage);
        int? to;
        if (item.toPackage != null) {
          to = guess(item.toPackage!);
        } else if (item.direction == DetectedDirection.transfer &&
            MalaysianBankApps.byPackage(item.sourcePackage)?.accountType ==
                'ewallet') {
          // A standalone wallet reload names the destination, not the payer.
          to = from;
          from =
              accounts
                  .where((a) => a.type == 'bank' && a.id != to)
                  .firstOrNull
                  ?.id;
        }

        var resolvedSen = item.amountSen;
        double? fxRate = item.bankFxRate;
        int? fxUpdatedAtMs =
            item.bankFxRate != null
                ? item.detectedAt.millisecondsSinceEpoch
                : null;
        String? fxSource = item.bankFxRate != null ? 'Bank' : null;
        if (item.isForeignCurrency && resolvedSen <= 0) {
          final quote = quotes[item.currencyCode];
          if (quote != null && item.originalAmount != null) {
            resolvedSen = quote.convertToMyrSen(item.originalAmount!);
            fxRate = quote.myrPerUnit;
            fxUpdatedAtMs = quote.rateUpdatedAt.millisecondsSinceEpoch;
            fxSource = quote.sourceLabel;
          }
        }

        await _db.customStatement(
          '''
          INSERT OR IGNORE INTO pending_transactions (
            dedup_key, source_package, source_app_name, raw_title, raw_text,
            merchant, amount_sen, original_currency, original_amount,
            fx_rate, fx_rate_updated_at, fx_source, direction,
            suggested_category_id, suggested_account_id,
            suggested_to_account_id, confidence, detected_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
          [
            item.sampleId ?? item.dedupKey,
            item.sourcePackage,
            item.sourceAppName,
            item.rawTitle,
            item.rawText,
            item.merchant,
            resolvedSen,
            item.currencyCode,
            item.originalAmount,
            fxRate,
            fxUpdatedAtMs,
            fxSource,
            (rule?.direction ?? item.direction).name,
            rule?.categoryId ?? item.suggestedCategoryId,
            from,
            to == from ? null : to,
            rule == null ? item.confidence : 0.95,
            item.detectedAt.millisecondsSinceEpoch,
          ],
        );
        final change =
            await _db.customSelect('SELECT changes() AS n').getSingle();
        if (change.read<int>('n') == 0) continue;
        inserted++;
        if (!item.isForeignCurrency &&
            NotificationTransactionParser.duitNowRoute(
                  item.sourcePackage,
                  item.rawText,
                ) !=
                null) {
          newTransfers[item.sampleId ?? item.dedupKey] =
              item.detectedAt.millisecondsSinceEpoch;
        }
      }
      if (inserted > 0) _changed('pending_transactions');
      if (newTransfers.isEmpty) return inserted;
      return inserted - await _pairPendingTransfers(newTransfers, guess);
    });
  }

  /// Auto-converts any previously offline-captured foreign notifications that
  /// are still awaiting an MYR rate. Returns how many rows were updated.
  Future<int> refreshPendingForeignConversions(
    ExchangeRateService fxService,
  ) async {
    final rows =
        await _db.customSelect('''
      SELECT * FROM pending_transactions
      WHERE status = 'pending'
        AND original_currency != 'MYR'
        AND original_amount IS NOT NULL
        AND amount_sen <= 0
    ''').get();
    if (rows.isEmpty) return 0;
    final items = rows.map(PendingTransactionData.fromRow).toList();
    final quotes = <String, FxQuote?>{};
    for (final code in items.map((e) => e.originalCurrency).toSet()) {
      quotes[code] = await fxService.getQuote(code);
    }
    var updated = 0;
    await _db.transaction(() async {
      for (final item in items) {
        final quote = quotes[item.originalCurrency];
        if (quote == null || item.originalAmount == null) continue;
        final sen = quote.convertToMyrSen(item.originalAmount!);
        if (sen <= 0) continue;
        final count = await _db.customUpdate(
          '''
          UPDATE pending_transactions
          SET amount_sen = ?, fx_rate = ?, fx_rate_updated_at = ?, fx_source = ?
          WHERE id = ? AND status = 'pending' AND amount_sen <= 0
        ''',
          variables: [
            Variable.withInt(sen),
            Variable.withReal(quote.myrPerUnit),
            Variable.withInt(quote.rateUpdatedAt.millisecondsSinceEpoch),
            Variable.withString(quote.sourceLabel),
            Variable.withInt(item.id),
          ],
        );
        if (count > 0) updated++;
      }
    });
    if (updated > 0) _changed('pending_transactions');
    return updated;
  }

  /// Refreshes the live MYR conversion for a specific pending foreign transaction.
  Future<({FxQuote quote, int amountSen})?> refreshPendingTransactionRate(
    int pendingId,
    ExchangeRateService fxService, {
    bool forceRefresh = true,
  }) async {
    final row =
        await _db
            .customSelect(
              "SELECT * FROM pending_transactions WHERE id = ? AND status = 'pending'",
              variables: [Variable.withInt(pendingId)],
            )
            .getSingleOrNull();
    if (row == null) return null;
    final item = PendingTransactionData.fromRow(row);
    if (!item.isForeignCurrency) return null;
    final quote = await fxService.getQuote(
      item.originalCurrency,
      forceRefresh: forceRefresh,
    );
    if (quote == null) return null;
    final sen = quote.convertToMyrSen(item.originalAmount!);
    if (sen <= 0) return null;
    await _db.customStatement(
      '''
      UPDATE pending_transactions
      SET amount_sen = ?, fx_rate = ?, fx_rate_updated_at = ?, fx_source = ?
      WHERE id = ? AND status = 'pending'
    ''',
      [
        sen,
        quote.myrPerUnit,
        quote.rateUpdatedAt.millisecondsSinceEpoch,
        quote.sourceLabel,
        pendingId,
      ],
    );
    _changed('pending_transactions');
    return (quote: quote, amountSen: sen);
  }

  // Either side may arrive first, including in a previous foreground sync.
  // Keep both original dedup keys so replay cannot resurrect either alert.
  Future<int> _pairPendingTransfers(
    Map<String, int> added,
    int? Function(String) guess,
  ) async {
    const window = Duration(minutes: 3);
    final times = added.values.toList()..sort();
    // Look one extra window out to detect ambiguous matches for the other side.
    final margin = 2 * window.inMilliseconds;
    final rows =
        await _db
            .customSelect(
              """SELECT * FROM pending_transactions
         WHERE status = 'pending' AND direction IN ('expense', 'income')
           AND original_currency = 'MYR' AND amount_sen > 0
           AND detected_at BETWEEN ? AND ?""",
              variables: [
                Variable.withInt(times.first - margin),
                Variable.withInt(times.last + margin),
              ],
            )
            .get();
    final groups = <(String, int, bool), List<PendingTransactionData>>{};
    for (final row in rows) {
      final item = PendingTransactionData.fromRow(row);
      final route = NotificationTransactionParser.duitNowRoute(
        item.sourcePackage,
        item.rawText,
      );
      if (route == null) continue;
      final key = (route, item.amountSen, item.dedupKey.startsWith('sample:'));
      (groups[key] ??= []).add(item);
    }
    var paired = 0;
    for (final group in groups.values) {
      Iterable<PendingTransactionData> matches(PendingTransactionData item) =>
          group.where(
            (other) =>
                other.direction != item.direction &&
                other.sourcePackage != item.sourcePackage &&
                other.detectedAt.difference(item.detectedAt).abs() <= window,
          );
      for (final sent in group.where(
        (i) => i.direction == DetectedDirection.expense,
      )) {
        final receipts = matches(sent);
        if (receipts.length != 1) continue;
        final received = receipts.single;
        if (matches(received).length != 1 ||
            (!added.containsKey(sent.dedupKey) &&
                !added.containsKey(received.dedupKey))) {
          continue;
        }
        final from = guess(sent.sourcePackage);
        final to = guess(received.sourcePackage);
        await _db.customStatement(
          """UPDATE pending_transactions SET direction = 'transfer', merchant = ?,
             raw_text = ?, suggested_category_id = 'other', suggested_account_id = ?,
             suggested_to_account_id = ?, confidence = 0.9 WHERE id = ?""",
          [
            '${sent.sourceAppName} → ${received.sourceAppName}',
            '${sent.rawText}\n${received.rawTitle} · ${received.rawText}',
            from,
            to == from ? null : to,
            sent.id,
          ],
        );
        await _db.customStatement(
          "UPDATE pending_transactions SET status = 'paired' WHERE id = ?",
          [received.id],
        );
        paired++;
      }
    }
    return paired;
  }

  Future<void> _approve(
    int pendingId,
    int amountSen,
    Future<void> Function(PendingTransactionData) save,
  ) => _db.transaction(() async {
    final row =
        await _db
            .customSelect(
              "SELECT * FROM pending_transactions WHERE id = ? AND status = 'pending'",
              variables: [Variable.withInt(pendingId)],
            )
            .getSingle();
    final item = PendingTransactionData.fromRow(row);
    if (amountSen <= 0 ||
        (!item.isForeignCurrency && item.amountSen != amountSen)) {
      throw ArgumentError('Invalid transaction amount');
    }
    await save(item);
    await _db.customStatement(
      '''
      UPDATE pending_transactions
      SET status = 'approved', amount_sen = ?, resolved_at = ?
      WHERE id = ? AND status = 'pending'
    ''',
      [amountSen, DateTime.now().millisecondsSinceEpoch, pendingId],
    );
    _changed('pending_transactions');
  });

  Future<void> matchExpense(
    PendingTransactionData alert,
    int account,
    int expense, {
    int? amountSen,
  }) => _approve(alert.id, amountSen ?? alert.amountSen, (item) async {
    final targetSen = amountSen ?? item.amountSen;
    final e =
        await (_db.select(_db.expensesTable)
          ..where((e) => e.id.equals(expense))).getSingle();
    if (e.amountSen != targetSen ||
        e.accountId != account ||
        e.date.difference(item.detectedAt).abs() > const Duration(hours: 24)) {
      throw StateError('Check the account, amount and date');
    }
    await _db.customStatement('INSERT INTO alert_matches VALUES (?,?)', [
      item.id,
      expense,
    ]);
  });

  Future<void> undoMatch(int id) => _db.transaction(() async {
    final removed = await _db.customUpdate(
      'DELETE FROM alert_matches WHERE pending_id=?',
      variables: [Variable.withInt(id)],
    );
    if (removed == 1) {
      await _db.customStatement(
        "UPDATE pending_transactions SET status='pending',resolved_at=NULL WHERE id=?",
        [id],
      );
      _changed('pending_transactions');
    }
  });

  Future<void> approveAsExpense({
    required int pendingId,
    required int amountSen,
    required String categoryId,
    int? accountId,
    String? note,
    required DateTime date,
    bool claimTaxRelief = false,
    bool rememberMerchant = true,
    required ExpenseRepository expenseRepo,
    TaxRepository? taxRepo,
    bool isIntern = false,
  }) async {
    var claimAdded = false;
    await _approve(pendingId, amountSen, (item) async {
      if (accountId != null &&
          await AccountRepository(_db).getAccount(accountId) == null) {
        throw StateError('Account missing');
      }
      final expenseId = await expenseRepo.addExpense(
        amountSen: amountSen,
        categoryId: categoryId,
        accountId: accountId,
        note: note,
        date: date,
      );
      final description = note?.trim() ?? '';
      if (claimTaxRelief &&
          !isIntern &&
          taxRepo != null &&
          description.isNotEmpty) {
        final match = LhdnTaxEngine.classifyTransaction(
          description: description,
        );
        if (match.bucket != null && !match.isExcludedWarn) {
          await taxRepo.insertReceiptClaimInTransaction(
            TaxReceiptClaimData(
              id: 0,
              assessmentYear: date.year,
              expenseId: expenseId,
              title: description,
              amountSen: amountSen,
              bucket: match.bucket!,
              subBucketId: match.subBucketId,
              claimedDate: date,
            ),
          );
          claimAdded = true;
        }
      }
      if (rememberMerchant && item.canRemember) {
        final key = NotificationTransactionParser.normalizeMerchantKey(
          item.merchant,
        );
        await _db.customStatement(
          '''
          INSERT OR REPLACE INTO merchant_rules (
            merchant_key, display_label, category_id, preferred_account_id,
            direction, usage_count, updated_at
          ) VALUES (?, ?, ?, ?, 'expense',
            COALESCE((SELECT usage_count FROM merchant_rules WHERE merchant_key = ?), 0) + 1, ?)
        ''',
          [
            key,
            item.merchant,
            categoryId,
            accountId,
            key,
            DateTime.now().millisecondsSinceEpoch,
          ],
        );
        _changed('merchant_rules');
      }
    });
    if (claimAdded) taxRepo?.notifyChanged();
  }

  Future<void> approveAsTransfer({
    required int pendingId,
    required int fromAccountId,
    required int toAccountId,
    required int amountSen,
    String? note,
    required DateTime date,
    required AccountRepository accountRepo,
  }) => _approve(pendingId, amountSen, (_) async {
    await accountRepo.transferFunds(
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      amountSen: amountSen,
      note: note,
      date: date,
    );
  });

  Future<void> approveAsInflow({
    required int pendingId,
    required int amountSen,
    required int accountId,
    required String sourceType,
    String? note,
    required DateTime date,
    required AccountRepository accountRepo,
  }) => _approve(
    pendingId,
    amountSen,
    (_) => logManualInflow(
      amountSen: amountSen,
      accountId: accountId,
      sourceType: sourceType,
      note: note,
      date: date,
      accountRepo: accountRepo,
    ),
  );

  Future<void> logManualInflow({
    required int amountSen,
    required int accountId,
    required String sourceType,
    String? note,
    required DateTime date,
    required AccountRepository accountRepo,
  }) => _db.transaction(() async {
    if (amountSen <= 0 || !const {'refund', 'income'}.contains(sourceType)) {
      throw ArgumentError('Invalid inflow');
    }
    if (await accountRepo.getAccount(accountId) == null) {
      throw StateError('Account missing');
    }
    await _db.customStatement(
      '''
      INSERT INTO account_inflows (amount_sen, account_id, source_type, note, date, created_at)
      VALUES (?, ?, ?, ?, ?, ?)
    ''',
      [
        amountSen,
        accountId,
        sourceType,
        note,
        date.millisecondsSinceEpoch,
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
    await accountRepo.adjustBalance(accountId, amountSen);
    _changed('account_inflows');
  });

  Future<void> ignorePending(int pendingId) => _ignore(pendingId);

  Future<void> ignoreAllPending() => _ignore(null);

  Future<void> _ignore(int? id) async {
    await _db.customStatement(
      '''
      UPDATE pending_transactions SET status = 'ignored', resolved_at = ?
      WHERE status = 'pending' AND (? IS NULL OR id = ?)
    ''',
      [DateTime.now().millisecondsSinceEpoch, id, id],
    );
    _changed('pending_transactions');
  }

  Future<void> setAccountPackageLink(int accountId, String? packageName) async {
    if (packageName == null || packageName.isEmpty) {
      await _db.customStatement(
        'DELETE FROM account_package_links WHERE account_id = ?',
        [accountId],
      );
    } else {
      await _db.customStatement(
        '''
        INSERT OR REPLACE INTO account_package_links (account_id, package_name, updated_at)
        VALUES (?, ?, ?)
      ''',
        [accountId, packageName, DateTime.now().millisecondsSinceEpoch],
      );
    }
    _changed('account_package_links');
  }

  Future<void> deleteMerchantRule(String merchantKey) async {
    await _db.customStatement(
      'DELETE FROM merchant_rules WHERE merchant_key = ?',
      [merchantKey],
    );
    _changed('merchant_rules');
  }
}
