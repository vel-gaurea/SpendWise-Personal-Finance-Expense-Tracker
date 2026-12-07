import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/budgets_table.dart';

part 'budget_dao.g.dart';

@DriftAccessor(tables: [Budgets])
class BudgetDao extends DatabaseAccessor<AppDatabase> with _$BudgetDaoMixin {
  BudgetDao(super.db);

  SimpleSelectStatement<$BudgetsTable, Budget> _monthQuery({
    required String userId,
    required DateTime monthStart,
  }) {
    return select(budgets)
      ..where(
        (t) =>
            t.userId.equals(userId) &
            t.periodStart.equals(monthStart) &
            t.deletedAt.isNull(),
      )
      ..orderBy([
        (t) => OrderingTerm(expression: t.categoryId, nulls: NullsOrder.first),
        (t) => OrderingTerm(expression: t.createdAt),
      ]);
  }

  Stream<List<Budget>> watchForMonth({
    required String userId,
    required DateTime monthStart,
  }) {
    return _monthQuery(userId: userId, monthStart: monthStart).watch();
  }

  Future<List<Budget>> getForMonth({
    required String userId,
    required DateTime monthStart,
  }) {
    return _monthQuery(userId: userId, monthStart: monthStart).get();
  }

  Future<Budget?> getById(String id) {
    return (select(
      budgets,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
  }

  Future<Budget?> getByIdIncludingDeleted(String id) {
    return (select(budgets)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> markSynced({
    required String id,
    required int serverVersion,
    required DateTime syncedAt,
  }) {
    return (update(budgets)..where((t) => t.id.equals(id))).write(
      BudgetsCompanion(
        syncStatus: const Value('synced'),
        serverVersion: Value(serverVersion),
        lastSyncedAt: Value(syncedAt),
      ),
    );
  }

  Future<void> markConflict(String id) {
    return (update(budgets)..where((t) => t.id.equals(id))).write(
      const BudgetsCompanion(syncStatus: Value('conflict')),
    );
  }

  Future<void> upsertFromServer({
    required String id,
    required String userId,
    required String? categoryId,
    required String period,
    required DateTime periodStart,
    required int amountMinor,
    required String currencyCode,
    required DateTime createdAt,
    required DateTime updatedAt,
    required DateTime? deletedAt,
    required int serverVersion,
    required DateTime syncedAt,
  }) async {
    final existing = await getByIdIncludingDeleted(id);
    if (existing != null && existing.syncStatus != 'synced') {
      if (serverVersion > existing.serverVersion) {
        await markConflict(id);
      }
      return;
    }

    await into(budgets).insertOnConflictUpdate(
      BudgetsCompanion(
        id: Value(id),
        userId: Value(userId),
        categoryId: Value(categoryId),
        period: Value(period),
        periodStart: Value(periodStart),
        amountMinor: Value(amountMinor),
        currencyCode: Value(currencyCode),
        createdAt: Value(createdAt),
        updatedAt: Value(updatedAt),
        deletedAt: Value(deletedAt),
        syncStatus: const Value('synced'),
        lastSyncedAt: Value(syncedAt),
        serverVersion: Value(serverVersion),
      ),
    );
  }

  Future<Budget?> findActiveByScope({
    required String userId,
    required String? categoryId,
    required DateTime monthStart,
  }) {
    final query = select(budgets)
      ..where(
        (t) =>
            t.userId.equals(userId) &
            t.periodStart.equals(monthStart) &
            t.deletedAt.isNull(),
      );
    if (categoryId == null) {
      query.where((t) => t.categoryId.isNull());
    } else {
      query.where((t) => t.categoryId.equals(categoryId));
    }
    return query.getSingleOrNull();
  }

  Future<void> upsert(BudgetsCompanion companion) {
    return into(budgets).insertOnConflictUpdate(companion);
  }

  Future<int> markDeleted({
    required String id,
    required DateTime deletedAt,
    required String syncStatus,
  }) {
    return (update(budgets)..where((t) => t.id.equals(id))).write(
      BudgetsCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(deletedAt),
        syncStatus: Value(syncStatus),
      ),
    );
  }
}
