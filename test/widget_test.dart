import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendwise/app/app.dart';
import 'package:spendwise/app/theme/app_colors.dart';
import 'package:spendwise/app/theme/app_theme.dart';
import 'package:spendwise/core/database/app_database.dart';
import 'package:spendwise/core/database/database_providers.dart';
import 'package:spendwise/features/auth/data/token_storage.dart';
import 'package:spendwise/features/auth/presentation/auth_providers.dart';
import 'package:spendwise/features/settings/presentation/settings_screen.dart';

import 'test_helpers.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  AppDatabase createTestDb() => AppDatabase.forTesting(NativeDatabase.memory());

  Future<void> disposeWidgetTreeAndDb(
    WidgetTester tester,
    AppDatabase db,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(() => db.close());
  }

  testWidgets('App shell renders NavigationBar on mobile and switches tabs', (
    WidgetTester tester,
  ) async {
    final db = createTestDb();
    try {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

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

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      await tester.tap(find.text('Transactions').last);
      await tester.pumpAndSettle();
      expect(find.text('No transactions yet'), findsOneWidget);

      await tester.tap(find.text('Budgets').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('No budgets for'), findsOneWidget);

      await tester.tap(find.text('Analytics').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('No data for'), findsOneWidget);
    } finally {
      await disposeWidgetTreeAndDb(tester, db);
    }
  });

  testWidgets('App shell renders NavigationRail on wide screens', (
    WidgetTester tester,
  ) async {
    final db = createTestDb();
    try {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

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

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    } finally {
      await disposeWidgetTreeAndDb(tester, db);
    }
  });

  testWidgets('Settings screen opens and updates ThemeMode', (
    WidgetTester tester,
  ) async {
    final db = createTestDb();
    try {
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

      await tester.tap(find.byTooltip('Profile & Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Profile & Settings'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(container.read(themeModeProvider), ThemeMode.system);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      expect(container.read(themeModeProvider), ThemeMode.dark);
    } finally {
      await disposeWidgetTreeAndDb(tester, db);
    }
  });

  test('Light and dark themes include SpendWiseColors extension', () {
    expect(AppTheme.light.extension<SpendWiseColors>(), SpendWiseColors.light);
    expect(AppTheme.dark.extension<SpendWiseColors>(), SpendWiseColors.dark);
  });
}
