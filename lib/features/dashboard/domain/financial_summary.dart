import '../../transactions/domain/transaction_record.dart';

/// Selectable summary periods on the Dashboard.
enum DashboardPeriod {
  thisMonth('This Month'),
  lastMonth('Last Month'),
  last30Days('Last 30 Days'),
  allTime('All Time');

  const DashboardPeriod(this.label);
  final String label;
}

/// Half-open date range `[startInclusive, endExclusive)` in local calendar time.
class DatePeriodRange {
  const DatePeriodRange({this.startInclusive, this.endExclusive});

  final DateTime? startInclusive;
  final DateTime? endExclusive;

  bool contains(DateTime occurredAt) {
    final local = occurredAt.toLocal();
    if (startInclusive != null && local.isBefore(startInclusive!)) {
      return false;
    }
    if (endExclusive != null && !local.isBefore(endExclusive!)) {
      return false;
    }
    return true;
  }
}

/// Daily expense aggregate used for compact dashboard spending trends.
class DailyExpensePoint {
  const DailyExpensePoint({required this.day, required this.expenseMinor});

  final DateTime day;
  final int expenseMinor;
}

/// Aggregated financial metrics derived from [TransactionRecord]s.
class FinancialSummary {
  const FinancialSummary({
    required this.overallBalanceMinor,
    required this.periodIncomeMinor,
    required this.periodExpenseMinor,
    required this.periodNetMinor,
    required this.periodTransactionCount,
    required this.recentTransactions,
    required this.dailyExpenses,
    required this.currencyCode,
  });

  final int overallBalanceMinor;
  final int periodIncomeMinor;
  final int periodExpenseMinor;
  final int periodNetMinor;
  final int periodTransactionCount;
  final List<TransactionRecord> recentTransactions;
  final List<DailyExpensePoint> dailyExpenses;
  final String currencyCode;
}

/// Single source of truth for dashboard financial calculations.
abstract final class FinancialSummaryCalculator {
  static DatePeriodRange rangeForPeriod(
    DashboardPeriod period, {
    DateTime? now,
  }) {
    final localNow = (now ?? DateTime.now()).toLocal();
    switch (period) {
      case DashboardPeriod.thisMonth:
        final start = DateTime(localNow.year, localNow.month);
        final end = DateTime(localNow.year, localNow.month + 1);
        return DatePeriodRange(startInclusive: start, endExclusive: end);
      case DashboardPeriod.lastMonth:
        final start = DateTime(localNow.year, localNow.month - 1);
        final end = DateTime(localNow.year, localNow.month);
        return DatePeriodRange(startInclusive: start, endExclusive: end);
      case DashboardPeriod.last30Days:
        final todayStart = DateTime(
          localNow.year,
          localNow.month,
          localNow.day,
        );
        final start = todayStart.subtract(const Duration(days: 29));
        final end = todayStart.add(const Duration(days: 1));
        return DatePeriodRange(startInclusive: start, endExclusive: end);
      case DashboardPeriod.allTime:
        return const DatePeriodRange();
    }
  }

  /// Computes dashboard totals from active [transactions] using integer minor
  /// units only.
  static FinancialSummary compute({
    required List<TransactionRecord> transactions,
    required DashboardPeriod period,
    String currencyCode = 'INR',
    DateTime? now,
    int recentLimit = 5,
  }) {
    final normalizedCurrency = currencyCode.trim().toUpperCase();
    final range = rangeForPeriod(period, now: now);

    var overallIncome = 0;
    var overallExpense = 0;
    var periodIncome = 0;
    var periodExpense = 0;
    var periodCount = 0;

    final periodTransactions = <TransactionRecord>[];
    final dailyExpenseMap = <DateTime, int>{};

    for (final tx in transactions) {
      if (tx.deletedAt != null) continue;
      if (tx.currencyCode.toUpperCase() != normalizedCurrency) continue;

      if (tx.type == TransactionType.income) {
        overallIncome += tx.amountMinor;
      } else {
        overallExpense += tx.amountMinor;
      }

      if (range.contains(tx.occurredAt)) {
        periodCount++;
        periodTransactions.add(tx);
        if (tx.type == TransactionType.income) {
          periodIncome += tx.amountMinor;
        } else {
          periodExpense += tx.amountMinor;
          final local = tx.occurredAt.toLocal();
          final dayKey = DateTime(local.year, local.month, local.day);
          dailyExpenseMap[dayKey] =
              (dailyExpenseMap[dayKey] ?? 0) + tx.amountMinor;
        }
      }
    }

    periodTransactions.sort((a, b) {
      final dateCmp = b.occurredAt.compareTo(a.occurredAt);
      if (dateCmp != 0) return dateCmp;
      return b.createdAt.compareTo(a.createdAt);
    });

    final sortedDays = dailyExpenseMap.keys.toList()..sort();
    final recentDays = sortedDays.length > 7
        ? sortedDays.sublist(sortedDays.length - 7)
        : sortedDays;

    return FinancialSummary(
      overallBalanceMinor: overallIncome - overallExpense,
      periodIncomeMinor: periodIncome,
      periodExpenseMinor: periodExpense,
      periodNetMinor: periodIncome - periodExpense,
      periodTransactionCount: periodCount,
      recentTransactions: periodTransactions
          .take(recentLimit)
          .toList(growable: false),
      dailyExpenses: [
        for (final day in recentDays)
          DailyExpensePoint(day: day, expenseMinor: dailyExpenseMap[day]!),
      ],
      currencyCode: normalizedCurrency,
    );
  }
}
