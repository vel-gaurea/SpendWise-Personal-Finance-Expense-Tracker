import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../domain/analytics_summary.dart';

/// Holds the active date-range filter on the Analytics screen.
class AnalyticsFilterNotifier extends Notifier<AnalyticsFilter> {
  @override
  AnalyticsFilter build() => const AnalyticsFilter();

  void setPreset(AnalyticsRangePreset preset) {
    state = AnalyticsFilter(preset: preset);
  }

  void setCustomRange({
    required DateTime startInclusive,
    required DateTime endExclusive,
  }) {
    state = AnalyticsFilter(
      preset: AnalyticsRangePreset.custom,
      customStart: startInclusive,
      customEndExclusive: endExclusive,
    );
  }
}

final analyticsFilterProvider =
    NotifierProvider<AnalyticsFilterNotifier, AnalyticsFilter>(
      AnalyticsFilterNotifier.new,
    );

/// Derived analytics report computed from the shared transaction stream.
final analyticsReportProvider =
    Provider.autoDispose<AsyncValue<AnalyticsReport>>((ref) {
      final filter = ref.watch(analyticsFilterProvider);
      final currencyCode = ref.watch(defaultCurrencyProvider);
      final transactionsAsync = ref.watch(allActiveTransactionsProvider);
      return transactionsAsync.whenData(
        (transactions) => AnalyticsCalculator.compute(
          transactions: transactions,
          filter: filter,
          currencyCode: currencyCode,
        ),
      );
    });
