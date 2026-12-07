import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/errors/domain_exception.dart';
import '../domain/transaction_record.dart';

/// Drift-backed implementation of [TransactionRepository].
class DriftTransactionRepository implements TransactionRepository {
  DriftTransactionRepository(this._db, {Uuid? uuid})
    : _uuid = uuid ?? const Uuid();

  final db.AppDatabase _db;
  final Uuid _uuid;

  @override
  Stream<List<TransactionRecord>> watchTransactions({
    required String userId,
    TransactionFilter filter = const TransactionFilter(),
  }) {
    return _db.transactionDao
        .watchFiltered(userId: userId, filter: filter)
        .map((rows) => rows.map(_toDomain).toList(growable: false));
  }

  @override
  Future<List<TransactionRecord>> getTransactions({
    required String userId,
    TransactionFilter filter = const TransactionFilter(),
  }) async {
    final rows = await _db.transactionDao.getFiltered(
      userId: userId,
      filter: filter,
    );
    return rows.map(_toDomain).toList(growable: false);
  }

  @override
  Future<TransactionRecord?> getById(String id) async {
    final row = await _db.transactionDao.getById(id);
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<void> create(TransactionRecord record) async {
    TransactionValidator.validate(record);
    await _ensureCategoryMatchesType(
      categoryId: record.categoryId,
      type: record.type,
    );

    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      await _db.transactionDao.insertTransaction(
        db.TransactionsCompanion.insert(
          id: record.id,
          userId: record.userId,
          categoryId: record.categoryId,
          type: record.type.value,
          amountMinor: record.amountMinor,
          currencyCode: record.currencyCode.trim().toUpperCase(),
          occurredAt: record.occurredAt,
          note: Value(
            record.note?.trim().isEmpty == true ? null : record.note?.trim(),
          ),
          paymentMethod: Value(record.paymentMethod?.value),
          createdAt: record.createdAt,
          updatedAt: record.updatedAt,
          syncStatus: Value(SyncStatus.pendingCreate.value),
          serverVersion: Value(record.serverVersion),
        ),
      );

      await _enqueueOutbox(
        entityId: record.id,
        operation: 'create',
        timestamp: now,
      );
    });
  }

  @override
  Future<void> update(TransactionRecord record) async {
    TransactionValidator.validate(record);
    final existing = await _db.transactionDao.getById(record.id);
    if (existing == null) {
      throw const NotFoundException('Transaction not found.');
    }

    await _ensureCategoryMatchesType(
      categoryId: record.categoryId,
      type: record.type,
    );

    final nextSyncStatus =
        existing.serverVersion == 0 &&
            existing.syncStatus == SyncStatus.pendingCreate.value
        ? SyncStatus.pendingCreate
        : SyncStatus.pendingUpdate;

    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      await _db.transactionDao.updateTransaction(
        record.id,
        db.TransactionsCompanion(
          categoryId: Value(record.categoryId),
          type: Value(record.type.value),
          amountMinor: Value(record.amountMinor),
          currencyCode: Value(record.currencyCode.trim().toUpperCase()),
          occurredAt: Value(record.occurredAt),
          note: Value(
            record.note?.trim().isEmpty == true ? null : record.note?.trim(),
          ),
          paymentMethod: Value(record.paymentMethod?.value),
          updatedAt: Value(now),
          syncStatus: Value(nextSyncStatus.value),
        ),
      );

      await _enqueueOutbox(
        entityId: record.id,
        operation: 'update',
        timestamp: now,
      );
    });
  }

  @override
  Future<void> softDelete(String id) async {
    final existing = await _db.transactionDao.getById(id);
    if (existing == null) {
      throw const NotFoundException('Transaction not found.');
    }

    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      await _db.transactionDao.markDeleted(
        id: id,
        deletedAt: now,
        syncStatus: SyncStatus.pendingDelete.value,
      );
      await _enqueueOutbox(entityId: id, operation: 'delete', timestamp: now);
    });
  }

  Future<void> _ensureCategoryMatchesType({
    required String categoryId,
    required TransactionType type,
  }) async {
    final category = await _db.categoryDao.getById(categoryId);
    if (category == null) {
      throw const ValidationException('Selected category does not exist.');
    }
    if (category.type != type.value) {
      throw ValidationException(
        'Selected category belongs to ${category.type}, not ${type.value}.',
      );
    }
  }

  Future<void> _enqueueOutbox({
    required String entityId,
    required String operation,
    required DateTime timestamp,
  }) {
    return _db.syncOutboxDao.enqueue(
      db.SyncOutboxCompanion.insert(
        id: _uuid.v4(),
        entityType: 'transaction',
        entityId: entityId,
        operation: operation,
        localChangedAt: timestamp,
        idempotencyKey: _uuid.v4(),
      ),
    );
  }

  TransactionRecord _toDomain(db.Transaction row) {
    return TransactionRecord(
      id: row.id,
      userId: row.userId,
      categoryId: row.categoryId,
      type: TransactionType.fromValue(row.type),
      amountMinor: row.amountMinor,
      currencyCode: row.currencyCode,
      occurredAt: row.occurredAt,
      note: row.note,
      paymentMethod: PaymentMethod.fromValue(row.paymentMethod),
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
      syncStatus: SyncStatus.fromValue(row.syncStatus),
      lastSyncedAt: row.lastSyncedAt,
      serverVersion: row.serverVersion,
    );
  }
}
