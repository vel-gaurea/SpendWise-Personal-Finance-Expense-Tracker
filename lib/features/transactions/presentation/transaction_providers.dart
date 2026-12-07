import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database_providers.dart';
import '../domain/transaction_record.dart';

const _uuid = Uuid();

/// Holds active search, filter, and sort state for the transaction list.
class TransactionFilterNotifier extends Notifier<TransactionFilter> {
  @override
  TransactionFilter build() => const TransactionFilter();

  void setSearchQuery(String query) {
    final trimmed = query.trim();
    state = trimmed.isEmpty
        ? state.copyWith(clearSearchQuery: true)
        : state.copyWith(searchQuery: trimmed);
  }

  void setType(TransactionType? type) {
    state = type == null
        ? state.copyWith(clearType: true, clearCategoryId: true)
        : state.copyWith(type: type, clearCategoryId: true);
  }

  void setCategoryId(String? categoryId) {
    state = categoryId == null
        ? state.copyWith(clearCategoryId: true)
        : state.copyWith(categoryId: categoryId);
  }

  void setDateRange({DateTime? startDate, DateTime? endDate}) {
    if (startDate == null && endDate == null) {
      state = state.copyWith(clearStartDate: true, clearEndDate: true);
    } else {
      state = state.copyWith(startDate: startDate, endDate: endDate);
    }
  }

  void setSort(TransactionSort sort) {
    state = state.copyWith(sort: sort);
  }

  void clearAll() {
    state = const TransactionFilter();
  }
}

final transactionFilterProvider =
    NotifierProvider<TransactionFilterNotifier, TransactionFilter>(
      TransactionFilterNotifier.new,
    );

/// Reactive stream of transactions matching the current [transactionFilterProvider].
final filteredTransactionsProvider =
    StreamProvider.autoDispose<List<TransactionRecord>>((ref) {
      final userId = ref.watch(activeUserIdProvider);
      final filter = ref.watch(transactionFilterProvider);
      return ref
          .watch(transactionRepositoryProvider)
          .watchTransactions(userId: userId, filter: filter);
    });

/// Handles create, update, and soft-delete mutations for transactions.
class TransactionController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<void> saveTransaction({
    TransactionRecord? existing,
    required String categoryId,
    required TransactionType type,
    required int amountMinor,
    required String currencyCode,
    required DateTime occurredAt,
    String? note,
    PaymentMethod? paymentMethod,
  }) async {
    state = const AsyncLoading();
    final repo = ref.read(transactionRepositoryProvider);
    final userId = ref.read(activeUserIdProvider);
    final now = DateTime.now().toUtc();

    final result = await AsyncValue.guard(() async {
      if (existing == null) {
        final record = TransactionRecord(
          id: _uuid.v4(),
          userId: userId,
          categoryId: categoryId,
          type: type,
          amountMinor: amountMinor,
          currencyCode: currencyCode,
          occurredAt: occurredAt.toUtc(),
          note: note,
          paymentMethod: paymentMethod,
          createdAt: now,
          updatedAt: now,
        );
        await repo.create(record);
      } else {
        final updated = existing.copyWith(
          categoryId: categoryId,
          type: type,
          amountMinor: amountMinor,
          currencyCode: currencyCode,
          occurredAt: occurredAt.toUtc(),
          note: note,
          clearNote: note == null || note.trim().isEmpty,
          paymentMethod: paymentMethod,
          clearPaymentMethod: paymentMethod == null,
          updatedAt: now,
        );
        await repo.update(updated);
      }
    });
    if (ref.mounted) {
      state = result;
    }
    if (result.hasError) {
      Error.throwWithStackTrace(result.error!, result.stackTrace!);
    }
  }

  Future<void> deleteTransaction(String id) async {
    state = const AsyncLoading();
    final repo = ref.read(transactionRepositoryProvider);
    final result = await AsyncValue.guard(() => repo.softDelete(id));
    if (ref.mounted) {
      state = result;
    }
    if (result.hasError) {
      Error.throwWithStackTrace(result.error!, result.stackTrace!);
    }
  }
}

final transactionControllerProvider =
    NotifierProvider<TransactionController, AsyncValue<void>>(
      TransactionController.new,
    );
