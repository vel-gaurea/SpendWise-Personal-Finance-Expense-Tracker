import 'package:animated_icon/animated_icon.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/category_providers.dart';
import '../domain/transaction_record.dart';
import 'transaction_providers.dart';
import 'widgets/transaction_list_tile.dart';

/// Displays searchable, filterable, sortable offline-first transactions.
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _hasActiveFilters(TransactionFilter filter) {
    return (filter.searchQuery?.isNotEmpty ?? false) ||
        filter.type != null ||
        filter.categoryId != null ||
        filter.startDate != null ||
        filter.endDate != null ||
        filter.sort != TransactionSort.dateDesc;
  }

  Future<void> _pickDateRange(TransactionFilter current) async {
    final now = DateTime.now();
    final initialRange = current.startDate != null && current.endDate != null
        ? DateTimeRange(
            start: current.startDate!.toLocal(),
            end: current.endDate!.toLocal().subtract(const Duration(days: 1)),
          )
        : DateTimeRange(start: DateTime(now.year, now.month, 1), end: now);

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDateRange: initialRange,
    );

    if (picked == null || !mounted) return;
    final startUtc = DateTime(
      picked.start.year,
      picked.start.month,
      picked.start.day,
    ).toUtc();
    final endExclusiveUtc = DateTime(
      picked.end.year,
      picked.end.month,
      picked.end.day,
    ).add(const Duration(days: 1)).toUtc();

    ref
        .read(transactionFilterProvider.notifier)
        .setDateRange(startDate: startUtc, endDate: endExclusiveUtc);
  }

  Future<void> _pickCategory(
    List<Category> categories,
    TransactionFilter filter,
  ) async {
    final filteredCategories = filter.type == null
        ? categories
        : categories
              .where((c) => c.type.value == filter.type!.value)
              .toList(growable: false);

    final selected = await showModalBottomSheet<String?>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const Icon(Icons.all_inclusive),
                title: const Text('All Categories'),
                selected: filter.categoryId == null,
                onTap: () => Navigator.of(context).pop('__ALL__'),
              ),
              for (final category in filteredCategories)
                ListTile(
                  leading: Icon(
                    Icons.circle,
                    size: 14,
                    color: Color(category.colorValue),
                  ),
                  title: Text(category.name),
                  subtitle: Text(
                    category.type == CategoryType.income ? 'Income' : 'Expense',
                  ),
                  selected: filter.categoryId == category.id,
                  onTap: () => Navigator.of(context).pop(category.id),
                ),
            ],
          ),
        );
      },
    );

    if (selected == null || !mounted) return;
    ref
        .read(transactionFilterProvider.notifier)
        .setCategoryId(selected == '__ALL__' ? null : selected);
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(transactionFilterProvider);
    final transactionsAsync = ref.watch(filteredTransactionsProvider);
    final categoriesAsync = ref.watch(activeCategoriesProvider);
    final categoryMap = ref.watch(categoryMapProvider);
    final categories = categoriesAsync.asData?.value ?? const [];

    final selectedCategoryName = filter.categoryId == null
        ? 'Category'
        : (categoryMap[filter.categoryId]?.name ?? 'Category');

    final dateLabel = filter.startDate != null && filter.endDate != null
        ? '${AppDateUtils.formatShortDate(filter.startDate!)} - '
              '${AppDateUtils.formatShortDate(filter.endDate!.subtract(const Duration(days: 1)))}'
        : 'Date range';

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search notes...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchController.clear();
                          ref
                              .read(transactionFilterProvider.notifier)
                              .setSearchQuery('');
                          setState(() {});
                        },
                      )
                    : null,
              ),
              onChanged: (value) {
                ref
                    .read(transactionFilterProvider.notifier)
                    .setSearchQuery(value);
                setState(() {});
              },
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Expense'),
                  selected: filter.type == TransactionType.expense,
                  onSelected: (selected) {
                    ref
                        .read(transactionFilterProvider.notifier)
                        .setType(selected ? TransactionType.expense : null);
                  },
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Income'),
                  selected: filter.type == TransactionType.income,
                  onSelected: (selected) {
                    ref
                        .read(transactionFilterProvider.notifier)
                        .setType(selected ? TransactionType.income : null);
                  },
                ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.category_outlined, size: 18),
                  label: Text(selectedCategoryName),
                  onPressed: categories.isEmpty
                      ? null
                      : () => _pickCategory(categories, filter),
                ),
                const SizedBox(width: 8),
                InputChip(
                  avatar: const Icon(Icons.date_range_outlined, size: 18),
                  label: Text(dateLabel),
                  selected: filter.startDate != null,
                  onPressed: () => _pickDateRange(filter),
                  onDeleted: filter.startDate == null
                      ? null
                      : () => ref
                            .read(transactionFilterProvider.notifier)
                            .setDateRange(),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<TransactionSort>(
                  tooltip: 'Sort transactions',
                  initialValue: filter.sort,
                  onSelected: (sort) {
                    ref.read(transactionFilterProvider.notifier).setSort(sort);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: TransactionSort.dateDesc,
                      child: Text('Newest first'),
                    ),
                    PopupMenuItem(
                      value: TransactionSort.dateAsc,
                      child: Text('Oldest first'),
                    ),
                    PopupMenuItem(
                      value: TransactionSort.amountDesc,
                      child: Text('Highest amount'),
                    ),
                    PopupMenuItem(
                      value: TransactionSort.amountAsc,
                      child: Text('Lowest amount'),
                    ),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.sort, size: 18),
                    label: Text(_sortLabel(filter.sort)),
                  ),
                ),
                if (_hasActiveFilters(filter)) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      _searchController.clear();
                      ref.read(transactionFilterProvider.notifier).clearAll();
                      setState(() {});
                    },
                    child: const Text('Reset'),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: transactionsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => EmptyStateView(
                icon: Icons.error_outline,
                title: 'Unable to load transactions',
                message: error.toString(),
                action: FilledButton(
                  onPressed: () => ref.invalidate(filteredTransactionsProvider),
                  child: const Text('Retry'),
                ),
              ),
              data: (transactions) {
                if (transactions.isEmpty) {
                  final filtered = _hasActiveFilters(filter);
                  return EmptyStateView(
                    icon: Icons.receipt_long_outlined,
                    animatedIcon: AnimateIcons.dollar,
                    title: filtered
                        ? 'No matching transactions'
                        : 'No transactions yet',
                    message: filtered
                        ? 'Try adjusting your search query or filters.'
                        : 'Record your first income or expense to start '
                              'tracking your cash flow.',
                    action: filtered
                        ? OutlinedButton(
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(transactionFilterProvider.notifier)
                                  .clearAll();
                              setState(() {});
                            },
                            child: const Text('Clear filters'),
                          )
                        : FilledButton.icon(
                            onPressed: () =>
                                context.push(AppRoutes.transactionNew),
                            icon: const Icon(Icons.add),
                            label: const Text('Add Transaction'),
                          ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 104),
                  itemCount: transactions.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final tx = transactions[index];
                    return TransactionListTile(
                          transaction: tx,
                          category: categoryMap[tx.categoryId],
                          onTap: () => context.push(
                            AppRoutes.transactionEditPath(tx.id),
                          ),
                        )
                        .animate(delay: (index.clamp(0, 6) * 35).ms)
                        .fadeIn(duration: 200.ms)
                        .slideX(
                          begin: 0.03,
                          end: 0,
                          curve: Curves.easeOutCubic,
                        );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'transactions_add_fab',
        onPressed: () => context.push(AppRoutes.transactionNew),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
    );
  }

  String _sortLabel(TransactionSort sort) {
    return switch (sort) {
      TransactionSort.dateDesc => 'Newest',
      TransactionSort.dateAsc => 'Oldest',
      TransactionSort.amountDesc => 'Amount high',
      TransactionSort.amountAsc => 'Amount low',
    };
  }
}
