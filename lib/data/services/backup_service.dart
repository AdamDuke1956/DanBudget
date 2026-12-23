import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:drift/drift.dart';
import '../../domain/engine/commitment_classifier.dart';
import '../../domain/engine/employment_type.dart';
import '../local/app_database.dart';
import '../repositories/expense_repository.dart';
import '../repositories/pending_transaction_repository.dart';
import '../../domain/engine/notification_transaction_parser.dart';
import '../repositories/tax_repository.dart';

/// Result metadata returned by [BackupService.exportToBackupPayload].
class BackupExportPayload {
  final String jsonString;
  final int accountCount;
  final int transferCount;
  final int expenseCount;
  final int commitmentCount;
  final int checklistCount;
  final int dailyPlanCount;
  final int taxProfileCount;
  final int taxClaimCount;

  const BackupExportPayload({
    required this.jsonString,
    required this.accountCount,
    required this.transferCount,
    required this.expenseCount,
    required this.commitmentCount,
    required this.checklistCount,
    required this.dailyPlanCount,
    required this.taxProfileCount,
    required this.taxClaimCount,
  });
}

/// Handles complete, atomic local JSON backup and restore across all DanBudget tables.
abstract final class BackupService {
  static Future<String> version() async {
    final manifest = await rootBundle.loadString('pubspec.yaml');
    return RegExp(
      r'^version:\s*([^\s]+)',
      multiLine: true,
    ).firstMatch(manifest)!.group(1)!;
  }

  // Only these known columns may be imported. The device's last-save time and
  // notification inbox are intentionally excluded from portable data.
  static const _tables = {
    'planning': [
      'id',
      'needs_balance',
      'savings_target',
      'savings_updated',
      'regular_date',
      'moved_date',
    ],
    'payment_history': [
      'expense_id',
      'months_before',
      'balance_before',
      'months_after',
    ],
    'balance_changes': ['account_id', 'delta', 'balance', 'reason', 'recorded'],
    'cycle_dues': ['start', 'commitment_id', 'scheduled'],
    'cycle_plans': ['start', 'flexible', 'category', 'amount'],
    'refund_links': ['inflow_id', 'expense_id'],
  };

  static Map<String, dynamic> inspect(String text) {
    final data = jsonDecode(text);
    if (data is! Map<String, dynamic> ||
        data['appName'] != 'DanBudget' ||
        data['profile'] is! Map ||
        data['accounts'] is! List ||
        data['expenses'] is! List ||
        data['commitments'] is! List ||
        (data['schemaVersion'] ?? 0) > 10) {
      throw const FormatException('Expected a complete DanBudget backup.');
    }
    for (final key in [
      'accounts',
      'expenses',
      'commitments',
      'taxReceiptClaims',
      ..._tables.keys,
    ]) {
      if (data.containsKey(key) &&
          (data[key] is! List || (data[key] as List).any((e) => e is! Map))) {
        throw FormatException('Invalid $key');
      }
    }
    if ((data['schemaVersion'] ?? 0) >= 9 &&
        (_tables.keys.any((key) => !data.containsKey(key)) ||
            data['planning'].length != 1)) {
      throw const FormatException('Incomplete planning data.');
    }
    final payday = data['profile']['paydayDayOfMonth'];
    if (payday != null && (payday is! int || payday < 1 || payday > 31)) {
      throw const FormatException('Invalid payday');
    }
    for (final item in data['commitments']) {
      final day = item['dueDayOfMonth'];
      if (day != null && (day is! int || day < 1 || day > 31)) {
        throw const FormatException('Invalid due date');
      }
      if (item.containsKey('firstDueDate') && item['firstDueDate'] != null) {
        final raw = item['firstDueDate'];
        if (raw is! String || DateTime.tryParse(raw) == null) {
          throw const FormatException('Invalid first payment date');
        }
      }
    }
    if ((data['schemaVersion'] ?? 0) >= 9) {
      final settings = data['planning'].single;
      if (settings['id'] != 1 || ![0, 1].contains(settings['needs_balance'])) {
        throw const FormatException('Invalid settings');
      }
      for (final key in ['regular_date', 'moved_date', 'savings_updated']) {
        final value = settings[key];
        if (value != null &&
            (value is! int || value.abs() > 8640000000000000)) {
          throw const FormatException('Invalid planning date');
        }
      }
      for (final row in data['cycle_plans']) {
        if (row['category'] != null && row['amount'] is! int) {
          throw const FormatException('Invalid category limit');
        }
      }
    }
    return data;
  }

  /// Exports the full local database state as formatted JSON.
  static Future<BackupExportPayload> exportToBackupPayload(
    AppDatabase db, {
    TaxRepository? taxRepo,
    String? buildVersion,
  }) => db.transaction(() async {
    final profile =
        await (db.select(db.userProfileTable)..limit(1)).getSingleOrNull();
    final accounts =
        await (db.select(db.accountsTable)
          ..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final transfers =
        await (db.select(db.accountTransfersTable)
          ..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final expenses = await ExpenseRepository(db).getAllExpenses();
    final commitments =
        await (db.select(db.commitmentsTable)
          ..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final checklist =
        await (db.select(db.checklistItemsTable)
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();
    final dailyPlans =
        await (db.select(db.dailySpendingPlansTable)
          ..orderBy([(t) => OrderingTerm.asc(t.date)])).get();

    final effectiveTaxRepo = taxRepo ?? TaxRepository(db);
    final taxProfiles = await effectiveTaxRepo.getAllProfiles();
    final taxClaims = await effectiveTaxRepo.getAllReceiptClaims();
    final automation = PendingTransactionRepository(db);
    final rules = await automation.getAllMerchantRules();
    final links = await automation.getAllAccountPackageLinks();
    final inflows = await automation.getAllInflows();

    final data = <String, dynamic>{
      'exportedAt': DateTime.now().toIso8601String(),
      if (buildVersion != null) 'version': buildVersion,
      for (final table in _tables.keys)
        table:
            (await db.customSelect('SELECT * FROM $table').get())
                .map((r) => r.data)
                .toList(),
      'schemaVersion': db.schemaVersion,
      'appName': 'DanBudget',
      if (profile != null)
        'profile': {
          'name': profile.name,
          'isOnboarded': profile.isOnboarded,
          'employmentType': profile.employmentType,
          'grossSalarySen': profile.grossSalarySen,
          'fixedAllowanceSen': profile.fixedAllowanceSen,
          'epfRate': profile.epfRate,
          'hasSocso': profile.hasSocso,
          'hasEis': profile.hasEis,
          'isEpfVoluntaryExcess': profile.isEpfVoluntaryExcess,
          'paydayDayOfMonth': profile.paydayDayOfMonth,
          'emergencyFundMonthsTarget': profile.emergencyFundMonthsTarget,
          'currentSavingsSen': profile.currentSavingsSen,
          'biometricLockEnabled': profile.biometricLockEnabled,
          'aiAdviceEnabled': profile.aiAdviceEnabled,
          'budgetPreset': profile.budgetPreset,
          'customNeedsRatio': profile.customNeedsRatio,
          'customWantsRatio': profile.customWantsRatio,
          'customSavingsRatio': profile.customSavingsRatio,
          'customGivingRatio': profile.customGivingRatio,
          'workdaysOnlySafeToSpend': profile.workdaysOnlySafeToSpend,
          'defaultWorkdayTargetSen': profile.defaultWorkdayTargetSen,
          'defaultWeekendTargetSen': profile.defaultWeekendTargetSen,
          'updatedAt': profile.updatedAt.toIso8601String(),
        },
      'accounts':
          accounts
              .map(
                (a) => {
                  'id': a.id,
                  'name': a.name,
                  'type': a.type,
                  'balanceSen': a.balanceSen,
                  'icon': a.icon,
                  'colorHex': a.colorHex,
                  'isDefault': a.isDefault,
                  'isLiquidOnHand': a.isLiquidOnHand,
                  'updatedAt': a.updatedAt.toIso8601String(),
                },
              )
              .toList(),
      'accountTransfers':
          transfers
              .map(
                (t) => {
                  'id': t.id,
                  'fromAccountId': t.fromAccountId,
                  'toAccountId': t.toAccountId,
                  'amountSen': t.amountSen,
                  'date': t.date.toIso8601String(),
                  'note': t.note,
                  'createdAt': t.createdAt.toIso8601String(),
                },
              )
              .toList(),
      'expenses':
          expenses
              .map(
                (e) => {
                  'id': e.expense.id,
                  'amountSen': e.expense.amountSen,
                  'category': e.category.name,
                  'categoryId': e.expense.categoryId,
                  'date': e.expense.date.toIso8601String(),
                  'note': e.expense.note,
                  'isCommitment': e.expense.isCommitmentPayment,
                  'commitmentId': e.expense.commitmentId,
                  'accountId': e.expense.accountId,
                  'createdAt': e.expense.createdAt.toIso8601String(),
                },
              )
              .toList(),
      'commitments':
          commitments
              .map(
                (c) => {
                  'id': c.id,
                  'title': c.title,
                  'type': c.type,
                  'totalAmountSen': c.totalAmountSen,
                  'monthlyPaymentSen': c.monthlyPaymentSen,
                  'remainingAmountSen': c.remainingAmountSen,
                  'interestRateAnnual': c.interestRateAnnual,
                  'totalTenureMonths': c.totalTenureMonths,
                  'remainingTenureMonths': c.remainingTenureMonths,
                  'dueDayOfMonth': c.dueDayOfMonth,
                  'firstDueDate': c.firstDueDate?.toIso8601String(),
                  'isActive': c.isActive,
                  'createdAt': c.createdAt.toIso8601String(),
                },
              )
              .toList(),
      'checklist':
          checklist
              .map(
                (i) => {
                  'id': i.id,
                  'title': i.title,
                  'description': i.description,
                  'category': i.category,
                  'isCompleted': i.isCompleted,
                  'completedAt': i.completedAt?.toIso8601String(),
                  'targetDate': i.targetDate?.toIso8601String(),
                  'sortOrder': i.sortOrder,
                },
              )
              .toList(),
      'dailySpendingPlans':
          dailyPlans
              .map(
                (p) => {
                  'id': p.id,
                  'date': p.date.toIso8601String(),
                  'targetAmountSen': p.targetAmountSen,
                  'whatToSpendOn': p.whatToSpendOn,
                  'reason': p.reason,
                  'isWorkday': p.isWorkday,
                  'updatedAt': p.updatedAt.toIso8601String(),
                },
              )
              .toList(),
      'taxProfiles': taxProfiles.map((p) => p.toJson()).toList(),
      'taxReceiptClaims': taxClaims.map((c) => c.toJson()).toList(),
      'merchantRules': rules.map((rule) => rule.toJson()).toList(),
      'accountPackageLinks': [
        for (final link in links.entries)
          {'accountId': link.key, 'packageName': link.value},
      ],
      'accountInflows': inflows.map((item) => item.toJson()).toList(),
    };

    return BackupExportPayload(
      jsonString: const JsonEncoder.withIndent('  ').convert(data),
      accountCount: accounts.length,
      transferCount: transfers.length,
      expenseCount: expenses.length,
      commitmentCount: commitments.length,
      checklistCount: checklist.length,
      dailyPlanCount: dailyPlans.length,
      taxProfileCount: taxProfiles.length,
      taxClaimCount: taxClaims.length,
    );
  });

  /// Restores a JSON backup atomically inside a single database transaction.
  ///
  /// Any parsing or constraint error rolls back all changes (including tax tables)
  /// so partial failures never wipe existing data.
  static Future<void> restoreFromJson(
    AppDatabase db,
    String jsonText, {
    TaxRepository? taxRepo,
  }) async {
    final dynamic decoded = inspect(jsonText);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid backup format: root must be a JSON object.',
      );
    }
    if (decoded['appName'] != null && decoded['appName'] != 'DanBudget') {
      throw const FormatException(
        'Unsupported backup file: expected a DanBudget backup.',
      );
    }
    if (decoded.containsKey('profile') &&
        decoded['profile'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid profile in backup.');
    }
    for (final section in const [
      'accounts',
      'accountTransfers',
      'expenses',
      'commitments',
      'checklist',
      'dailySpendingPlans',
      'taxProfiles',
      'taxReceiptClaims',
      'merchantRules',
      'accountPackageLinks',
      'accountInflows',
    ]) {
      if (decoded.containsKey(section) && decoded[section] is! List) {
        throw FormatException('Invalid $section in backup.');
      }
    }

    await db.ensureTaxTables();
    await db.ensureAutomationTables();
    final effectiveTaxRepo = taxRepo ?? TaxRepository(db);

    await db.transaction(() async {
      // 1. User Profile
      if (decoded['profile'] is Map<String, dynamic>) {
        final p = decoded['profile'] as Map<String, dynamic>;
        final profileQuery = db.select(db.userProfileTable)
          ..where((t) => t.id.equals(1));
        final current = await profileQuery.getSingleOrNull();
        final empStorage =
            p['employmentType'] != null
                ? EmploymentType.fromStorage(
                  p['employmentType'] as String?,
                ).storageValue
                : current?.employmentType ??
                    EmploymentType.fullTime.storageValue;
        final isIntern = empStorage == EmploymentType.intern.storageValue;

        final companion = UserProfileTableCompanion(
          name: Value((p['name'] as String?) ?? ''),
          isOnboarded: Value((p['isOnboarded'] as bool?) ?? true),
          employmentType: Value(empStorage),
          grossSalarySen: Value(
            (p['grossSalarySen'] as num?)?.toInt() ?? 300000,
          ),
          fixedAllowanceSen: Value(
            (p['fixedAllowanceSen'] as num?)?.toInt() ?? 0,
          ),
          epfRate: Value(
            (p['epfRate'] as num?)?.toDouble() ??
                current?.epfRate ??
                (isIntern ? 0.0 : 0.11),
          ),
          hasSocso: Value(
            (p['hasSocso'] as bool?) ?? current?.hasSocso ?? !isIntern,
          ),
          hasEis: Value((p['hasEis'] as bool?) ?? current?.hasEis ?? !isIntern),
          isEpfVoluntaryExcess: Value(
            (p['isEpfVoluntaryExcess'] as bool?) ??
                current?.isEpfVoluntaryExcess ??
                false,
          ),
          paydayDayOfMonth: Value(
            (p['paydayDayOfMonth'] as num?)?.toInt() ?? 25,
          ),
          emergencyFundMonthsTarget: Value(
            (p['emergencyFundMonthsTarget'] as num?)?.toInt() ??
                current?.emergencyFundMonthsTarget ??
                3,
          ),
          currentSavingsSen: Value(
            (p['currentSavingsSen'] as num?)?.toInt() ?? 0,
          ),
          biometricLockEnabled: Value(
            (p['biometricLockEnabled'] as bool?) ??
                current?.biometricLockEnabled ??
                false,
          ),
          aiAdviceEnabled: Value(
            (p['aiAdviceEnabled'] as bool?) ?? current?.aiAdviceEnabled ?? true,
          ),
          budgetPreset: Value(
            (p['budgetPreset'] as String?) ??
                current?.budgetPreset ??
                'recommended',
          ),
          customNeedsRatio:
              p.containsKey('customNeedsRatio')
                  ? Value((p['customNeedsRatio'] as num?)?.toDouble())
                  : const Value.absent(),
          customWantsRatio:
              p.containsKey('customWantsRatio')
                  ? Value((p['customWantsRatio'] as num?)?.toDouble())
                  : const Value.absent(),
          customSavingsRatio:
              p.containsKey('customSavingsRatio')
                  ? Value((p['customSavingsRatio'] as num?)?.toDouble())
                  : const Value.absent(),
          customGivingRatio:
              p.containsKey('customGivingRatio')
                  ? Value((p['customGivingRatio'] as num?)?.toDouble())
                  : const Value.absent(),
          workdaysOnlySafeToSpend: Value(
            (p['workdaysOnlySafeToSpend'] as bool?) ??
                current?.workdaysOnlySafeToSpend ??
                false,
          ),
          defaultWorkdayTargetSen: Value(
            (p['defaultWorkdayTargetSen'] as num?)?.toInt() ??
                current?.defaultWorkdayTargetSen ??
                1000,
          ),
          defaultWeekendTargetSen: Value(
            (p['defaultWeekendTargetSen'] as num?)?.toInt() ??
                current?.defaultWeekendTargetSen ??
                2000,
          ),
          updatedAt: Value(
            _parseOptionalDate(p['updatedAt'] as String?) ?? DateTime.now(),
          ),
        );

        final updated = await (db.update(db.userProfileTable)
          ..where((t) => t.id.equals(1))).write(companion);
        if (updated == 0) {
          await db
              .into(db.userProfileTable)
              .insert(companion.copyWith(id: const Value(1)));
        }
      }

      final hasAccounts = decoded['accounts'] is List;
      final hasTransfers = decoded['accountTransfers'] is List;
      final hasCommitments = decoded['commitments'] is List;
      final hasExpenses = decoded['expenses'] is List;

      // Clear child tables before parent tables to preserve referential integrity.
      if (hasTransfers || hasAccounts) {
        await db.delete(db.accountTransfersTable).go();
      }
      if (hasExpenses) {
        await db.delete(db.expensesTable).go();
      } else {
        if (hasAccounts) {
          await db
              .update(db.expensesTable)
              .write(const ExpensesTableCompanion(accountId: Value(null)));
        }
        if (hasCommitments) {
          await db
              .update(db.expensesTable)
              .write(const ExpensesTableCompanion(commitmentId: Value(null)));
        }
      }
      if (hasCommitments) {
        await db.delete(db.commitmentsTable).go();
      }
      if (hasAccounts) {
        await db.delete(db.accountsTable).go();
      }

      // 2. Accounts
      final Map<int, int> accountIdMap = {};
      if (hasAccounts) {
        for (final item in decoded['accounts'] as List) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException('Invalid account entry in backup.');
          }
          final rawId = (item['id'] as num?)?.toInt();
          final updatedAt =
              item['updatedAt'] != null
                  ? (DateTime.tryParse(item['updatedAt'] as String) ??
                      DateTime.now())
                  : DateTime.now();

          final insertedId = await db
              .into(db.accountsTable)
              .insert(
                AccountsTableCompanion.insert(
                  id: rawId != null ? Value(rawId) : const Value.absent(),
                  name: item['name'] as String,
                  type: Value((item['type'] as String?) ?? 'bank'),
                  balanceSen: Value((item['balanceSen'] as num?)?.toInt() ?? 0),
                  icon: Value((item['icon'] as String?) ?? '🏦'),
                  colorHex: Value(
                    (item['colorHex'] as num?)?.toInt() ?? 0xFF00B074,
                  ),
                  isDefault: Value((item['isDefault'] as bool?) ?? false),
                  isLiquidOnHand: Value(
                    (item['isLiquidOnHand'] as bool?) ?? true,
                  ),
                  updatedAt: Value(updatedAt),
                ),
              );
          if (rawId != null) {
            accountIdMap[rawId] = insertedId;
          }
        }
      }

      final validAccountIds =
          (await db.select(db.accountsTable).get()).map((a) => a.id).toSet();

      await _restoreAutomation(db, decoded, accountIdMap, validAccountIds);

      // 3. Account Transfers
      if (hasTransfers) {
        for (final item in decoded['accountTransfers'] as List) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException(
              'Invalid account transfer entry in backup.',
            );
          }
          final rawFrom = (item['fromAccountId'] as num?)?.toInt();
          final rawTo = (item['toAccountId'] as num?)?.toInt();
          if (rawFrom == null || rawTo == null) {
            throw const FormatException(
              'Account transfer missing source or destination account.',
            );
          }
          final fromId = accountIdMap[rawFrom] ?? rawFrom;
          final toId = accountIdMap[rawTo] ?? rawTo;
          if (!validAccountIds.contains(fromId) ||
              !validAccountIds.contains(toId)) {
            throw const FormatException(
              'Account transfer references a missing account.',
            );
          }

          final rawId = (item['id'] as num?)?.toInt();
          final date =
              item['date'] != null
                  ? (DateTime.tryParse(item['date'] as String) ??
                      DateTime.now())
                  : DateTime.now();
          final createdAt =
              item['createdAt'] != null
                  ? (DateTime.tryParse(item['createdAt'] as String) ?? date)
                  : date;

          await db
              .into(db.accountTransfersTable)
              .insert(
                AccountTransfersTableCompanion.insert(
                  id: rawId != null ? Value(rawId) : const Value.absent(),
                  fromAccountId: fromId,
                  toAccountId: toId,
                  amountSen: (item['amountSen'] as num).toInt(),
                  date: Value(date),
                  note: Value(item['note'] as String?),
                  createdAt: Value(createdAt),
                ),
              );
        }
      }

      // 4. Commitments
      final Map<int, int> commitmentIdMap = {};
      if (hasCommitments) {
        for (final item in decoded['commitments'] as List) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException('Invalid commitment entry in backup.');
          }
          final rawId = (item['id'] as num?)?.toInt();
          final remaining = (item['remainingAmountSen'] as num?)?.toInt() ?? 0;
          final createdAt =
              item['createdAt'] != null
                  ? (DateTime.tryParse(item['createdAt'] as String) ??
                      DateTime.now())
                  : DateTime.now();
          final title = (item['title'] as String?) ?? 'Commitment';
          final rawType = (item['type'] as String?) ?? 'other';
          final normalizeToBill =
              CommitmentClassifier.isRecurringBillType(rawType) ||
              (rawType.trim().toLowerCase() == 'other' &&
                  CommitmentClassifier.isLikelyRecurringNecessity(title));

          final insertedId = await db
              .into(db.commitmentsTable)
              .insert(
                CommitmentsTableCompanion.insert(
                  id: rawId != null ? Value(rawId) : const Value.absent(),
                  title: title,
                  type: normalizeToBill ? 'bill' : rawType,
                  totalAmountSen:
                      normalizeToBill
                          ? 0
                          : ((item['totalAmountSen'] as num?)?.toInt() ??
                              remaining),
                  monthlyPaymentSen:
                      (item['monthlyPaymentSen'] as num?)?.toInt() ?? 0,
                  remainingAmountSen: normalizeToBill ? 0 : remaining,
                  interestRateAnnual: Value(
                    normalizeToBill
                        ? 0.0
                        : ((item['interestRateAnnual'] as num?)?.toDouble() ??
                            0.0),
                  ),
                  totalTenureMonths: Value(
                    normalizeToBill
                        ? 0
                        : ((item['totalTenureMonths'] as num?)?.toInt() ?? 12),
                  ),
                  remainingTenureMonths: Value(
                    normalizeToBill
                        ? 0
                        : ((item['remainingTenureMonths'] as num?)?.toInt() ??
                            1),
                  ),
                  dueDayOfMonth: Value(
                    (item['dueDayOfMonth'] as num?)?.toInt() ?? 1,
                  ),
                  firstDueDate: Value(
                    item['firstDueDate'] is String
                        ? DateTime.tryParse(item['firstDueDate'] as String)
                        : null,
                  ),
                  isActive: Value((item['isActive'] as bool?) ?? true),
                  createdAt: Value(createdAt),
                ),
              );
          if (rawId != null) {
            commitmentIdMap[rawId] = insertedId;
          }
        }
      }

      final validCommitmentIds =
          (await db.select(db.commitmentsTable).get()).map((c) => c.id).toSet();

      // 5. Expenses
      final Map<int, int> expenseIdMap = {};
      if (hasExpenses) {
        final categories = await db.select(db.expenseCategoriesTable).get();
        final catById = {for (final c in categories) c.id: c.id};
        final catByName = {
          for (final c in categories) c.name.toLowerCase(): c.id,
          if (catById.containsKey('giving'))
            'family & giving (mak ayah)': 'giving',
        };
        final defaultCatId =
            categories.isNotEmpty ? categories.first.id : 'food';

        for (final item in decoded['expenses'] as List) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException('Invalid expense entry in backup.');
          }
          final rawId = (item['id'] as num?)?.toInt();
          final rawCatId = item['categoryId'] as String?;
          final catName = (item['category'] as String?)?.toLowerCase() ?? '';
          final categoryId =
              (rawCatId != null && catById.containsKey(rawCatId))
                  ? rawCatId
                  : (catByName[catName] ?? defaultCatId);

          final date =
              item['date'] != null
                  ? (DateTime.tryParse(item['date'] as String) ??
                      DateTime.now())
                  : DateTime.now();
          final createdAt =
              item['createdAt'] != null
                  ? (DateTime.tryParse(item['createdAt'] as String) ?? date)
                  : date;

          final rawAccountId = (item['accountId'] as num?)?.toInt();
          int? resolvedAccountId;
          if (rawAccountId != null) {
            final mapped = accountIdMap[rawAccountId] ?? rawAccountId;
            if (validAccountIds.contains(mapped)) {
              resolvedAccountId = mapped;
            }
          }

          final rawCommitmentId = (item['commitmentId'] as num?)?.toInt();
          int? resolvedCommitmentId;
          if (rawCommitmentId != null) {
            final mapped = commitmentIdMap[rawCommitmentId] ?? rawCommitmentId;
            if (validCommitmentIds.contains(mapped)) {
              resolvedCommitmentId = mapped;
            }
          }

          final insertedId = await db
              .into(db.expensesTable)
              .insert(
                ExpensesTableCompanion.insert(
                  id: rawId != null ? Value(rawId) : const Value.absent(),
                  amountSen: (item['amountSen'] as num?)?.toInt() ?? 0,
                  categoryId: categoryId,
                  date: date,
                  note: Value(item['note'] as String?),
                  isCommitmentPayment: Value(
                    (item['isCommitment'] as bool?) ?? false,
                  ),
                  commitmentId: Value(resolvedCommitmentId),
                  accountId: Value(resolvedAccountId),
                  createdAt: Value(createdAt),
                ),
              );
          if (rawId != null) {
            expenseIdMap[rawId] = insertedId;
          }
        }
      }

      // 6. Daily Spending Plans
      if (decoded['dailySpendingPlans'] is List) {
        await db.delete(db.dailySpendingPlansTable).go();
        for (final item in decoded['dailySpendingPlans'] as List) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException('Invalid daily plan entry in backup.');
          }
          final rawId = (item['id'] as num?)?.toInt();
          final dateStr = item['date'] as String?;
          final parsedDate =
              dateStr != null ? DateTime.tryParse(dateStr) : null;
          if (parsedDate == null) {
            throw const FormatException('Daily plan missing valid date.');
          }
          final updatedAt =
              item['updatedAt'] != null
                  ? (DateTime.tryParse(item['updatedAt'] as String) ??
                      DateTime.now())
                  : DateTime.now();

          await db
              .into(db.dailySpendingPlansTable)
              .insert(
                DailySpendingPlansTableCompanion.insert(
                  id: rawId != null ? Value(rawId) : const Value.absent(),
                  date: parsedDate,
                  targetAmountSen: Value(
                    (item['targetAmountSen'] as num?)?.toInt() ?? 0,
                  ),
                  whatToSpendOn: Value(item['whatToSpendOn'] as String?),
                  reason: Value(item['reason'] as String?),
                  isWorkday: Value((item['isWorkday'] as bool?) ?? false),
                  updatedAt: Value(updatedAt),
                ),
              );
        }
      }

      // 7. Checklist
      if (decoded['checklist'] is List) {
        for (final item in decoded['checklist'] as List) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException('Invalid checklist entry in backup.');
          }
          if (item['id'] == null) continue;
          final id = item['id'].toString();
          final isCompleted = (item['isCompleted'] as bool?) ?? false;
          final completedAt =
              item.containsKey('completedAt')
                  ? _parseOptionalDate(item['completedAt'] as String?)
                  : (isCompleted ? DateTime.now() : null);
          final hasTargetDate = item.containsKey('targetDate');
          final targetDate = _parseOptionalDate(item['targetDate'] as String?);

          final existing =
              await (db.select(db.checklistItemsTable)
                ..where((t) => t.id.equals(id))).getSingleOrNull();

          if (existing != null) {
            await (db.update(db.checklistItemsTable)
              ..where((t) => t.id.equals(id))).write(
              ChecklistItemsTableCompanion(
                title:
                    item['title'] != null
                        ? Value(item['title'] as String)
                        : const Value.absent(),
                description:
                    item['description'] != null
                        ? Value(item['description'] as String)
                        : const Value.absent(),
                category:
                    item['category'] != null
                        ? Value(item['category'] as String)
                        : const Value.absent(),
                isCompleted: Value(isCompleted),
                completedAt: Value(completedAt),
                targetDate:
                    hasTargetDate ? Value(targetDate) : const Value.absent(),
                sortOrder:
                    item['sortOrder'] != null
                        ? Value((item['sortOrder'] as num).toInt())
                        : const Value.absent(),
              ),
            );
          } else {
            await db
                .into(db.checklistItemsTable)
                .insert(
                  ChecklistItemsTableCompanion.insert(
                    id: id,
                    title: (item['title'] as String?) ?? 'Checklist Goal',
                    description: (item['description'] as String?) ?? '',
                    category: (item['category'] as String?) ?? 'banking',
                    isCompleted: Value(isCompleted),
                    completedAt: Value(completedAt),
                    targetDate: Value(targetDate),
                    sortOrder: Value(
                      (item['sortOrder'] as num?)?.toInt() ?? 99,
                    ),
                  ),
                );
          }
        }
      }

      await db.customStatement('DELETE FROM alert_matches');
      for (final entry in _tables.entries) {
        final columns = entry.value;
        await db.customStatement('DELETE FROM ${entry.key}');
        for (final row in (decoded[entry.key] as List? ?? const [])) {
          final values = <Object?>[for (final col in columns) row[col]];
          for (final col in columns) {
            final value = row[col];
            if (value != null &&
                ((col == 'reason' || col == 'category')
                    ? value is! String
                    : value is! int)) {
              throw FormatException('Invalid $col');
            }
            if (col == 'expense_id' && !expenseIdMap.containsKey(value)) {
              throw const FormatException('Missing expense');
            }
            if (col == 'account_id' && !validAccountIds.contains(value)) {
              throw const FormatException('Missing account');
            }
          }
          await db.customStatement(
            'INSERT INTO ${entry.key} (${columns.join(',')}) VALUES (${columns.map((_) => '?').join(',')})',
            values,
          );
        }
      }
      await db.customStatement(
        'INSERT OR IGNORE INTO planning (id) VALUES (1)',
      );
      db.notifyUpdates({
        TableUpdate.onTable(db.userProfileTable),
        TableUpdate.onTable(db.accountsTable),
      });
      // 8. Tax Profiles & Receipt Claims (atomic inside the same transaction)
      if (decoded['taxProfiles'] is List ||
          decoded['taxReceiptClaims'] is List) {
        await effectiveTaxRepo.clearAllTaxDataInTransaction();

        if (decoded['taxProfiles'] is List) {
          for (final item in decoded['taxProfiles'] as List) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException(
                'Invalid tax profile entry in backup.',
              );
            }
            await effectiveTaxRepo.upsertProfileInTransaction(
              TaxYearProfileData.fromJson(item),
            );
          }
        }

        if (decoded['taxReceiptClaims'] is List) {
          for (final item in decoded['taxReceiptClaims'] as List) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException(
                'Invalid tax receipt claim entry in backup.',
              );
            }
            final claim = TaxReceiptClaimData.fromJson(item);
            final mappedExpenseId =
                claim.expenseId != null
                    ? (expenseIdMap[claim.expenseId!] ?? claim.expenseId)
                    : null;
            await effectiveTaxRepo.insertReceiptClaimInTransaction(
              claim,
              overrideExpenseId: mappedExpenseId,
            );
          }
        }
      }
    });

    effectiveTaxRepo.notifyChanged();
  }

  static Future<void> _restoreAutomation(
    AppDatabase db,
    Map<String, dynamic> decoded,
    Map<int, int> accountIdMap,
    Set<int> validIds,
  ) async {
    int mapped(int id) => accountIdMap[id] ?? id;
    int millis(Object? value) =>
        DateTime.parse(value as String).millisecondsSinceEpoch;

    if (decoded['merchantRules'] is List) {
      await db.customStatement('DELETE FROM merchant_rules');
      for (final row
          in (decoded['merchantRules'] as List).cast<Map<String, dynamic>>()) {
        final preferred = row['preferredAccountId'] as int?;
        final account = preferred == null ? null : mapped(preferred);
        final direction = DetectedDirection.values.byName(
          row['direction'] as String,
        );
        await db.customStatement(
          '''
          INSERT INTO merchant_rules (
            merchant_key, display_label, category_id, preferred_account_id,
            direction, usage_count, updated_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?)
        ''',
          [
            row['merchantKey'] as String,
            row['displayLabel'] as String,
            row['categoryId'] as String,
            validIds.contains(account) ? account : null,
            direction.name,
            row['usageCount'] as int,
            millis(row['updatedAt']),
          ],
        );
      }
      db.notifyUpdates({const TableUpdate('merchant_rules')});
    }
    if (decoded['accountPackageLinks'] is List) {
      await db.customStatement('DELETE FROM account_package_links');
      final repository = PendingTransactionRepository(db);
      for (final row
          in (decoded['accountPackageLinks'] as List)
              .cast<Map<String, dynamic>>()) {
        final id = mapped(row['accountId'] as int);
        if (!validIds.contains(id)) {
          throw const FormatException('App link references a missing account.');
        }
        await repository.setAccountPackageLink(
          id,
          row['packageName'] as String,
        );
      }
      db.notifyUpdates({const TableUpdate('account_package_links')});
    }
    if (decoded['accountInflows'] is List) {
      // Account balances already include these amounts. Restore history only.
      await db.customStatement('DELETE FROM account_inflows');
      for (final row
          in (decoded['accountInflows'] as List).cast<Map<String, dynamic>>()) {
        final type = row['sourceType'] as String;
        final amount = row['amountSen'] as int;
        if (amount <= 0 || (type != 'refund' && type != 'income')) {
          throw const FormatException('Invalid money-in entry.');
        }
        await db.customStatement(
          '''
          INSERT INTO account_inflows (
            id, amount_sen, account_id, source_type, note, date, created_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?)
        ''',
          [
            row['id'] as int,
            amount,
            mapped(row['accountId'] as int),
            type,
            row['note'] as String?,
            millis(row['date']),
            millis(row['createdAt']),
          ],
        );
      }
      db.notifyUpdates({const TableUpdate('account_inflows')});
    }
  }

  static DateTime? _parseOptionalDate(String? date) =>
      date == null ? null : DateTime.parse(date);
}
