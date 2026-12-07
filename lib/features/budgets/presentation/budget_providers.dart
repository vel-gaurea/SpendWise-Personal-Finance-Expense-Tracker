import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database_providers.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../domain/budget.dart';
import '../domain/budget_progress.dart';

const _uuid = Uuid();

/// Selected calendar month (normalized to day 1) on the Budgets screen.
class SelectedBudgetMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => BudgetValidator.normalizeMonthStart(DateTime.now());

  void previousMonth() {
    state = DateTime(state.year, state.month - 1);
  }

  void nextMonth() {
    state = DateTime(state.year, state.month + 1);
  }

  void setMonth(DateTime date) {
    state = BudgetValidator.normalizeMonthStart(date);
  }
}

final selectedBudgetMonthProvider =
    NotifierProvider<SelectedBudgetMonthNotifier, DateTime>(
      SelectedBudgetMonthNotifier.new,
    );

/// Reactive stream of budgets for the currently selected month.
final budgetsForSelectedMonthProvider =
    StreamProvider.autoDispose<List<Budget>>((ref) {
      final userId = ref.watch(activeUserIdProvider);
      final monthStart = ref.watch(selectedBudgetMonthProvider);
      return ref
          .watch(budgetRepositoryProvider)
          .watchBudgetsForMonth(userId: userId, monthStart: monthStart);
    });

/// Derived budget progress list combining active budgets and transactions.
final budgetProgressListProvider =
    Provider.autoDispose<AsyncValue<List<BudgetProgress>>>((ref) {
      final monthStart = ref.watch(selectedBudgetMonthProvider);
      final budgetsAsync = ref.watch(budgetsForSelectedMonthProvider);
      final transactionsAsync = ref.watch(allActiveTransactionsProvider);

      if (budgetsAsync.isLoading || transactionsAsync.isLoading) {
        return const AsyncLoading();
      }
      if (budgetsAsync.hasError) {
        return AsyncError(budgetsAsync.error!, budgetsAsync.stackTrace!);
      }
      if (transactionsAsync.hasError) {
        return AsyncError(
          transactionsAsync.error!,
          transactionsAsync.stackTrace!,
        );
      }

      final budgets = budgetsAsync.asData?.value ?? const [];
      final transactions = transactionsAsync.asData?.value ?? const [];
      return AsyncData(
        BudgetProgressCalculator.computeForMonth(
          budgets: budgets,
          transactions: transactions,
          monthStart: monthStart,
        ),
      );
    });

/// Current month's budgets stream used by the Dashboard summary card.
final currentMonthBudgetsProvider = StreamProvider.autoDispose<List<Budget>>((
  ref,
) {
  final userId = ref.watch(activeUserIdProvider);
  final currentMonth = BudgetValidator.normalizeMonthStart(DateTime.now());
  return ref
      .watch(budgetRepositoryProvider)
      .watchBudgetsForMonth(userId: userId, monthStart: currentMonth);
});

/// Current month's budget progress items for the Dashboard.
final currentMonthBudgetProgressProvider =
    Provider.autoDispose<List<BudgetProgress>>((ref) {
      final budgets = ref.watch(currentMonthBudgetsProvider).asData?.value;
      final transactions = ref
          .watch(allActiveTransactionsProvider)
          .asData
          ?.value;
      if (budgets == null || transactions == null || budgets.isEmpty) {
        return const [];
      }
      final currentMonth = BudgetValidator.normalizeMonthStart(DateTime.now());
      return BudgetProgressCalculator.computeForMonth(
        budgets: budgets,
        transactions: transactions,
        monthStart: currentMonth,
      );
    });

/// Handles creating, updating, and soft-deleting budgets.
class BudgetController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<void> saveBudget({
    Budget? existing,
    required String? categoryId,
    required DateTime monthStart,
    required int amountMinor,
    required String currencyCode,
  }) async {
    state = const AsyncLoading();
    final repo = ref.read(budgetRepositoryProvider);
    final userId = ref.read(activeUserIdProvider);
    final now = DateTime.now().toUtc();
    final normalizedMonth = BudgetValidator.normalizeMonthStart(monthStart);

    final result = await AsyncValue.guard(() async {
      final budget = existing == null
          ? Budget(
              id: _uuid.v4(),
              userId: userId,
              categoryId: categoryId,
              periodStart: normalizedMonth,
              amountMinor: amountMinor,
              currencyCode: currencyCode,
              createdAt: now,
              updatedAt: now,
            )
          : existing.copyWith(
              categoryId: categoryId,
              clearCategoryId: categoryId == null,
              periodStart: normalizedMonth,
              amountMinor: amountMinor,
              currencyCode: currencyCode,
              updatedAt: now,
            );
      await repo.upsert(budget);
    });
    if (ref.mounted) {
      state = result;
    }
    if (result.hasError) {
      Error.throwWithStackTrace(result.error!, result.stackTrace!);
    }
  }

  Future<void> deleteBudget(String id) async {
    state = const AsyncLoading();
    final repo = ref.read(budgetRepositoryProvider);
    final result = await AsyncValue.guard(() => repo.softDelete(id));
    if (ref.mounted) {
      state = result;
    }
    if (result.hasError) {
      Error.throwWithStackTrace(result.error!, result.stackTrace!);
    }
  }
}

final budgetControllerProvider =
    NotifierProvider<BudgetController, AsyncValue<void>>(BudgetController.new);
