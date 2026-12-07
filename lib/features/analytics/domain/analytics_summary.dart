import '../../dashboard/domain/financial_summary.dart';
import '../../transactions/domain/transaction_record.dart';

/// Date-range presets for the Analytics screen.
enum AnalyticsRangePreset {
  thisMonth('This Month'),
  last3Months('3 Months'),
  last6Months('6 Months'),
  thisYear('This Year'),
  custom('Custom');

  const AnalyticsRangePreset(this.label);
  final String label;
}

/// Active date-range filter state for analytics.
class AnalyticsFilter {
  const AnalyticsFilter({
    this.preset = AnalyticsRangePreset.last3Months,
    this.customStart,
    this.customEndExclusive,
  });

  final AnalyticsRangePreset preset;
  final DateTime? customStart;
  final DateTime? customEndExclusive;
}

/// Aggregated expense share for a single category.
class CategorySpendBreakdown {
  const CategorySpendBreakdown({
    required this.categoryId,
    required this.totalMinor,
    required this.sharePercent,
    required this.transactionCount,
  });

  final String categoryId;
  final int totalMinor;
  final double sharePercent;
  final int transactionCount;
}

/// Monthly income vs. expense bucket for trend charts.
class MonthlyCashFlowBucket {
  const MonthlyCashFlowBucket({
    required this.monthStart,
    required this.incomeMinor,
    required this.expenseMinor,
  });

  final DateTime monthStart;
  final int incomeMinor;
  final int expenseMinor;

  int get netMinor => incomeMinor - expenseMinor;
}

/// Complete analytics dataset derived from [TransactionRecord]s.
class AnalyticsReport {
  const AnalyticsReport({
    required this.totalIncomeMinor,
    required this.totalExpenseMinor,
    required this.netMinor,
    required this.categoryBreakdown,
    required this.monthlyBuckets,
    required this.currencyCode,
    required this.transactionCount,
  });

  final int totalIncomeMinor;
  final int totalExpenseMinor;
  final int netMinor;
  final List<CategorySpendBreakdown> categoryBreakdown;
  final List<MonthlyCashFlowBucket> monthlyBuckets;
  final String currencyCode;
  final int transactionCount;

  bool get isEmpty => transactionCount == 0;
}

/// Pure domain aggregation engine for SpendWise analytics.
abstract final class AnalyticsCalculator {
  static DatePeriodRange resolveRange(AnalyticsFilter filter, {DateTime? now}) {
    final localNow = (now ?? DateTime.now()).toLocal();
    final nextMonthStart = DateTime(localNow.year, localNow.month + 1);

    switch (filter.preset) {
      case AnalyticsRangePreset.thisMonth:
        return DatePeriodRange(
          startInclusive: DateTime(localNow.year, localNow.month),
          endExclusive: nextMonthStart,
        );
      case AnalyticsRangePreset.last3Months:
        return DatePeriodRange(
          startInclusive: DateTime(localNow.year, localNow.month - 2),
          endExclusive: nextMonthStart,
        );
      case AnalyticsRangePreset.last6Months:
        return DatePeriodRange(
          startInclusive: DateTime(localNow.year, localNow.month - 5),
          endExclusive: nextMonthStart,
        );
      case AnalyticsRangePreset.thisYear:
        return DatePeriodRange(
          startInclusive: DateTime(localNow.year, 1),
          endExclusive: DateTime(localNow.year + 1, 1),
        );
      case AnalyticsRangePreset.custom:
        return DatePeriodRange(
          startInclusive: filter.customStart,
          endExclusive: filter.customEndExclusive,
        );
    }
  }

  static AnalyticsReport compute({
    required List<TransactionRecord> transactions,
    required AnalyticsFilter filter,
    String currencyCode = 'INR',
    DateTime? now,
  }) {
    final normalizedCurrency = currencyCode.trim().toUpperCase();
    final range = resolveRange(filter, now: now);

    var totalIncome = 0;
    var totalExpense = 0;
    var count = 0;

    final categorySpend = <String, int>{};
    final categoryCounts = <String, int>{};
    final monthlyIncome = <DateTime, int>{};
    final monthlyExpense = <DateTime, int>{};
    final monthsPresent = <DateTime>{};

    for (final tx in transactions) {
      if (tx.deletedAt != null) continue;
      if (tx.currencyCode.toUpperCase() != normalizedCurrency) continue;
      if (!range.contains(tx.occurredAt)) continue;

      count++;
      final local = tx.occurredAt.toLocal();
      final monthKey = DateTime(local.year, local.month);
      monthsPresent.add(monthKey);

      if (tx.type == TransactionType.income) {
        totalIncome += tx.amountMinor;
        monthlyIncome[monthKey] =
            (monthlyIncome[monthKey] ?? 0) + tx.amountMinor;
      } else {
        totalExpense += tx.amountMinor;
        monthlyExpense[monthKey] =
            (monthlyExpense[monthKey] ?? 0) + tx.amountMinor;
        categorySpend[tx.categoryId] =
            (categorySpend[tx.categoryId] ?? 0) + tx.amountMinor;
        categoryCounts[tx.categoryId] =
            (categoryCounts[tx.categoryId] ?? 0) + 1;
      }
    }

    final breakdown = categorySpend.entries.map((entry) {
      final share = totalExpense > 0
          ? (entry.value * 100.0) / totalExpense
          : 0.0;
      return CategorySpendBreakdown(
        categoryId: entry.key,
        totalMinor: entry.value,
        sharePercent: share,
        transactionCount: categoryCounts[entry.key] ?? 0,
      );
    }).toList()..sort((a, b) => b.totalMinor.compareTo(a.totalMinor));

    final sortedMonths = monthsPresent.toList()..sort();
    final buckets = [
      for (final month in sortedMonths)
        MonthlyCashFlowBucket(
          monthStart: month,
          incomeMinor: monthlyIncome[month] ?? 0,
          expenseMinor: monthlyExpense[month] ?? 0,
        ),
    ];

    return AnalyticsReport(
      totalIncomeMinor: totalIncome,
      totalExpenseMinor: totalExpense,
      netMinor: totalIncome - totalExpense,
      categoryBreakdown: breakdown,
      monthlyBuckets: buckets,
      currencyCode: normalizedCurrency,
      transactionCount: count,
    );
  }
}
