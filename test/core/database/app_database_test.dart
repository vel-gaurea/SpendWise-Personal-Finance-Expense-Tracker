import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:spendwise/core/database/app_database.dart';
import 'package:spendwise/core/database/seed/default_categories.dart';
import 'package:spendwise/core/errors/domain_exception.dart';
import 'package:spendwise/features/budgets/data/drift_budget_repository.dart';
import 'package:spendwise/features/budgets/domain/budget.dart' as domain;
import 'package:spendwise/features/categories/data/drift_category_repository.dart';
import 'package:spendwise/features/categories/domain/category.dart' as domain;
import 'package:spendwise/features/transactions/data/drift_transaction_repository.dart';
import 'package:spendwise/features/transactions/domain/transaction_record.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late DriftCategoryRepository categoryRepo;
  late DriftTransactionRepository transactionRepo;
  late DriftBudgetRepository budgetRepo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    categoryRepo = DriftCategoryRepository(db);
    transactionRepo = DriftTransactionRepository(db);
    budgetRepo = DriftBudgetRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds local user and default categories idempotently', () async {
    final expenses = await categoryRepo.getActiveCategories(
      userId: DefaultCategories.localUserId,
      type: domain.CategoryType.expense,
    );
    final income = await categoryRepo.getActiveCategories(
      userId: DefaultCategories.localUserId,
      type: domain.CategoryType.income,
    );

    expect(expenses.length, 10);
    expect(income.length, 6);

    // Calling seedDefaults again must not duplicate rows or fail.
    await db.seedDefaults();
    final afterSecondSeed = await categoryRepo.getActiveCategories(
      userId: DefaultCategories.localUserId,
    );
    expect(afterSecondSeed.length, 16);
  });

  test('enforces database CHECK and foreign-key constraints', () async {
    final now = DateTime.utc(2026, 12, 1, 10, 0);

    // Zero/negative amount violates CHECK (amount_minor > 0).
    await expectLater(
      db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'tx-invalid-amt',
          userId: DefaultCategories.localUserId,
          categoryId: 'cat-exp-food',
          type: 'expense',
          amountMinor: 0,
          currencyCode: 'INR',
          occurredAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      ),
      throwsA(isA<sqlite.SqliteException>()),
    );

    // Nonexistent category violates FOREIGN KEY.
    await expectLater(
      db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'tx-invalid-fk',
          userId: DefaultCategories.localUserId,
          categoryId: 'missing-category',
          type: 'expense',
          amountMinor: 500,
          currencyCode: 'INR',
          occurredAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      ),
      throwsA(isA<sqlite.SqliteException>()),
    );
  });

  test('transaction CRUD updates records, filters, and sync outbox', () async {
    final now = DateTime.utc(2026, 12, 5, 12, 30);
    final record = TransactionRecord(
      id: 'tx-1',
      userId: DefaultCategories.localUserId,
      categoryId: 'cat-exp-food',
      type: TransactionType.expense,
      amountMinor: 24500,
      currencyCode: 'INR',
      occurredAt: now,
      note: 'Team lunch',
      paymentMethod: PaymentMethod.upi,
      createdAt: now,
      updatedAt: now,
    );

    await transactionRepo.create(record);

    var results = await transactionRepo.getTransactions(
      userId: DefaultCategories.localUserId,
      filter: const TransactionFilter(searchQuery: 'lunch'),
    );
    expect(results, hasLength(1));
    expect(results.first.amountMinor, 24500);
    expect(results.first.paymentMethod, PaymentMethod.upi);

    await transactionRepo.update(
      record.copyWith(amountMinor: 30000, note: 'Team dinner'),
    );
    final updated = await transactionRepo.getById('tx-1');
    expect(updated?.amountMinor, 30000);
    expect(updated?.note, 'Team dinner');

    await transactionRepo.softDelete('tx-1');
    expect(await transactionRepo.getById('tx-1'), isNull);

    final outbox = await db.syncOutboxDao.getPending();
    expect(outbox.map((e) => e.operation).toList(), [
      'create',
      'update',
      'delete',
    ]);
    expect(outbox.map((e) => e.idempotencyKey).toSet(), hasLength(3));
  });

  test(
    'category deletion prevents removing defaults and reassigns safely',
    () async {
      final now = DateTime.utc(2026, 12, 5);

      await expectLater(
        categoryRepo.softDeleteCategory(categoryId: 'cat-exp-food'),
        throwsA(isA<ValidationException>()),
      );

      await categoryRepo.createCustomCategory(
        domain.Category(
          id: 'cat-custom-coffee',
          userId: DefaultCategories.localUserId,
          name: 'Coffee',
          type: domain.CategoryType.expense,
          iconKey: 'local_cafe',
          colorValue: 0xFF78350F,
          isDefault: false,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await transactionRepo.create(
        TransactionRecord(
          id: 'tx-coffee',
          userId: DefaultCategories.localUserId,
          categoryId: 'cat-custom-coffee',
          type: TransactionType.expense,
          amountMinor: 15000,
          currencyCode: 'INR',
          occurredAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Deleting without reassignment target fails.
      await expectLater(
        categoryRepo.softDeleteCategory(categoryId: 'cat-custom-coffee'),
        throwsA(isA<ValidationException>()),
      );

      // Reassigning to default Food category and soft-deleting succeeds.
      await categoryRepo.softDeleteCategory(
        categoryId: 'cat-custom-coffee',
        reassignToCategoryId: 'cat-exp-food',
      );

      expect(await categoryRepo.getById('cat-custom-coffee'), isNull);
      final reassignedTx = await transactionRepo.getById('tx-coffee');
      expect(reassignedTx?.categoryId, 'cat-exp-food');
    },
  );

  test(
    'budget repository enforces one active budget per scope and month',
    () async {
      final now = DateTime.utc(2026, 12, 1);
      final monthStart = domain.BudgetValidator.normalizeMonthStart(
        DateTime(2026, 12, 15),
      );

      await budgetRepo.upsert(
        domain.Budget(
          id: 'budget-overall-dec',
          userId: DefaultCategories.localUserId,
          categoryId: null,
          periodStart: monthStart,
          amountMinor: 5000000,
          currencyCode: 'INR',
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Upserting another overall budget for the same month updates the existing row.
      await budgetRepo.upsert(
        domain.Budget(
          id: 'budget-overall-dec-duplicate',
          userId: DefaultCategories.localUserId,
          categoryId: null,
          periodStart: monthStart,
          amountMinor: 6000000,
          currencyCode: 'INR',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final budgets = await budgetRepo.getBudgetsForMonth(
        userId: DefaultCategories.localUserId,
        monthStart: monthStart,
      );
      expect(budgets, hasLength(1));
      expect(budgets.first.id, 'budget-overall-dec');
      expect(budgets.first.amountMinor, 6000000);
    },
  );

  test(
    'migrates v1 schema to v2 preserving existing records and creating indexes',
    () async {
      final rawSqlite = sqlite.sqlite3.openInMemory();
      rawSqlite.execute('''
      PRAGMA user_version = 1;
      CREATE TABLE users (
        id TEXT NOT NULL PRIMARY KEY,
        email TEXT NOT NULL,
        display_name TEXT NOT NULL,
        default_currency TEXT NOT NULL DEFAULT 'INR',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      );
      CREATE TABLE categories (
        id TEXT NOT NULL PRIMARY KEY,
        user_id TEXT NULL REFERENCES users (id),
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        icon_key TEXT NOT NULL,
        color_value INTEGER NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER NULL
      );
      CREATE TABLE transactions (
        id TEXT NOT NULL PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users (id),
        category_id TEXT NOT NULL REFERENCES categories (id),
        type TEXT NOT NULL,
        amount_minor INTEGER NOT NULL,
        currency_code TEXT NOT NULL,
        occurred_at INTEGER NOT NULL,
        note TEXT NULL,
        payment_method TEXT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending_create',
        last_synced_at INTEGER NULL,
        server_version INTEGER NOT NULL DEFAULT 0
      );
      CREATE TABLE budgets (
        id TEXT NOT NULL PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users (id),
        category_id TEXT NULL REFERENCES categories (id),
        period TEXT NOT NULL DEFAULT 'monthly',
        period_start INTEGER NOT NULL,
        amount_minor INTEGER NOT NULL,
        currency_code TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending_create',
        last_synced_at INTEGER NULL,
        server_version INTEGER NOT NULL DEFAULT 0
      );
      CREATE TABLE sync_outbox (
        id TEXT NOT NULL PRIMARY KEY,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        operation TEXT NOT NULL,
        local_changed_at INTEGER NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT NULL,
        idempotency_key TEXT NOT NULL UNIQUE
      );
      INSERT INTO users VALUES ('local-user', 'local@spendwise.app', 'Local Ledger', 'INR', 1700000000, 1700000000);
      INSERT INTO categories VALUES ('cat-exp-food', NULL, 'Food & Dining', 'expense', 'restaurant', 4293548556, 1, 1700000000, 1700000000, NULL);
      INSERT INTO transactions VALUES ('tx-legacy', 'local-user', 'cat-exp-food', 'expense', 4200, 'INR', 1700000000, 'Legacy item', 'cash', 1700000000, 1700000000, NULL, 'pending_create', NULL, 0);
    ''');

      final migratedDb = AppDatabase.forTesting(
        NativeDatabase.opened(rawSqlite),
      );
      addTearDown(migratedDb.close);

      final migratedRepo = DriftTransactionRepository(migratedDb);
      final preserved = await migratedRepo.getById('tx-legacy');
      expect(preserved, isNotNull);
      expect(preserved!.amountMinor, 4200);
      expect(preserved.note, 'Legacy item');

      final indexes = await migratedDb
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%'",
          )
          .get();
      final indexNames = indexes.map((r) => r.read<String>('name')).toSet();
      expect(
        indexNames,
        containsAll([
          'idx_transactions_user_occurred',
          'idx_budgets_user_period',
          'idx_sync_outbox_entity',
        ]),
      );
    },
  );
}
