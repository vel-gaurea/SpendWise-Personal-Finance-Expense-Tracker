import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos/budget_dao.dart';
import 'daos/category_dao.dart';
import 'daos/sync_outbox_dao.dart';
import 'daos/transaction_dao.dart';
import 'daos/user_dao.dart';
import 'seed/default_categories.dart';
import 'tables/budgets_table.dart';
import 'tables/categories_table.dart';
import 'tables/sync_outbox_table.dart';
import 'tables/transactions_table.dart';
import 'tables/users_table.dart';

part 'app_database.g.dart';

/// Primary local SQLite database accessed through Drift.
@DriftDatabase(
  tables: [Users, Categories, Transactions, Budgets, SyncOutbox],
  daos: [UserDao, CategoryDao, TransactionDao, BudgetDao, SyncOutboxDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// Constructor for isolated in-memory or file-backed unit tests.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
    onCreate: (Migrator m) async {
      await m.createAll();
      await _createIndexes();
      await seedDefaults();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await _createIndexes();
        await seedDefaults();
      }
    },
  );

  Future<void> _createIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_user_occurred '
      'ON transactions (user_id, occurred_at DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_budgets_user_period '
      'ON budgets (user_id, period_start)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_sync_outbox_entity '
      'ON sync_outbox (entity_type, entity_id)',
    );
  }

  /// Idempotently seeds the offline local user profile and default categories.
  Future<void> seedDefaults({DateTime? now}) async {
    final timestamp = (now ?? DateTime.now()).toUtc();

    await into(users).insert(
      UsersCompanion.insert(
        id: DefaultCategories.localUserId,
        email: 'local@spendwise.app',
        displayName: 'Local Ledger',
        defaultCurrency: const Value('INR'),
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
      mode: InsertMode.insertOrIgnore,
    );

    final seeds = DefaultCategories.buildSeeds(timestamp);
    await batch((batch) {
      batch.insertAll(categories, seeds, mode: InsertMode.insertOrIgnore);
    });
  }

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'spendwise',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );
  }
}
