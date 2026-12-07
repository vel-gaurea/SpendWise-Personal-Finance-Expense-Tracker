import 'package:flutter_test/flutter_test.dart';
import 'package:spendwise/features/dashboard/domain/financial_summary.dart';
import 'package:spendwise/features/transactions/domain/transaction_record.dart';

TransactionRecord _tx({
  required String id,
  required TransactionType type,
  required int amountMinor,
  required DateTime occurredAt,
  DateTime? deletedAt,
}) {
  return TransactionRecord(
    id: id,
    userId: 'local-user',
    categoryId: type == TransactionType.income
        ? 'cat-inc-salary'
        : 'cat-exp-food',
    type: type,
    amountMinor: amountMinor,
    currencyCode: 'INR',
    occurredAt: occurredAt,
    createdAt: occurredAt,
    updatedAt: occurredAt,
    deletedAt: deletedAt,
  );
}

void main() {
  group('FinancialSummaryCalculator', () {
    final referenceNow = DateTime(2026, 12, 15, 14, 0);

    test(
      'computes period totals and overall balance with exact month boundaries',
      () {
        final fixtures = [
          // Last month (Nov 30 23:59) -> excluded from This Month, included in overall & Last Month.
          _tx(
            id: 'nov-income',
            type: TransactionType.income,
            amountMinor: 100000,
            occurredAt: DateTime(2026, 11, 30, 23, 59),
          ),
          // Exact start of This Month (Dec 1 00:00) -> included in This Month.
          _tx(
            id: 'dec-start',
            type: TransactionType.income,
            amountMinor: 500000,
            occurredAt: DateTime(2026, 12, 1, 0, 0),
          ),
          _tx(
            id: 'dec-exp-1',
            type: TransactionType.expense,
            amountMinor: 120000,
            occurredAt: DateTime(2026, 12, 10, 12, 0),
          ),
          // Soft-deleted -> ignored everywhere.
          _tx(
            id: 'deleted',
            type: TransactionType.expense,
            amountMinor: 999999,
            occurredAt: DateTime(2026, 12, 12),
            deletedAt: DateTime(2026, 12, 13),
          ),
          // Next month boundary (Jan 1 00:00) -> excluded from This Month.
          _tx(
            id: 'jan-next',
            type: TransactionType.expense,
            amountMinor: 10000,
            occurredAt: DateTime(2027, 1, 1, 0, 0),
          ),
        ];

        final thisMonth = FinancialSummaryCalculator.compute(
          transactions: fixtures,
          period: DashboardPeriod.thisMonth,
          now: referenceNow,
        );

        expect(thisMonth.overallBalanceMinor, 100000 + 500000 - 120000 - 10000);
        expect(thisMonth.periodIncomeMinor, 500000);
        expect(thisMonth.periodExpenseMinor, 120000);
        expect(thisMonth.periodNetMinor, 380000);
        expect(thisMonth.periodTransactionCount, 2);

        final lastMonth = FinancialSummaryCalculator.compute(
          transactions: fixtures,
          period: DashboardPeriod.lastMonth,
          now: referenceNow,
        );

        expect(lastMonth.periodIncomeMinor, 100000);
        expect(lastMonth.periodExpenseMinor, 0);
        expect(lastMonth.periodNetMinor, 100000);
        expect(lastMonth.periodTransactionCount, 1);
      },
    );

    test('handles empty transactions safely', () {
      final summary = FinancialSummaryCalculator.compute(
        transactions: const [],
        period: DashboardPeriod.thisMonth,
        now: referenceNow,
      );

      expect(summary.overallBalanceMinor, 0);
      expect(summary.periodIncomeMinor, 0);
      expect(summary.periodExpenseMinor, 0);
      expect(summary.periodNetMinor, 0);
      expect(summary.recentTransactions, isEmpty);
      expect(summary.dailyExpenses, isEmpty);
    });
  });
}
