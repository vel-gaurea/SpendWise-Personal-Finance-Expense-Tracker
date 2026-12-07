import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendwise/app/app.dart';
import 'package:spendwise/core/database/app_database.dart';
import 'package:spendwise/core/database/database_providers.dart';
import 'package:spendwise/features/auth/data/token_storage.dart';
import 'package:spendwise/features/auth/presentation/auth_providers.dart';

import '../../test_helpers.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets(
    'Create, edit, search, filter, and delete a transaction offline',
    (WidgetTester tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());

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

      // Navigate to Transactions tab.
      await tester.tap(find.text('Transactions').last);
      await tester.pumpAndSettle();
      expect(find.text('No transactions yet'), findsOneWidget);

      // Open Add Transaction form.
      await tester.tap(find.text('Add Transaction'));
      await tester.pumpAndSettle();
      expect(find.text('Add Transaction'), findsOneWidget);

      // Attempt submit with empty amount -> validation message appears.
      await tester.tap(find.text('Save Transaction'));
      await tester.pumpAndSettle();
      expect(find.text('Amount is required.'), findsOneWidget);

      // Enter valid amount and note, pick Groceries category, and save.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Amount'),
        '250.50',
      );
      await tester.tap(find.text('Groceries'));
      await tester.pumpAndSettle();

      final formScrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      final noteField = find.widgetWithText(TextFormField, 'Note (optional)');
      await tester.scrollUntilVisible(
        noteField,
        200,
        scrollable: formScrollable,
      );
      await tester.enterText(noteField, 'Weekly groceries');

      await tester.tap(find.text('Save Transaction'));
      await tester.pumpAndSettle();

      // Transaction appears in list.
      expect(find.text('Weekly groceries'), findsOneWidget);
      expect(find.text('-₹250.50'), findsOneWidget);

      // Search by note query.
      await tester.enterText(find.byType(TextField).first, 'Weekly');
      await tester.pumpAndSettle();
      expect(find.text('Weekly groceries'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'nonexistent');
      await tester.pumpAndSettle();
      expect(find.text('No matching transactions'), findsOneWidget);

      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly groceries'), findsOneWidget);

      // Filter by Income -> hides the expense transaction.
      await tester.tap(find.widgetWithText(FilterChip, 'Income'));
      await tester.pumpAndSettle();
      expect(find.text('No matching transactions'), findsOneWidget);

      // Clear filters -> expense reappears.
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly groceries'), findsOneWidget);

      // Open Edit Transaction and update note & amount.
      await tester.tap(find.text('Weekly groceries'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Transaction'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Amount'),
        '300',
      );
      await tester.scrollUntilVisible(
        noteField,
        200,
        scrollable: formScrollable,
      );
      await tester.enterText(noteField, 'Updated groceries');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Updated groceries'), findsOneWidget);
      expect(find.text('-₹300.00'), findsOneWidget);

      // Delete with confirmation dialog.
      await tester.tap(find.text('Updated groceries'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete transaction'));
      await tester.pumpAndSettle();
      expect(find.text('Delete transaction?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('No transactions yet'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(() => db.close());
    },
  );
}
