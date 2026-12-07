import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/drift_user_repository.dart';
import '../../features/auth/domain/user_profile.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/budgets/data/drift_budget_repository.dart';
import '../../features/budgets/domain/budget.dart';
import '../../features/categories/data/drift_category_repository.dart';
import '../../features/categories/domain/category.dart';
import '../../features/transactions/data/drift_transaction_repository.dart';
import '../../features/transactions/domain/transaction_record.dart';
import '../utils/money_utils.dart';
import 'app_database.dart';
import 'seed/default_categories.dart';

/// Singleton local Drift database provider.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Currently active user ID: authenticated user when signed in, else offline local user.
final activeUserIdProvider = Provider<String>((ref) {
  final session = ref.watch(authSessionProvider);
  return session.user?.id ?? DefaultCategories.localUserId;
});

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return DriftUserRepository(ref.watch(appDatabaseProvider));
});

/// Reactive profile for the currently active user.
final activeUserProfileProvider = StreamProvider.autoDispose<UserProfile?>((
  ref,
) {
  final userId = ref.watch(activeUserIdProvider);
  return ref.watch(userRepositoryProvider).watchById(userId);
});

/// Active default currency code configured on the user's profile.
final defaultCurrencyProvider = Provider.autoDispose<String>((ref) {
  final profile = ref.watch(activeUserProfileProvider).asData?.value;
  return profile?.defaultCurrency ?? MoneyUtils.defaultCurrencyCode;
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return DriftCategoryRepository(ref.watch(appDatabaseProvider));
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return DriftTransactionRepository(ref.watch(appDatabaseProvider));
});

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return DriftBudgetRepository(ref.watch(appDatabaseProvider));
});
