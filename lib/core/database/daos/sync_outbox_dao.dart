import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/sync_outbox_table.dart';

part 'sync_outbox_dao.g.dart';

@DriftAccessor(tables: [SyncOutbox])
class SyncOutboxDao extends DatabaseAccessor<AppDatabase>
    with _$SyncOutboxDaoMixin {
  SyncOutboxDao(super.db);

  Future<void> enqueue(SyncOutboxCompanion entry) {
    return into(syncOutbox).insert(entry);
  }

  Future<List<SyncOutboxData>> getPending({int limit = 50}) {
    return (select(syncOutbox)
          ..orderBy([(t) => OrderingTerm(expression: t.localChangedAt)])
          ..limit(limit))
        .get();
  }

  Stream<int> watchPendingCount() {
    final countExp = syncOutbox.id.count();
    final query = selectOnly(syncOutbox)..addColumns([countExp]);
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  Future<void> removeById(String id) {
    return (delete(syncOutbox)..where((t) => t.id.equals(id))).go();
  }

  Future<void> recordFailure({
    required String id,
    required int retryCount,
    required String sanitizedError,
  }) {
    return (update(syncOutbox)..where((t) => t.id.equals(id))).write(
      SyncOutboxCompanion(
        retryCount: Value(retryCount),
        lastError: Value(sanitizedError),
      ),
    );
  }
}
