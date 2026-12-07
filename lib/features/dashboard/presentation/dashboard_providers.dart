import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../transactions/domain/transaction_record.dart';
import '../domain/financial_summary.dart';

/// Selected period filter for the Dashboard.
class DashboardPeriodNotifier extends Notifier<DashboardPeriod> {
  @override
  DashboardPeriod build() => DashboardPeriod.thisMonth;

  void setPeriod(DashboardPeriod period) {
    state = period;
  }
}

final dashboardPeriodProvider =
    NotifierProvider<DashboardPeriodNotifier, DashboardPeriod>(
      DashboardPeriodNotifier.new,
    );

/// Reactive stream of all active transactions for summary & analytics.
final allActiveTransactionsProvider =
    StreamProvider.autoDispose<List<TransactionRecord>>((ref) {
      final userId = ref.watch(activeUserIdProvider);
      return ref
          .watch(transactionRepositoryProvider)
          .watchTransactions(userId: userId);
    });

/// Derived financial summary for the currently selected [dashboardPeriodProvider].
final dashboardSummaryProvider =
    Provider.autoDispose<AsyncValue<FinancialSummary>>((ref) {
      final period = ref.watch(dashboardPeriodProvider);
      final currencyCode = ref.watch(defaultCurrencyProvider);
      final transactionsAsync = ref.watch(allActiveTransactionsProvider);
      return transactionsAsync.whenData(
        (transactions) => FinancialSummaryCalculator.compute(
          transactions: transactions,
          period: period,
          currencyCode: currencyCode,
        ),
      );
    });
