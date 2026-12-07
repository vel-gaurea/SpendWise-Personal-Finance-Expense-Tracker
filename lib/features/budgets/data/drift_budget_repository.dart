import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/errors/domain_exception.dart';
import '../../transactions/domain/transaction_record.dart';
import '../domain/budget.dart';

/// Drift-backed implementation of [BudgetRepository].
class DriftBudgetRepository implements BudgetRepository {
  DriftBudgetRepository(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final db.AppDatabase _db;
  final Uuid _uuid;

  @override
  Stream<List<Budget>> watchBudgetsForMonth({
    required String userId,
    required DateTime monthStart,
  }) {
    final normalized = BudgetValidator.normalizeMonthStart(monthStart);
    return _db.budgetDao
        .watchForMonth(userId: userId, monthStart: normalized)
        .map((rows) => rows.map(_toDomain).toList(growable: false));
  }

  @override
  Future<List<Budget>> getBudgetsForMonth({
    required String userId,
    required DateTime monthStart,
  }) async {
    final normalized = BudgetValidator.normalizeMonthStart(monthStart);
    final rows = await _db.budgetDao.getForMonth(
      userId: userId,
      monthStart: normalized,
    );
    return rows.map(_toDomain).toList(growable: false);
  }

  @override
  Future<Budget?> getById(String id) async {
    final row = await _db.budgetDao.getById(id);
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<void> upsert(Budget budget) async {
    BudgetValidator.validate(budget);

    if (budget.categoryId != null) {
      final category = await _db.categoryDao.getById(budget.categoryId!);
      if (category == null) {
        throw const ValidationException('Selected category does not exist.');
      }
      if (category.type != 'expense') {
        throw const ValidationException(
          'Category budgets can only target expense categories.',
        );
      }
    }

    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      final existingByScope = await _db.budgetDao.findActiveByScope(
        userId: budget.userId,
        categoryId: budget.categoryId,
        monthStart: budget.periodStart,
      );

      final targetId = existingByScope?.id ?? budget.id;
      final isUpdate = existingByScope != null;
      final nextSyncStatus =
          isUpdate &&
              !(existingByScope.serverVersion == 0 &&
                  existingByScope.syncStatus == SyncStatus.pendingCreate.value)
          ? SyncStatus.pendingUpdate
          : SyncStatus.pendingCreate;

      await _db.budgetDao.upsert(
        db.BudgetsCompanion(
          id: Value(targetId),
          userId: Value(budget.userId),
          categoryId: Value(budget.categoryId),
          period: Value(budget.period.value),
          periodStart: Value(budget.periodStart),
          amountMinor: Value(budget.amountMinor),
          currencyCode: Value(budget.currencyCode.trim().toUpperCase()),
          createdAt: Value(existingByScope?.createdAt ?? budget.createdAt),
          updatedAt: Value(now),
          syncStatus: Value(nextSyncStatus.value),
          serverVersion: Value(
            existingByScope?.serverVersion ?? budget.serverVersion,
          ),
        ),
      );

      await _db.syncOutboxDao.enqueue(
        db.SyncOutboxCompanion.insert(
          id: _uuid.v4(),
          entityType: 'budget',
          entityId: targetId,
          operation: isUpdate ? 'update' : 'create',
          localChangedAt: now,
          idempotencyKey: _uuid.v4(),
        ),
      );
    });
  }

  @override
  Future<void> softDelete(String id) async {
    final existing = await _db.budgetDao.getById(id);
    if (existing == null) {
      throw const NotFoundException('Budget not found.');
    }

    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      await _db.budgetDao.markDeleted(
        id: id,
        deletedAt: now,
        syncStatus: SyncStatus.pendingDelete.value,
      );
      await _db.syncOutboxDao.enqueue(
        db.SyncOutboxCompanion.insert(
          id: _uuid.v4(),
          entityType: 'budget',
          entityId: id,
          operation: 'delete',
          localChangedAt: now,
          idempotencyKey: _uuid.v4(),
        ),
      );
    });
  }

  Budget _toDomain(db.Budget row) {
    return Budget(
      id: row.id,
      userId: row.userId,
      categoryId: row.categoryId,
      period: BudgetPeriod.fromValue(row.period),
      periodStart: row.periodStart,
      amountMinor: row.amountMinor,
      currencyCode: row.currencyCode,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
      syncStatus: SyncStatus.fromValue(row.syncStatus),
      lastSyncedAt: row.lastSyncedAt,
      serverVersion: row.serverVersion,
    );
  }
}
