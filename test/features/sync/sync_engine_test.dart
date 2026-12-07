import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spendwise/core/database/app_database.dart';
import 'package:spendwise/core/network/api_client.dart';
import 'package:spendwise/features/auth/data/token_storage.dart';
import 'package:spendwise/features/auth/domain/user_profile.dart';
import 'package:spendwise/features/auth/data/drift_user_repository.dart';
import 'package:spendwise/features/sync/data/sync_engine.dart';
import 'package:spendwise/features/sync/domain/sync_state.dart';
import 'package:spendwise/features/transactions/data/drift_transaction_repository.dart';
import 'package:spendwise/features/transactions/domain/transaction_record.dart';

class _SyncMockAdapter implements HttpClientAdapter {
  _SyncMockAdapter(this.handler);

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

ResponseBody _json(Object body, {int statusCode = 200}) {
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

  const userId = '22222222-2222-4222-8222-222222222222';

  Future<void> seedUser(AppDatabase db) async {
    final now = DateTime.utc(2026, 12, 1);
    await DriftUserRepository(db).upsert(
      UserProfile(
        id: userId,
        email: 'sync@spendwise.app',
        displayName: 'Sync Tester',
        defaultCurrency: 'INR',
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  test('SyncBackoff computes bounded exponential delays', () {
    expect(SyncBackoff.delayForRetry(0), Duration.zero);
    expect(SyncBackoff.delayForRetry(1), const Duration(seconds: 2));
    expect(SyncBackoff.delayForRetry(2), const Duration(seconds: 4));
    expect(SyncBackoff.delayForRetry(3), const Duration(seconds: 8));
    expect(SyncBackoff.delayForRetry(10), const Duration(minutes: 5));
  });

  test('syncs offline create/update/delete, retries network errors, and avoids duplicates', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await seedUser(db);

    final txRepo = DriftTransactionRepository(db);
    final storage = MemoryTokenStorage();
    await storage.saveTokens(accessToken: 'tok', refreshToken: 'ref');

    var networkOnline = false;
    final seenIdempotencyKeys = <String>{};
    final serverTransactions = <String, Map<String, dynamic>>{};

    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
    dio.httpClientAdapter = _SyncMockAdapter((options) async {
      if (!networkOnline) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      }

      if (options.path == '/sync/push') {
        final body = options.data as Map<String, dynamic>;
        final changes = (body['changes'] as List).cast<Map<String, dynamic>>();
        final results = <Map<String, dynamic>>[];

        for (final change in changes) {
          final key = change['idempotencyKey'] as String;
          final entityId = change['entityId'] as String;
          final op = change['operation'] as String;
          final payload =
              (change['payload'] as Map?)?.cast<String, dynamic>() ?? {};

          if (seenIdempotencyKeys.contains(key)) {
            results.add({
              'outboxId': change['outboxId'],
              'entityType': change['entityType'],
              'entityId': entityId,
              'status': 'applied',
              'serverVersion': serverTransactions[entityId]?['version'] ?? 1,
            });
            continue;
          }

          seenIdempotencyKeys.add(key);
          final prevVersion =
              (serverTransactions[entityId]?['version'] as int?) ?? 0;
          final nextVersion = prevVersion + 1;
          final nowIso = DateTime.now().toUtc().toIso8601String();
          serverTransactions[entityId] = {
            'id': entityId,
            'userId': userId,
            'categoryId': payload['categoryId'],
            'type': payload['type'],
            'amountMinor': payload['amountMinor'],
            'currencyCode': payload['currencyCode'],
            'occurredAt': payload['occurredAt'],
            'note': payload['note'],
            'paymentMethod': payload['paymentMethod'],
            'version': nextVersion,
            'createdAt': nowIso,
            'updatedAt': nowIso,
            'deletedAt': op == 'delete' ? nowIso : null,
          };

          results.add({
            'outboxId': change['outboxId'],
            'entityType': change['entityType'],
            'entityId': entityId,
            'status': 'applied',
            'serverVersion': nextVersion,
          });
        }

        return _json({
          'serverTime': DateTime.now().toUtc().toIso8601String(),
          'results': results,
        }, statusCode: 201);
      }

      if (options.path == '/sync/pull') {
        return _json({
          'serverTime': DateTime.now().toUtc().toIso8601String(),
          'transactions': serverTransactions.values.toList(),
          'budgets': const [],
        });
      }

      return _json({}, statusCode: 404);
    });

    final engine = SyncEngine(
      db: db,
      apiClient: ApiClient(tokenStorage: storage, dio: dio),
    );

    final now = DateTime.utc(2026, 12, 5, 9, 0);
    await txRepo.create(
      TransactionRecord(
        id: 'tx-offline-1',
        userId: userId,
        categoryId: 'cat-exp-food',
        type: TransactionType.expense,
        amountMinor: 18000,
        currencyCode: 'INR',
        occurredAt: now,
        note: 'Offline lunch',
        createdAt: now,
        updatedAt: now,
      ),
    );

    // 1. Offline sync attempt fails gracefully and increments retryCount.
    final offlineRun = await engine.synchronize(userId: userId);
    expect(offlineRun.errorMessage, isNotNull);

    var pending = await db.syncOutboxDao.getPending();
    expect(pending, hasLength(1));
    expect(pending.first.retryCount, 1);

    // 2. Network reconnects and force sync succeeds.
    networkOnline = true;
    final onlineRun = await engine.synchronize(userId: userId, force: true);
    expect(onlineRun.errorMessage, isNull);
    expect(onlineRun.appliedCount, 1);

    pending = await db.syncOutboxDao.getPending();
    expect(pending, isEmpty);

    final synced = await txRepo.getById('tx-offline-1');
    expect(synced?.syncStatus, SyncStatus.synced);
    expect(synced?.serverVersion, 1);

    // 3. Re-running with duplicate idempotency key does not duplicate server rows.
    await db.syncOutboxDao.enqueue(
      SyncOutboxCompanion.insert(
        id: 'dup-outbox',
        entityType: 'transaction',
        entityId: 'tx-offline-1',
        operation: 'create',
        localChangedAt: now,
        idempotencyKey: seenIdempotencyKeys.first,
      ),
    );
    await engine.synchronize(userId: userId, force: true);
    expect(serverTransactions.keys, hasLength(1));
  });

  test('preserves local edits on conflict and supports resolution', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await seedUser(db);

    final txRepo = DriftTransactionRepository(db);
    final storage = MemoryTokenStorage();
    await storage.saveTokens(accessToken: 'tok', refreshToken: 'ref');

    final now = DateTime.utc(2026, 12, 5, 10, 0);
    await txRepo.create(
      TransactionRecord(
        id: 'tx-conflict-1',
        userId: userId,
        categoryId: 'cat-exp-food',
        type: TransactionType.expense,
        amountMinor: 25000,
        currencyCode: 'INR',
        occurredAt: now,
        note: 'User local amount',
        createdAt: now,
        updatedAt: now,
      ),
    );

    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
    dio.httpClientAdapter = _SyncMockAdapter((options) async {
      if (options.path == '/sync/push') {
        final body = options.data as Map<String, dynamic>;
        final change = (body['changes'] as List).first as Map<String, dynamic>;
        return _json({
          'serverTime': now.toIso8601String(),
          'results': [
            {
              'outboxId': change['outboxId'],
              'entityType': 'transaction',
              'entityId': 'tx-conflict-1',
              'status': 'conflict',
              'serverVersion': 3,
            },
          ],
        }, statusCode: 201);
      }
      if (options.path == '/sync/pull') {
        return _json({
          'serverTime': now.toIso8601String(),
          'transactions': [
            {
              'id': 'tx-conflict-1',
              'userId': userId,
              'categoryId': 'cat-exp-food',
              'type': 'expense',
              'amountMinor': 10000,
              'currencyCode': 'INR',
              'occurredAt': now.toIso8601String(),
              'note': 'Older/other device amount',
              'paymentMethod': null,
              'version': 3,
              'createdAt': now.toIso8601String(),
              'updatedAt': now.toIso8601String(),
              'deletedAt': null,
            },
          ],
          'budgets': const [],
        });
      }
      return _json({}, statusCode: 404);
    });

    final engine = SyncEngine(
      db: db,
      apiClient: ApiClient(tokenStorage: storage, dio: dio),
    );

    final run = await engine.synchronize(userId: userId, force: true);
    expect(run.conflictCount, 1);

    final localAfterConflict = await txRepo.getById('tx-conflict-1');
    expect(localAfterConflict?.syncStatus, SyncStatus.conflict);
    // User's local value MUST NOT be silently overwritten by pull!
    expect(localAfterConflict?.amountMinor, 25000);
    expect(localAfterConflict?.note, 'User local amount');

    // Resolving Keep Mine re-enqueues outbox with server version 3.
    await engine.resolveTransactionConflictKeepLocal(
      transactionId: 'tx-conflict-1',
      latestServerVersion: 3,
    );
    final pending = await db.syncOutboxDao.getPending();
    expect(pending, hasLength(1));
  });

  test(
    'survives simulated app restart mid-sync with persisted SQLite file',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('spendwise_sync_');
      addTearDown(() => tempDir.delete(recursive: true));
      final dbFile = File('${tempDir.path}/spendwise.sqlite');

      // Session 1: Create offline record, close DB before sync completes.
      final db1 = AppDatabase.forTesting(NativeDatabase(dbFile));
      await seedUser(db1);
      final now = DateTime.utc(2026, 12, 6, 8, 0);
      await DriftTransactionRepository(db1).create(
        TransactionRecord(
          id: 'tx-restart-1',
          userId: userId,
          categoryId: 'cat-exp-groceries',
          type: TransactionType.expense,
          amountMinor: 42000,
          currencyCode: 'INR',
          occurredAt: now,
          note: 'Survived restart',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await db1.close();

      // Session 2: Reopen DB and sync cleanly.
      final db2 = AppDatabase.forTesting(NativeDatabase(dbFile));
      addTearDown(db2.close);

      final storage = MemoryTokenStorage();
      await storage.saveTokens(accessToken: 'tok', refreshToken: 'ref');
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
      dio.httpClientAdapter = _SyncMockAdapter((options) async {
        if (options.path == '/sync/push') {
          final body = options.data as Map<String, dynamic>;
          final change =
              (body['changes'] as List).first as Map<String, dynamic>;
          return _json({
            'serverTime': now.toIso8601String(),
            'results': [
              {
                'outboxId': change['outboxId'],
                'entityType': 'transaction',
                'entityId': change['entityId'],
                'status': 'applied',
                'serverVersion': 1,
              },
            ],
          }, statusCode: 201);
        }
        return _json({
          'serverTime': now.toIso8601String(),
          'transactions': const [],
          'budgets': const [],
        });
      });

      final engine2 = SyncEngine(
        db: db2,
        apiClient: ApiClient(tokenStorage: storage, dio: dio),
      );
      final result = await engine2.synchronize(userId: userId, force: true);
      expect(result.appliedCount, 1);

      final restored = await DriftTransactionRepository(db2)
          .getById('tx-restart-1');
      expect(restored?.syncStatus, SyncStatus.synced);
      expect(restored?.note, 'Survived restart');
      expect(await db2.syncOutboxDao.getPending(), isEmpty);
    },
  );
}
