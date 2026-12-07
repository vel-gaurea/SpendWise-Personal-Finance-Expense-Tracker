import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../domain/category.dart';

/// Reactive list of all active categories for the active user.
final activeCategoriesProvider = StreamProvider.autoDispose<List<Category>>((
  ref,
) {
  final userId = ref.watch(activeUserIdProvider);
  return ref
      .watch(categoryRepositoryProvider)
      .watchActiveCategories(userId: userId);
});

/// Lookup map of active categories keyed by category ID.
final categoryMapProvider = Provider.autoDispose<Map<String, Category>>((ref) {
  final categoriesAsync = ref.watch(activeCategoriesProvider);
  final categories = categoriesAsync.asData?.value ?? const [];
  return {for (final c in categories) c.id: c};
});
