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

  testWidgets('Dashboard displays accurate totals from local database', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final txRepo = DriftTransactionRepository(db);
    final now = DateTime.now();

    await txRepo.create(
      TransactionRecord(
        id: 'tx-inc-1',
        userId: DefaultCategories.localUserId,
        categoryId: 'cat-inc-salary',
        type: TransactionType.income,
        amountMinor: 500000,
        currencyCode: 'INR',
        occurredAt: now,
        note: 'Monthly salary',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await txRepo.create(
      TransactionRecord(
        id: 'tx-exp-1',
        userId: DefaultCategories.localUserId,
        categoryId: 'cat-exp-food',
        type: TransactionType.expense,
        amountMinor: 125000,
        currencyCode: 'INR',
        occurredAt: now,
        note: 'Dinner out',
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

    expect(find.text('Current Balance'), findsOneWidget);
    expect(find.text('₹3,750.00'), findsOneWidget);
    expect(find.text('₹5,000.00'), findsOneWidget);
    expect(find.text('₹1,250.00'), findsAtLeastNWidgets(1));
    expect(find.text('+₹3,750.00'), findsOneWidget);
    expect(find.text('Monthly salary'), findsOneWidget);
    expect(find.text('Dinner out'), findsOneWidget);

    // Switch to Last Month -> period shows empty state while overall balance remains.
    await tester.tap(find.text('Last Month'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No transactions in last month'),
      findsOneWidget,
    );
    expect(find.text('₹3,750.00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(() => db.close());
  });
}
