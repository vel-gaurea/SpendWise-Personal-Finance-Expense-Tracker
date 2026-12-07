import 'package:drift/drift.dart';

/// Drift table acting as a local outbox queue for offline mutations.
class SyncOutbox extends Table {
  TextColumn get id => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()();
  DateTimeColumn get localChangedAt => dateTime()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  TextColumn get idempotencyKey => text().unique()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (entity_type IN ('transaction', 'budget', 'category'))",
    "CHECK (operation IN ('create', 'update', 'delete'))",
  ];
}
