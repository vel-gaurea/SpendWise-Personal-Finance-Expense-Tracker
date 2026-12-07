import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/categories_table.dart';
import '../tables/transactions_table.dart';

part 'category_dao.g.dart';

@DriftAccessor(tables: [Categories, Transactions])
class CategoryDao extends DatabaseAccessor<AppDatabase>
    with _$CategoryDaoMixin {
  CategoryDao(super.db);

  SimpleSelectStatement<$CategoriesTable, Category> _activeQuery({
    required String userId,
    String? type,
  }) {
    final query = select(categories)
      ..where(
        (t) =>
            t.deletedAt.isNull() &
            (t.userId.isNull() | t.userId.equals(userId)),
      )
      ..orderBy([
        (t) => OrderingTerm(expression: t.isDefault, mode: OrderingMode.desc),
        (t) => OrderingTerm(expression: t.name),
      ]);

    if (type != null) {
      query.where((t) => t.type.equals(type));
    }
    return query;
  }

  Stream<List<Category>> watchActive({required String userId, String? type}) {
    return _activeQuery(userId: userId, type: type).watch();
  }

  Future<List<Category>> getActive({required String userId, String? type}) {
    return _activeQuery(userId: userId, type: type).get();
  }

  Future<Category?> getById(String id) {
    return (select(
      categories,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
  }

  Future<void> insertCategory(CategoriesCompanion companion) {
    return into(categories).insert(companion);
  }

  Future<int> countActiveTransactionsForCategory(String categoryId) async {
    final countExp = transactions.id.count();
    final query = selectOnly(transactions)
      ..addColumns([countExp])
      ..where(
        transactions.categoryId.equals(categoryId) &
            transactions.deletedAt.isNull(),
      );
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<void> reassignTransactions({
    required String fromCategoryId,
    required String toCategoryId,
    required DateTime updatedAt,
  }) {
    return (update(transactions)..where(
          (t) => t.categoryId.equals(fromCategoryId) & t.deletedAt.isNull(),
        ))
        .write(
          TransactionsCompanion(
            categoryId: Value(toCategoryId),
            updatedAt: Value(updatedAt),
          ),
        );
  }

  Future<void> markDeleted({
    required String categoryId,
    required DateTime deletedAt,
  }) {
    return (update(categories)..where((t) => t.id.equals(categoryId))).write(
      CategoriesCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(deletedAt),
      ),
    );
  }
}
