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

  testWidgets('Create, edit, and delete monthly budgets synced with spending', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final txRepo = DriftTransactionRepository(db);
      final now = DateTime.now();

      await txRepo.create(
        TransactionRecord(
          id: 'tx-budget-food',
          userId: DefaultCategories.localUserId,
          categoryId: 'cat-exp-food',
          type: TransactionType.expense,
          amountMinor: 90000,
          currencyCode: 'INR',
          occurredAt: now,
          note: 'Dining',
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

      await tester.tap(find.text('Budgets').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('No budgets for'), findsOneWidget);

      // Add an Overall Monthly Budget of ₹1,000.00 (90% used -> Approaching limit).
      await tester.tap(find.text('Add Budget').first);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Monthly Limit'),
        '1000',
      );
      await tester.tap(find.text('Save Budget'));
      await tester.pumpAndSettle();

      expect(find.text('Overall Monthly Budget'), findsAtLeastNWidgets(1));
      expect(find.text('Approaching limit · 90%'), findsAtLeastNWidgets(1));
      expect(find.text('₹100.00 left'), findsAtLeastNWidgets(1));

      // Edit limit down to ₹800.00 -> Exceeded (112%).
      await tester.tap(find.text('Overall Monthly Budget').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Monthly Limit'),
        '800',
      );
      await tester.tap(find.text('Save Budget Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Exceeded · 112%'), findsAtLeastNWidgets(1));
      expect(find.text('Over by ₹100.00'), findsAtLeastNWidgets(1));

      // Delete budget with confirmation dialog.
      await tester.tap(find.text('Overall Monthly Budget').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete budget'));
      await tester.pumpAndSettle();
      expect(find.text('Delete budget?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.textContaining('No budgets for'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(() => db.close());
    }
  });
}
