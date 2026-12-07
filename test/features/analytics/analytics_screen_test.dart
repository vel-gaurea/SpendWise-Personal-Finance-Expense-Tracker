import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendwise/app/app.dart';
import 'package:spendwise/core/database/app_database.dart';
import 'package:spendwise/core/database/database_providers.dart';
import 'package:spendwise/core/database/seed/default_categories.dart';
import 'package:spendwise/features/auth/data/token_storage.dart';
import 'package:spendwise/features/auth/presentation/auth_providers.dart';
import 'package:spendwise/features/transactions/data/drift_transaction_repository.dart';
import 'package:spendwise/features/transactions/domain/transaction_record.dart';

import '../../test_helpers.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets('Analytics renders charts and category breakdown from DB', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final txRepo = DriftTransactionRepository(db);
      final now = DateTime.now();

      await txRepo.create(
        TransactionRecord(
          id: 'tx-a-inc',
          userId: DefaultCategories.localUserId,
          categoryId: 'cat-inc-salary',
          type: TransactionType.income,
          amountMinor: 400000,
          currencyCode: 'INR',
          occurredAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await txRepo.create(
        TransactionRecord(
          id: 'tx-a-exp',
          userId: DefaultCategories.localUserId,
          categoryId: 'cat-exp-food',
          type: TransactionType.expense,
          amountMinor: 100000,
          currencyCode: 'INR',
          occurredAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
            authSessionProvider.overrideWith(authenticatedSessionOverride()),
          ],
          child: const SpendWiseApp(enablePlatformListeners: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Analytics').last);
      await tester.pumpAndSettle();

      expect(find.text('Income vs. Expenses'), findsOneWidget);
      expect(find.text('Expense Breakdown by Category'), findsOneWidget);
      expect(find.text('Highest-Spending Categories'), findsOneWidget);
      expect(find.text('Food & Dining'), findsOneWidget);
      expect(find.text('₹1,000.00 (100.0%)'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(() => db.close());
    }
  });
}
