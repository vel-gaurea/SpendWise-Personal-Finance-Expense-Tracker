import 'package:flutter_test/flutter_test.dart';
import 'package:spendwise/features/analytics/domain/analytics_summary.dart';
import 'package:spendwise/features/transactions/domain/transaction_record.dart';

void main() {
  group('AnalyticsCalculator', () {
    final now = DateTime(2026, 12, 15, 10, 0);

    TransactionRecord makeTx({
      required String id,
      required String categoryId,
      required TransactionType type,
      required int amountMinor,
      required DateTime occurredAt,
      DateTime? deletedAt,
    }) {
      return TransactionRecord(
        id: id,
        userId: 'local-user',
        categoryId: categoryId,
        type: type,
        amountMinor: amountMinor,
        currencyCode: 'INR',
        occurredAt: occurredAt,
        createdAt: occurredAt,
        updatedAt: occurredAt,
        deletedAt: deletedAt,
      );
    }

    test('aggregates monthly buckets and ranks expense categories', () {
      final txs = [
        makeTx(
          id: 'oct-inc',
          categoryId: 'cat-inc-salary',
          type: TransactionType.income,
          amountMinor: 500000,
          occurredAt: DateTime(2026, 10, 5),
        ),
        makeTx(
          id: 'nov-exp-food',
          categoryId: 'cat-exp-food',
          type: TransactionType.expense,
          amountMinor: 30000,
          occurredAt: DateTime(2026, 11, 10),
        ),
        makeTx(
          id: 'dec-exp-rent',
          categoryId: 'cat-exp-housing',
          type: TransactionType.expense,
          amountMinor: 150000,
          occurredAt: DateTime(2026, 12, 2),
        ),
        makeTx(
          id: 'dec-exp-food',
          categoryId: 'cat-exp-food',
          type: TransactionType.expense,
          amountMinor: 20000,
          occurredAt: DateTime(2026, 12, 12),
        ),
        // Outside 3-month window (Sep) -> excluded.
        makeTx(
          id: 'sep-old',
          categoryId: 'cat-exp-food',
          type: TransactionType.expense,
          amountMinor: 90000,
          occurredAt: DateTime(2026, 9, 30, 23, 59),
        ),
        // Soft-deleted -> excluded.
        makeTx(
          id: 'deleted',
          categoryId: 'cat-exp-food',
          type: TransactionType.expense,
          amountMinor: 90000,
          occurredAt: DateTime(2026, 12, 3),
          deletedAt: DateTime(2026, 12, 4),
        ),
      ];

      final report = AnalyticsCalculator.compute(
        transactions: txs,
        filter: const AnalyticsFilter(preset: AnalyticsRangePreset.last3Months),
        now: now,
      );

      expect(report.totalIncomeMinor, 500000);
      expect(report.totalExpenseMinor, 200000);
      expect(report.netMinor, 300000);
      expect(report.transactionCount, 4);

      expect(report.monthlyBuckets.map((b) => b.monthStart.month), [
        10,
        11,
        12,
      ]);
      expect(report.monthlyBuckets[0].incomeMinor, 500000);
      expect(report.monthlyBuckets[2].expenseMinor, 170000);

      // Highest spending category first: Housing (150k = 75%), Food (50k = 25%).
      expect(report.categoryBreakdown, hasLength(2));
      expect(report.categoryBreakdown[0].categoryId, 'cat-exp-housing');
      expect(report.categoryBreakdown[0].totalMinor, 150000);
      expect(report.categoryBreakdown[0].sharePercent, closeTo(75.0, 0.01));

      expect(report.categoryBreakdown[1].categoryId, 'cat-exp-food');
      expect(report.categoryBreakdown[1].totalMinor, 50000);
      expect(report.categoryBreakdown[1].transactionCount, 2);
      expect(report.categoryBreakdown[1].sharePercent, closeTo(25.0, 0.01));
    });

    test('returns empty report when no transactions match range', () {
      final report = AnalyticsCalculator.compute(
        transactions: const [],
        filter: const AnalyticsFilter(preset: AnalyticsRangePreset.thisMonth),
        now: now,
      );

      expect(report.isEmpty, isTrue);
      expect(report.categoryBreakdown, isEmpty);
      expect(report.monthlyBuckets, isEmpty);
    });
  });
}
