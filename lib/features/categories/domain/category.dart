import '../../../core/errors/domain_exception.dart';

/// Whether a category applies to income or expense records.
enum CategoryType {
  income('income'),
  expense('expense');

  const CategoryType(this.value);
  final String value;

  static CategoryType fromValue(String raw) {
    return CategoryType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => throw ValidationException('Invalid category type: $raw'),
    );
  }
}

/// Category domain entity.
class Category {
  const Category({
    required this.id,
    this.userId,
    required this.name,
    required this.type,
    required this.iconKey,
    required this.colorValue,
    required this.isDefault,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String? userId;
  final String name;
  final CategoryType type;
  final String iconKey;
  final int colorValue;
  final bool isDefault;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  Category copyWith({
    String? name,
    CategoryType? type,
    String? iconKey,
    int? colorValue,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return Category(
      id: id,
      userId: userId,
      name: name ?? this.name,
      type: type ?? this.type,
      iconKey: iconKey ?? this.iconKey,
      colorValue: colorValue ?? this.colorValue,
      isDefault: isDefault,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }
}

/// Validates category invariants before persistence.
abstract final class CategoryValidator {
  static void validateName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Category name is required.');
    }
    if (trimmed.length > 40) {
      throw const ValidationException(
        'Category name must be 40 characters or fewer.',
      );
    }
  }
}

/// Contract for querying and managing categories.
abstract interface class CategoryRepository {
  Stream<List<Category>> watchActiveCategories({
    required String userId,
    CategoryType? type,
  });

  Future<List<Category>> getActiveCategories({
    required String userId,
    CategoryType? type,
  });

  Future<Category?> getById(String id);

  Future<void> createCustomCategory(Category category);

  /// Soft-deletes a custom category, optionally reassigning active
  /// transactions to [reassignToCategoryId] atomically.
  Future<void> softDeleteCategory({
    required String categoryId,
    String? reassignToCategoryId,
  });
}
