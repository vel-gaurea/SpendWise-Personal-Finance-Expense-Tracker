import 'package:drift/drift.dart';

import '../app_database.dart';

/// Deterministic seed records for built-in income and expense categories.
abstract final class DefaultCategories {
  static const String localUserId = 'local-user';

  static List<CategoriesCompanion> buildSeeds(DateTime timestamp) {
    return [
      // Expense categories
      _seed(
        id: 'cat-exp-food',
        name: 'Food & Dining',
        type: 'expense',
        iconKey: 'restaurant',
        colorValue: 0xFFEA580C,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-exp-groceries',
        name: 'Groceries',
        type: 'expense',
        iconKey: 'shopping_cart',
        colorValue: 0xFF16A34A,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-exp-transport',
        name: 'Transport',
        type: 'expense',
        iconKey: 'directions_car',
        colorValue: 0xFF0284C7,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-exp-bills',
        name: 'Bills & Utilities',
        type: 'expense',
        iconKey: 'receipt_long',
        colorValue: 0xFFD97706,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-exp-housing',
        name: 'Rent & Housing',
        type: 'expense',
        iconKey: 'home',
        colorValue: 0xFF7C3AED,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-exp-health',
        name: 'Health & Medical',
        type: 'expense',
        iconKey: 'medical_services',
        colorValue: 0xFFDC2626,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-exp-shopping',
        name: 'Shopping',
        type: 'expense',
        iconKey: 'shopping_bag',
        colorValue: 0xFFDB2777,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-exp-entertainment',
        name: 'Entertainment',
        type: 'expense',
        iconKey: 'movie',
        colorValue: 0xFF9333EA,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-exp-education',
        name: 'Education',
        type: 'expense',
        iconKey: 'school',
        colorValue: 0xFF2563EB,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-exp-other',
        name: 'Other Expense',
        type: 'expense',
        iconKey: 'category',
        colorValue: 0xFF64748B,
        timestamp: timestamp,
      ),

      // Income categories
      _seed(
        id: 'cat-inc-salary',
        name: 'Salary',
        type: 'income',
        iconKey: 'work',
        colorValue: 0xFF15803D,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-inc-freelance',
        name: 'Freelance',
        type: 'income',
        iconKey: 'laptop_mac',
        colorValue: 0xFF0D9488,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-inc-business',
        name: 'Business',
        type: 'income',
        iconKey: 'storefront',
        colorValue: 0xFF0369A1,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-inc-investment',
        name: 'Investments',
        type: 'income',
        iconKey: 'trending_up',
        colorValue: 0xFF4F46E5,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-inc-gift',
        name: 'Gifts & Refunds',
        type: 'income',
        iconKey: 'card_giftcard',
        colorValue: 0xFFC026D3,
        timestamp: timestamp,
      ),
      _seed(
        id: 'cat-inc-other',
        name: 'Other Income',
        type: 'income',
        iconKey: 'payments',
        colorValue: 0xFF475569,
        timestamp: timestamp,
      ),
    ];
  }

  static CategoriesCompanion _seed({
    required String id,
    required String name,
    required String type,
    required String iconKey,
    required int colorValue,
    required DateTime timestamp,
  }) {
    return CategoriesCompanion.insert(
      id: id,
      userId: const Value(null),
      name: name,
      type: type,
      iconKey: iconKey,
      colorValue: colorValue,
      isDefault: const Value(true),
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }
}
