import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables/user_profile_table.dart';
import 'tables/expense_categories_table.dart';
import 'tables/expenses_table.dart';
import 'tables/commitments_table.dart';
import 'tables/checklist_items_table.dart';
import 'tables/accounts_table.dart';
import 'tables/account_transfers_table.dart';
import 'tables/daily_spending_plans_table.dart';
import 'default_seeds.dart';
import '../../domain/engine/commitment_classifier.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    UserProfileTable,
    ExpenseCategoriesTable,
    ExpensesTable,
    CommitmentsTable,
    ChecklistItemsTable,
    AccountsTable,
    AccountTransfersTable,
    DailySpendingPlansTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 10;

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'danbudget_db');
  }

  /// Ensures LHDN Form BE tax optimization tables exist for v1.6.0+.
  Future<void> ensureTaxTables() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS tax_year_profiles (
        assessment_year INTEGER PRIMARY KEY NOT NULL,
        annual_bonus_sen INTEGER NOT NULL DEFAULT 0,
        annual_other_income_sen INTEGER NOT NULL DEFAULT 0,
        annual_pcb_override_sen INTEGER,
        zakat_fitrah_sen INTEGER NOT NULL DEFAULT 0,
        voluntary_epf_sen INTEGER NOT NULL DEFAULT 0,
        life_insurance_sen INTEGER NOT NULL DEFAULT 0,
        medical_insurance_sen INTEGER NOT NULL DEFAULT 0,
        prs_annuity_sen INTEGER NOT NULL DEFAULT 0,
        sspn_net_savings_sen INTEGER NOT NULL DEFAULT 0,
        higher_education_sen INTEGER NOT NULL DEFAULT 0,
        upskilling_sen INTEGER NOT NULL DEFAULT 0,
        housing_loan_tier TEXT NOT NULL DEFAULT 'none',
        housing_loan_interest_sen INTEGER NOT NULL DEFAULT 0,
        lifestyle_ai_sen INTEGER NOT NULL DEFAULT 0,
        lifestyle_internet_sen INTEGER NOT NULL DEFAULT 0,
        lifestyle_books_sen INTEGER NOT NULL DEFAULT 0,
        lifestyle_devices_sen INTEGER NOT NULL DEFAULT 0,
        lifestyle_courses_sen INTEGER NOT NULL DEFAULT 0,
        sports_equipment_sen INTEGER NOT NULL DEFAULT 0,
        sports_gym_facility_sen INTEGER NOT NULL DEFAULT 0,
        sports_competition_sen INTEGER NOT NULL DEFAULT 0,
        medical_serious_fertility_sen INTEGER NOT NULL DEFAULT 0,
        medical_checkup_mental_sen INTEGER NOT NULL DEFAULT 0,
        medical_dental_sen INTEGER NOT NULL DEFAULT 0,
        medical_vaccination_sen INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await customStatement('''
      CREATE TABLE IF NOT EXISTS tax_receipt_claims (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        assessment_year INTEGER NOT NULL,
        expense_id INTEGER,
        title TEXT NOT NULL,
        amount_sen INTEGER NOT NULL,
        bucket_id TEXT NOT NULL,
        sub_bucket_id TEXT,
        receipt_ref TEXT NOT NULL DEFAULT '',
        claimed_date INTEGER NOT NULL,
        is_auto_classified INTEGER NOT NULL DEFAULT 1
      )
    ''');
  }

  Future<void> ensureAutomationTables() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS pending_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        dedup_key TEXT NOT NULL UNIQUE,
        source_package TEXT NOT NULL,
        source_app_name TEXT NOT NULL,
        raw_title TEXT NOT NULL DEFAULT '',
        raw_text TEXT NOT NULL,
        merchant TEXT NOT NULL DEFAULT '',
        amount_sen INTEGER NOT NULL,
        original_currency TEXT NOT NULL DEFAULT 'MYR',
        original_amount REAL,
        fx_rate REAL,
        fx_rate_updated_at INTEGER,
        fx_source TEXT,
        direction TEXT NOT NULL DEFAULT 'expense',
        suggested_category_id TEXT NOT NULL DEFAULT 'other',
        suggested_account_id INTEGER,
        suggested_to_account_id INTEGER,
        confidence REAL NOT NULL DEFAULT 0.5,
        status TEXT NOT NULL DEFAULT 'pending',
        detected_at INTEGER NOT NULL,
        resolved_at INTEGER
      )
    ''');
    final pendingCols =
        (await customSelect('PRAGMA table_info(pending_transactions)').get())
            .map((row) => row.read<String>('name'))
            .toSet();
    if (!pendingCols.contains('original_currency')) {
      await customStatement(
        "ALTER TABLE pending_transactions ADD COLUMN original_currency TEXT NOT NULL DEFAULT 'MYR'",
      );
    }
    if (!pendingCols.contains('original_amount')) {
      await customStatement(
        'ALTER TABLE pending_transactions ADD COLUMN original_amount REAL',
      );
    }
    if (!pendingCols.contains('fx_rate')) {
      await customStatement(
        'ALTER TABLE pending_transactions ADD COLUMN fx_rate REAL',
      );
    }
    if (!pendingCols.contains('fx_rate_updated_at')) {
      await customStatement(
        'ALTER TABLE pending_transactions ADD COLUMN fx_rate_updated_at INTEGER',
      );
    }
    if (!pendingCols.contains('fx_source')) {
      await customStatement(
        'ALTER TABLE pending_transactions ADD COLUMN fx_source TEXT',
      );
    }
    await customStatement('''
      CREATE TABLE IF NOT EXISTS exchange_rates_cache (
        currency_code TEXT PRIMARY KEY NOT NULL,
        myr_per_unit REAL NOT NULL,
        provider TEXT NOT NULL,
        fetched_at INTEGER NOT NULL,
        rate_updated_at INTEGER NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS merchant_rules (
        merchant_key TEXT PRIMARY KEY NOT NULL,
        display_label TEXT NOT NULL,
        category_id TEXT NOT NULL,
        preferred_account_id INTEGER,
        direction TEXT NOT NULL DEFAULT 'expense',
        usage_count INTEGER NOT NULL DEFAULT 1,
        updated_at INTEGER NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS account_package_links (
        account_id INTEGER PRIMARY KEY NOT NULL,
        package_name TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS account_inflows (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount_sen INTEGER NOT NULL,
        account_id INTEGER NOT NULL,
        source_type TEXT NOT NULL DEFAULT 'refund',
        note TEXT,
        date INTEGER NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await ensureTaxTables();
        await ensureAutomationTables();
        // Seed default categories, checklist and initial profile
        await batch((b) {
          b.insertAll(expenseCategoriesTable, DefaultSeeds.defaultCategories);
          b.insertAll(checklistItemsTable, DefaultSeeds.defaultChecklist);
          b.insertAll(accountsTable, DefaultSeeds.defaultAccounts);
          b.insert(
            userProfileTable,
            const UserProfileTableCompanion(
              name: Value(''),
              isOnboarded: Value(false),
              employmentType: Value('intern'),
              grossSalarySen: Value(90000), // RM 900.00 intern allowance
              epfRate: Value(0.0),
              hasSocso: Value(false),
              hasEis: Value(false),
            ),
          );
        });
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          // v1 -> v2: onboarding flag + employment type.
          // Existing prototype users are sent through onboarding once.
          await m.addColumn(userProfileTable, userProfileTable.isOnboarded);
          await m.addColumn(userProfileTable, userProfileTable.employmentType);
        }
        if (from < 3) {
          // v2 -> v3: adjustable budget preset & custom ratios
          await m.addColumn(userProfileTable, userProfileTable.budgetPreset);
          await m.addColumn(
            userProfileTable,
            userProfileTable.customNeedsRatio,
          );
          await m.addColumn(
            userProfileTable,
            userProfileTable.customWantsRatio,
          );
          await m.addColumn(
            userProfileTable,
            userProfileTable.customSavingsRatio,
          );
          await m.addColumn(
            userProfileTable,
            userProfileTable.customGivingRatio,
          );
        }
        if (from < 4) {
          // v3 -> v4: Accounts & Transfers for Money on Hand tracking
          await m.createTable(accountsTable);
          await m.createTable(accountTransfersTable);
          await m.addColumn(expensesTable, expensesTable.accountId);
          await batch((b) {
            b.insertAll(accountsTable, DefaultSeeds.defaultAccounts);
          });
        }
        if (from < 5) {
          // v4 -> v5: Rename giving category to Charity
          await (update(expenseCategoriesTable)
            ..where((tbl) => tbl.id.equals('giving'))).write(
            const ExpenseCategoriesTableCompanion(name: Value('Charity')),
          );
        }
        if (from < 6) {
          // v5 -> v6: Checklist target dates, Daily spending plans, and Workday settings
          await m.addColumn(
            checklistItemsTable,
            checklistItemsTable.targetDate,
          );
          await m.addColumn(
            userProfileTable,
            userProfileTable.workdaysOnlySafeToSpend,
          );
          await m.addColumn(
            userProfileTable,
            userProfileTable.defaultWorkdayTargetSen,
          );
          await m.addColumn(
            userProfileTable,
            userProfileTable.defaultWeekendTargetSen,
          );
          await m.createTable(dailySpendingPlansTable);
        }
        if (from < 7) {
          // v6 -> v7: LHDN Form BE Personal Income Tax Optimization Engine tables
          await ensureTaxTables();
        }
        if (from < 8) {
          await ensureAutomationTables();
        }
        if (from < 10) {
          await m.addColumn(commitmentsTable, commitmentsTable.firstDueDate);
        }
      },
      beforeOpen: (details) async {
        await ensureTaxTables();
        await ensureAutomationTables();
        await customStatement(
          'CREATE TABLE IF NOT EXISTS backup_status (id INTEGER PRIMARY KEY, saved INTEGER NOT NULL)',
        );
        await customStatement('''CREATE TABLE IF NOT EXISTS planning (
          id INTEGER PRIMARY KEY CHECK (id=1), needs_balance INTEGER NOT NULL DEFAULT 0,
          savings_target INTEGER, savings_updated INTEGER, regular_date INTEGER, moved_date INTEGER
        )''');
        await customStatement('INSERT OR IGNORE INTO planning (id) VALUES (1)');
        await customStatement('''CREATE TABLE IF NOT EXISTS payment_history (
          expense_id INTEGER PRIMARY KEY, months_before INTEGER NOT NULL,
          balance_before INTEGER NOT NULL, months_after INTEGER NOT NULL
        )''');
        await customStatement('''CREATE TABLE IF NOT EXISTS balance_changes (
          account_id INTEGER NOT NULL, delta INTEGER NOT NULL, balance INTEGER NOT NULL,
          reason TEXT NOT NULL, recorded INTEGER NOT NULL
        )''');
        await customStatement('''CREATE TABLE IF NOT EXISTS cycle_dues (
          start INTEGER NOT NULL, commitment_id INTEGER NOT NULL, scheduled INTEGER NOT NULL,
          PRIMARY KEY (start,commitment_id)
        )''');
        await customStatement('''CREATE TABLE IF NOT EXISTS cycle_plans (
          start INTEGER PRIMARY KEY, flexible INTEGER NOT NULL, category TEXT, amount INTEGER
        )''');
        await customStatement(
          'CREATE TABLE IF NOT EXISTS refund_links (inflow_id INTEGER PRIMARY KEY,expense_id INTEGER NOT NULL)',
        );
        await customStatement('''CREATE TABLE IF NOT EXISTS alert_matches (
          pending_id INTEGER PRIMARY KEY, expense_id INTEGER UNIQUE NOT NULL
        )''');
        // Ensure legacy category names are synchronized to Charity
        await (update(expenseCategoriesTable)..where(
          (tbl) => tbl.id.equals('giving') & tbl.name.isNotValue('Charity'),
        )).write(const ExpenseCategoriesTableCompanion(name: Value('Charity')));
        await _normalizeRecurringNecessities();
      },
    );
  }

  /// Idempotently converts legacy `other` recurring necessities (e.g. My50 Pass)
  /// to `bill` and zeros debt-only balance/tenure/rate fields on all `bill` rows.
  Future<void> _normalizeRecurringNecessities() async {
    final rows = await select(commitmentsTable).get();
    for (final row in rows) {
      final isLegacyNecessity =
          CommitmentClassifier.shouldAutoConvertLegacyCommitment(row);
      final isUnnormalizedBill =
          CommitmentClassifier.isRecurringBillType(row.type) &&
          (row.type != 'bill' ||
              row.totalAmountSen != 0 ||
              row.remainingAmountSen != 0 ||
              row.totalTenureMonths != 0 ||
              row.remainingTenureMonths != 0 ||
              row.interestRateAnnual != 0.0);
      if (isLegacyNecessity || isUnnormalizedBill) {
        await (update(commitmentsTable)..where((t) => t.id.equals(row.id)))
            .write(
              const CommitmentsTableCompanion(
                type: Value('bill'),
                totalAmountSen: Value(0),
                remainingAmountSen: Value(0),
                totalTenureMonths: Value(0),
                remainingTenureMonths: Value(0),
                interestRateAnnual: Value(0.0),
              ),
            );
      }
    }
  }
}
