import 'package:drift/drift.dart';

import '../../../features/transactions/domain/transaction_record.dart'
    as domain;
import '../app_database.dart';
import '../tables/transactions_table.dart';

part 'transaction_dao.g.dart';

@DriftAccessor(tables: [Transactions])
class TransactionDao extends DatabaseAccessor<AppDatabase>
    with _$TransactionDaoMixin {
  TransactionDao(super.db);

  SimpleSelectStatement<$TransactionsTable, Transaction> _filteredQuery({
    required String userId,
    required domain.TransactionFilter filter,
  }) {
    final query = select(transactions)
      ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull());

    if (filter.type != null) {
      query.where((t) => t.type.equals(filter.type!.value));
    }
    if (filter.categoryId != null) {
      query.where((t) => t.categoryId.equals(filter.categoryId!));
    }
    if (filter.startDate != null) {
      query.where((t) => t.occurredAt.isBiggerOrEqualValue(filter.startDate!));
    }
    if (filter.endDate != null) {
      query.where((t) => t.occurredAt.isSmallerThanValue(filter.endDate!));
    }
    final search = filter.searchQuery?.trim();
    if (search != null && search.isNotEmpty) {
      final escaped = search
          .toLowerCase()
          .replaceAll(r'\', r'\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      query.where((t) => t.note.lower().like('%$escaped%', escapeChar: r'\'));
    }

    switch (filter.sort) {
      case domain.TransactionSort.dateDesc:
        query.orderBy([
          (t) =>
              OrderingTerm(expression: t.occurredAt, mode: OrderingMode.desc),
          (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
        ]);
      case domain.TransactionSort.dateAsc:
        query.orderBy([
          (t) => OrderingTerm(expression: t.occurredAt, mode: OrderingMode.asc),
          (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.asc),
        ]);
      case domain.TransactionSort.amountDesc:
        query.orderBy([
          (t) =>
              OrderingTerm(expression: t.amountMinor, mode: OrderingMode.desc),
          (t) =>
              OrderingTerm(expression: t.occurredAt, mode: OrderingMode.desc),
        ]);
      case domain.TransactionSort.amountAsc:
        query.orderBy([
          (t) =>
              OrderingTerm(expression: t.amountMinor, mode: OrderingMode.asc),
          (t) =>
              OrderingTerm(expression: t.occurredAt, mode: OrderingMode.desc),
        ]);
    }

    return query;
  }

  Stream<List<Transaction>> watchFiltered({
    required String userId,
    required domain.TransactionFilter filter,
  }) {
    return _filteredQuery(userId: userId, filter: filter).watch();
  }

  Future<List<Transaction>> getFiltered({
    required String userId,
    required domain.TransactionFilter filter,
  }) {
    return _filteredQuery(userId: userId, filter: filter).get();
  }

  Future<Transaction?> getById(String id) {
    return (select(
      transactions,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
  }

  Future<Transaction?> getByIdIncludingDeleted(String id) {
    return (select(
      transactions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> markSynced({
    required String id,
    required int serverVersion,
    required DateTime syncedAt,
  }) {
    return (update(transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        syncStatus: Value(domain.SyncStatus.synced.value),
        serverVersion: Value(serverVersion),
        lastSyncedAt: Value(syncedAt),
      ),
    );
  }

  Future<void> markConflict(String id) {
    return (update(transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        syncStatus: Value(domain.SyncStatus.conflict.value),
      ),
    );
  }

  Stream<int> watchConflictCount(String userId) {
    final countExp = transactions.id.count();
    final query = selectOnly(transactions)
      ..addColumns([countExp])
      ..where(
        transactions.userId.equals(userId) &
            transactions.syncStatus.equals(domain.SyncStatus.conflict.value),
      );
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  Future<List<Transaction>> getConflicts(String userId) {
    return (select(transactions)..where(
          (t) =>
              t.userId.equals(userId) &
              t.syncStatus.equals(domain.SyncStatus.conflict.value),
        ))
        .get();
  }

  /// Applies a server snapshot without silently overwriting local unsynced edits.
  Future<void> upsertFromServer({
    required String id,
    required String userId,
    required String categoryId,
    required String type,
    required int amountMinor,
    required String currencyCode,
    required DateTime occurredAt,
    required String? note,
    required String? paymentMethod,
    required DateTime createdAt,
    required DateTime updatedAt,
    required DateTime? deletedAt,
    required int serverVersion,
    required DateTime syncedAt,
  }) async {
    final existing = await getByIdIncludingDeleted(id);
    if (existing != null &&
        existing.syncStatus != domain.SyncStatus.synced.value) {
      if (serverVersion > existing.serverVersion) {
        await markConflict(id);
      }
      return;
    }

    await into(transactions).insertOnConflictUpdate(
      TransactionsCompanion(
        id: Value(id),
        userId: Value(userId),
        categoryId: Value(categoryId),
        type: Value(type),
        amountMinor: Value(amountMinor),
        currencyCode: Value(currencyCode),
        occurredAt: Value(occurredAt),
        note: Value(note),
        paymentMethod: Value(paymentMethod),
        createdAt: Value(createdAt),
        updatedAt: Value(updatedAt),
        deletedAt: Value(deletedAt),
        syncStatus: Value(domain.SyncStatus.synced.value),
        lastSyncedAt: Value(syncedAt),
        serverVersion: Value(serverVersion),
      ),
    );
  }

  Future<void> insertTransaction(TransactionsCompanion companion) {
    return into(transactions).insert(companion);
  }

  Future<int> updateTransaction(String id, TransactionsCompanion companion) {
    return (update(
      transactions,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).write(companion);
  }

  Future<int> markDeleted({
    required String id,
    required DateTime deletedAt,
    required String syncStatus,
  }) {
    return (update(transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(deletedAt),
        syncStatus: Value(syncStatus),
      ),
    );
  }
}
