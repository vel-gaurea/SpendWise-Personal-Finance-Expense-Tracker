import 'package:drift/drift.dart';

import 'categories_table.dart';
import 'users_table.dart';

/// Drift table for monthly overall and category-specific budgets.
class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get period => text().withDefault(const Constant('monthly'))();
  DateTimeColumn get periodStart => dateTime()();
  IntColumn get amountMinor => integer()();
  TextColumn get currencyCode => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  TextColumn get syncStatus =>
      text().withDefault(const Constant('pending_create'))();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (period IN ('monthly'))",
    'CHECK (amount_minor > 0)',
    'CHECK (length(currency_code) = 3)',
  ];
}
