import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:spendwise/app/app.dart';
import 'package:spendwise/app/router/app_router.dart';
import 'package:spendwise/app/router/app_routes.dart';
import 'package:spendwise/core/database/app_database.dart';
import 'package:spendwise/core/database/database_providers.dart';
import 'package:spendwise/core/network/api_client.dart';
import 'package:spendwise/core/network/api_exceptions.dart';
import 'package:spendwise/features/auth/data/drift_user_repository.dart';
import 'package:spendwise/features/auth/data/token_storage.dart';
import 'package:spendwise/features/auth/domain/auth_session.dart';
import 'package:spendwise/features/auth/domain/user_profile.dart';
import 'package:spendwise/features/auth/presentation/auth_providers.dart';
import 'package:spendwise/features/auth/presentation/login_screen.dart';
import 'package:spendwise/features/auth/presentation/widgets/login_mascot.dart';

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }
}

ResponseBody _jsonResponse(Object body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  setUpAll(() {
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('ApiException.fromDio', () {
    test('maps 401 and network errors safely', () {
      final opts = RequestOptions(path: '/transactions');
      final unauthorized = ApiException.fromDio(
        DioException(
          requestOptions: opts,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: opts,
            statusCode: 401,
            data: {'message': 'Invalid token'},
          ),
        ),
      );
      expect(unauthorized.isUnauthorized, isTrue);
      expect(unauthorized.statusCode, 401);
      expect(unauthorized.message, 'Invalid token');

      final timeout = ApiException.fromDio(
        DioException(
          requestOptions: opts,
          type: DioExceptionType.connectionTimeout,
        ),
      );
      expect(timeout.isNetworkError, isTrue);
      expect(timeout.message, contains('offline'));
    });
  });

  test(
    'ApiClient attaches Bearer token and clears on failed refresh',
    () async {
      final storage = MemoryTokenStorage();
      await storage.saveTokens(
        accessToken: 'expired-token',
        refreshToken: 'bad-refresh',
      );

      var expiredCallbackCalled = false;
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
      String? seenAuthHeader;
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        seenAuthHeader = options.headers['Authorization'] as String?;
        return _jsonResponse({'message': 'Unauthorized'}, statusCode: 401);
      });

      final client = ApiClient(
        tokenStorage: storage,
        dio: dio,
        onSessionExpired: () async {
          expiredCallbackCalled = true;
        },
      );

      await expectLater(
        client.dio.get<void>('/users/me'),
        throwsA(isA<DioException>()),
      );
      expect(seenAuthHeader, 'Bearer expired-token');
      expect(expiredCallbackCalled, isTrue);
      expect(await storage.readAccessToken(), isNull);
    },
  );

  testWidgets(
    'Unauthenticated user lands on LoginScreen, validates, animates mascot, logs in to Dashboard, and logs out back to LoginScreen',
    (WidgetTester tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final tokenStorage = MemoryTokenStorage();
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        if (options.path == '/auth/login') {
          return _jsonResponse({
            'user': {
              'id': '11111111-1111-4111-8111-111111111111',
              'email': 'alice@spendwise.app',
              'displayName': 'Alice',
              'defaultCurrency': 'INR',
              'createdAt': '2026-12-01T00:00:00.000Z',
              'updatedAt': '2026-12-01T00:00:00.000Z',
            },
            'accessToken': 'access-123',
            'refreshToken': 'refresh-456',
          });
        }
        if (options.path == '/auth/logout') {
          return ResponseBody.fromString('', 204);
        }
        return _jsonResponse({}, statusCode: 404);
      });

      final apiClient = ApiClient(tokenStorage: tokenStorage, dio: dio);

      tester.view.physicalSize = const Size(440, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              tokenStorageProvider.overrideWithValue(tokenStorage),
              apiClientProvider.overrideWithValue(apiClient),
            ],
            child: const SpendWiseApp(enablePlatformListeners: false),
          ),
        );
        await tester.pumpAndSettle();

        // First-time / logged-out user is routed to LoginScreen.
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(LoginMascot), findsOneWidget);

        // Route guard prevents navigating directly to /dashboard when logged out.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(LoginScreen)),
        );
        container.read(appRouterProvider).go(AppRoutes.dashboard);
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);

        // Invalid form triggers validation + sad mascot reactionTick increment.
        final signInBtn = find.widgetWithText(FilledButton, 'Sign In');
        await tester.ensureVisible(signInBtn);
        await tester.tap(signInBtn);
        await tester.pumpAndSettle();
        expect(find.text('Enter a valid email address.'), findsOneWidget);
        expect(find.text('Password is required.'), findsOneWidget);
        var mascot = tester.widget<LoginMascot>(find.byType(LoginMascot));
        expect(mascot.mood, MascotMood.sad);
        expect(mascot.reactionTick, 1);

        // Typing email makes mascot look and track cursor.
        await tester.tap(find.widgetWithText(TextFormField, 'Email'));
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'alice@spendwise.app',
        );
        await tester.pump();
        mascot = tester.widget<LoginMascot>(find.byType(LoginMascot));
        expect(mascot.isLooking, isTrue);
        expect(mascot.lookProgress, greaterThan(0.5));

        // Focusing password raises mascot hands.
        await tester.tap(find.widgetWithText(TextFormField, 'Password'));
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'StrongPass1!',
        );
        await tester.pump();
        mascot = tester.widget<LoginMascot>(find.byType(LoginMascot));
        expect(mascot.isHandsUp, isTrue);

        // Submit valid credentials -> redirects to Dashboard.
        await tester.ensureVisible(signInBtn);
        await tester.tap(signInBtn);
        await tester.pumpAndSettle();

        expect(find.text('Current Balance'), findsOneWidget);
        expect(
          container.read(authSessionProvider).status,
          AuthStatus.authenticated,
        );
        expect(
          container.read(activeUserIdProvider),
          '11111111-1111-4111-8111-111111111111',
        );
        expect(await tokenStorage.readAccessToken(), 'access-123');

        // Logout from Settings -> clears tokens and returns to LoginScreen.
        await tester.tap(find.byTooltip('Profile & Settings'));
        await tester.pumpAndSettle();
        expect(find.text('Alice'), findsOneWidget);

        await tester.tap(find.text('Sign Out'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Sign Out'));
        await tester.pumpAndSettle();

        expect(find.byType(LoginScreen), findsOneWidget);
        expect(
          container.read(authSessionProvider).status,
          AuthStatus.unauthenticated,
        );
        expect(await tokenStorage.readAccessToken(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 1));
        await tester.runAsync(() => db.close());
      }
    },
  );

  testWidgets(
    'Returning user with valid session goes directly to Dashboard (including offline fallback)',
    (WidgetTester tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final tokenStorage = MemoryTokenStorage();
      const userId = '33333333-3333-4333-8333-333333333333';
      final now = DateTime.utc(2026, 12, 1);

      await tokenStorage.saveTokens(
        accessToken: 'valid-access',
        refreshToken: 'valid-refresh',
      );
      await tokenStorage.saveActiveUserId(userId);
      await DriftUserRepository(db).upsert(
        UserProfile(
          id: userId,
          email: 'returning@spendwise.app',
          displayName: 'Returning User',
          defaultCurrency: 'INR',
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Simulate offline startup (connectionError on /users/me).
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });
      final apiClient = ApiClient(tokenStorage: tokenStorage, dio: dio);

      tester.view.physicalSize = const Size(440, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              tokenStorageProvider.overrideWithValue(tokenStorage),
              apiClientProvider.overrideWithValue(apiClient),
            ],
            child: const SpendWiseApp(enablePlatformListeners: false),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Current Balance'), findsOneWidget);
        expect(find.byType(LoginScreen), findsNothing);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 1));
        await tester.runAsync(() => db.close());
      }
    },
  );
}
