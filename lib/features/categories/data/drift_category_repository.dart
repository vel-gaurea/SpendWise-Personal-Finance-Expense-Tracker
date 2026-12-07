import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/errors/domain_exception.dart';
import '../domain/category.dart';

/// Drift-backed implementation of [CategoryRepository].
class DriftCategoryRepository implements CategoryRepository {
  DriftCategoryRepository(this._db);

  final db.AppDatabase _db;

  @override
  Stream<List<Category>> watchActiveCategories({
    required String userId,
    CategoryType? type,
  }) {
    return _db.categoryDao
        .watchActive(userId: userId, type: type?.value)
        .map((rows) => rows.map(_toDomain).toList(growable: false));
  }

  @override
  Future<List<Category>> getActiveCategories({
    required String userId,
    CategoryType? type,
  }) async {
    final rows = await _db.categoryDao.getActive(
      userId: userId,
      type: type?.value,
    );
    return rows.map(_toDomain).toList(growable: false);
  }

  @override
  Future<Category?> getById(String id) async {
    final row = await _db.categoryDao.getById(id);
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<void> createCustomCategory(Category category) async {
    CategoryValidator.validateName(category.name);
    await _db.categoryDao.insertCategory(
      db.CategoriesCompanion.insert(
        id: category.id,
        userId: Value(category.userId),
        name: category.name.trim(),
        type: category.type.value,
        iconKey: category.iconKey,
        colorValue: category.colorValue,
        isDefault: Value(category.isDefault),
        createdAt: category.createdAt,
        updatedAt: category.updatedAt,
      ),
    );
  }

  @override
  Future<void> softDeleteCategory({
    required String categoryId,
    String? reassignToCategoryId,
  }) async {
    final target = await _db.categoryDao.getById(categoryId);
    if (target == null) {
      throw const NotFoundException('Category not found.');
    }
    if (target.isDefault) {
      throw const ValidationException('Default categories cannot be deleted.');
    }

    final referencedCount = await _db.categoryDao
        .countActiveTransactionsForCategory(categoryId);

    if (referencedCount > 0) {
      if (reassignToCategoryId == null || reassignToCategoryId.isEmpty) {
        throw const ValidationException(
          'Category has existing transactions. Choose a replacement category first.',
        );
      }
      if (reassignToCategoryId == categoryId) {
        throw const ValidationException(
          'Replacement category must be different from the deleted category.',
        );
      }
      final replacement = await _db.categoryDao.getById(reassignToCategoryId);
      if (replacement == null) {
        throw const NotFoundException('Replacement category not found.');
      }
      if (replacement.type != target.type) {
        throw const ValidationException(
          'Replacement category must have the same type (income or expense).',
        );
      }
    }

    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      if (referencedCount > 0 && reassignToCategoryId != null) {
        await _db.categoryDao.reassignTransactions(
          fromCategoryId: categoryId,
          toCategoryId: reassignToCategoryId,
          updatedAt: now,
        );
      }
      await _db.categoryDao.markDeleted(categoryId: categoryId, deletedAt: now);
    });
  }

  Category _toDomain(db.Category row) {
    return Category(
      id: row.id,
      userId: row.userId,
      name: row.name,
      type: CategoryType.fromValue(row.type),
      iconKey: row.iconKey,
      colorValue: row.colorValue,
      isDefault: row.isDefault,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }
}
