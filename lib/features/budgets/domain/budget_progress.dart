import '../../dashboard/domain/financial_summary.dart';
import '../../transactions/domain/transaction_record.dart';
import 'budget.dart';

/// Budget utilization threshold state.
enum BudgetHealthStatus {
  onTrack('On track'),
  approachingLimit('Approaching limit'),
  exceeded('Exceeded');

  const BudgetHealthStatus(this.label);
  final String label;
}

/// Computed spending progress for a single [Budget] in its target month.
class BudgetProgress {
  const BudgetProgress({
    required this.budget,
    required this.spentMinor,
    required this.remainingMinor,
    required this.utilizationPercent,
    required this.progressFraction,
    required this.status,
  });

  final Budget budget;
  final int spentMinor;
  final int remainingMinor;
  final int utilizationPercent;
  final double progressFraction;
  final BudgetHealthStatus status;
}

/// Single source of truth for monthly budget spending and utilization math.
abstract final class BudgetProgressCalculator {
  static const int approachingThresholdPercent = 80;

  static List<BudgetProgress> computeForMonth({
    required List<Budget> budgets,
    required List<TransactionRecord> transactions,
    required DateTime monthStart,
  }) {
    final normalizedStart = BudgetValidator.normalizeMonthStart(monthStart);
    final nextMonthStart = DateTime(
      normalizedStart.year,
      normalizedStart.month + 1,
    );
    final range = DatePeriodRange(
      startInclusive: normalizedStart,
      endExclusive: nextMonthStart,
    );

    // Pre-aggregate monthly expenses by currency and category using integer sums.
    final totalByCurrency = <String, int>{};
    final byCurrencyCategory = <String, Map<String, int>>{};

    for (final tx in transactions) {
      if (tx.deletedAt != null) continue;
      if (tx.type != TransactionType.expense) continue;
      if (!range.contains(tx.occurredAt)) continue;

      final currency = tx.currencyCode.trim().toUpperCase();
      totalByCurrency[currency] =
          (totalByCurrency[currency] ?? 0) + tx.amountMinor;
      final categoryTotals = byCurrencyCategory.putIfAbsent(
        currency,
        () => <String, int>{},
      );
      categoryTotals[tx.categoryId] =
          (categoryTotals[tx.categoryId] ?? 0) + tx.amountMinor;
    }

    final results = <BudgetProgress>[];
    for (final budget in budgets) {
      if (budget.deletedAt != null) continue;
      if (budget.periodStart.year != normalizedStart.year ||
          budget.periodStart.month != normalizedStart.month) {
        continue;
      }

      final currency = budget.currencyCode.trim().toUpperCase();
      final spentMinor = budget.categoryId == null
          ? (totalByCurrency[currency] ?? 0)
          : (byCurrencyCategory[currency]?[budget.categoryId!] ?? 0);

      final limitMinor = budget.amountMinor;
      final remainingMinor = limitMinor - spentMinor;
      final utilizationPercent = limitMinor <= 0
          ? 0
          : (spentMinor * 100) ~/ limitMinor;

      final BudgetHealthStatus status;
      if (spentMinor > limitMinor) {
        status = BudgetHealthStatus.exceeded;
      } else if (spentMinor * 100 >= limitMinor * approachingThresholdPercent) {
        status = BudgetHealthStatus.approachingLimit;
      } else {
        status = BudgetHealthStatus.onTrack;
      }

      final progressFraction = limitMinor <= 0
          ? 0.0
          : (spentMinor / limitMinor).clamp(0.0, 1.0);

      results.add(
        BudgetProgress(
          budget: budget,
          spentMinor: spentMinor,
          remainingMinor: remainingMinor,
          utilizationPercent: utilizationPercent,
          progressFraction: progressFraction,
          status: status,
        ),
      );
    }

    return results;
  }
}
