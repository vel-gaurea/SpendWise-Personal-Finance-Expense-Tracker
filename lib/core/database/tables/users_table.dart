import 'package:drift/drift.dart';

/// Drift table storing local/authenticated user profiles (never passwords).
class Users extends Table {
  TextColumn get id => text()();
  TextColumn get email => text()();
  TextColumn get displayName => text()();
  TextColumn get defaultCurrency => text().withDefault(const Constant('INR'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
