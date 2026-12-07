import 'package:flutter_test/flutter_test.dart';
import 'package:spendwise/features/budgets/domain/budget.dart';
import 'package:spendwise/features/budgets/domain/budget_progress.dart';
import 'package:spendwise/features/transactions/domain/transaction_record.dart';

void main() {
  group('BudgetProgressCalculator', () {
    final decStart = DateTime(2026, 12, 1);

    Budget makeBudget({
      required String id,
      String? categoryId,
      required int limitMinor,
      DateTime? monthStart,
      DateTime? deletedAt,
    }) {
      final now = DateTime.utc(2026, 12, 1);
      return Budget(
        id: id,
        userId: 'local-user',
        categoryId: categoryId,
        periodStart: monthStart ?? decStart,
        amountMinor: limitMinor,
        currencyCode: 'INR',
        createdAt: now,
        updatedAt: now,
        deletedAt: deletedAt,
      );
    }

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

    test(
      'computes onTrack, approachingLimit, and exceeded states accurately',
      () {
        final budgets = [
          makeBudget(id: 'b-overall', limitMinor: 100000),
          makeBudget(
            id: 'b-food',
            categoryId: 'cat-exp-food',
            limitMinor: 50000,
          ),
          makeBudget(
            id: 'b-transport',
            categoryId: 'cat-exp-transport',
            limitMinor: 20000,
          ),
        ];

        final transactions = [
          // Food: 42,000 / 50,000 = 84% -> approachingLimit
          makeTx(
            id: 't1',
            categoryId: 'cat-exp-food',
            type: TransactionType.expense,
            amountMinor: 42000,
            occurredAt: DateTime(2026, 12, 5, 10),
          ),
          // Transport: 25,000 / 20,000 = 125% -> exceeded
          makeTx(
            id: 't2',
            categoryId: 'cat-exp-transport',
            type: TransactionType.expense,
            amountMinor: 25000,
            occurredAt: DateTime(2026, 12, 12, 15),
          ),
          // Income must not count toward expense budgets.
          makeTx(
            id: 't-inc',
            categoryId: 'cat-inc-salary',
            type: TransactionType.income,
            amountMinor: 500000,
            occurredAt: DateTime(2026, 12, 1),
          ),
        ];

        final results = BudgetProgressCalculator.computeForMonth(
          budgets: budgets,
          transactions: transactions,
          monthStart: decStart,
        );

        expect(results, hasLength(3));

        // Overall: 67,000 / 100,000 = 67% -> onTrack
        final overall = results.firstWhere((r) => r.budget.id == 'b-overall');
        expect(overall.spentMinor, 67000);
        expect(overall.remainingMinor, 33000);
        expect(overall.utilizationPercent, 67);
        expect(overall.status, BudgetHealthStatus.onTrack);

        final food = results.firstWhere((r) => r.budget.id == 'b-food');
        expect(food.spentMinor, 42000);
        expect(food.remainingMinor, 8000);
        expect(food.utilizationPercent, 84);
        expect(food.status, BudgetHealthStatus.approachingLimit);

        final transport = results.firstWhere(
          (r) => r.budget.id == 'b-transport',
        );
        expect(transport.spentMinor, 25000);
        expect(transport.remainingMinor, -5000);
        expect(transport.utilizationPercent, 125);
        expect(transport.status, BudgetHealthStatus.exceeded);
      },
    );

    test('respects strict month boundaries and ignores deleted items', () {
      final budgets = [
        makeBudget(id: 'b-dec', limitMinor: 50000),
        makeBudget(
          id: 'b-nov',
          limitMinor: 50000,
          monthStart: DateTime(2026, 11, 1),
        ),
        makeBudget(
          id: 'b-deleted',
          limitMinor: 50000,
          deletedAt: DateTime(2026, 12, 2),
        ),
      ];

      final transactions = [
        makeTx(
          id: 'prev-month',
          categoryId: 'cat-exp-food',
          type: TransactionType.expense,
          amountMinor: 10000,
          occurredAt: DateTime(2026, 11, 30, 23, 59),
        ),
        makeTx(
          id: 'dec-first',
          categoryId: 'cat-exp-food',
          type: TransactionType.expense,
          amountMinor: 15000,
          occurredAt: DateTime(2026, 12, 1, 0, 0),
        ),
        makeTx(
          id: 'next-month',
          categoryId: 'cat-exp-food',
          type: TransactionType.expense,
          amountMinor: 10000,
          occurredAt: DateTime(2027, 1, 1, 0, 0),
        ),
        makeTx(
          id: 'deleted-tx',
          categoryId: 'cat-exp-food',
          type: TransactionType.expense,
          amountMinor: 20000,
          occurredAt: DateTime(2026, 12, 5),
          deletedAt: DateTime(2026, 12, 6),
        ),
      ];

      final results = BudgetProgressCalculator.computeForMonth(
        budgets: budgets,
        transactions: transactions,
        monthStart: decStart,
      );

      expect(results, hasLength(1));
      expect(results.first.budget.id, 'b-dec');
      expect(results.first.spentMinor, 15000);
      expect(results.first.remainingMinor, 35000);
    });
  });
}
