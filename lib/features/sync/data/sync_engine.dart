import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exceptions.dart';
import '../domain/sync_state.dart';

/// Result returned from a single synchronization run.
class SyncRunResult {
  const SyncRunResult({
    required this.appliedCount,
    required this.conflictCount,
    required this.serverTime,
    this.errorMessage,
  });

  final int appliedCount;
  final int conflictCount;
  final DateTime? serverTime;
  final String? errorMessage;
}

/// Coordinates idempotent outbox pushes and non-destructive delta pulls.
class SyncEngine {
  SyncEngine({required this._db, required this._apiClient, Uuid? uuid})
    : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final ApiClient _apiClient;
  final Uuid _uuid;

  Future<SyncRunResult>? _inFlight;
  DateTime? _lastPullTimestamp;

  /// Runs a single-flight sync for [userId]. Concurrent calls share the active run.
  Future<SyncRunResult> synchronize({
    required String userId,
    bool force = false,
  }) {
    final existing = _inFlight;
    if (existing != null) return existing;

    final future = _runSync(userId: userId, force: force);
    _inFlight = future;
    future.whenComplete(() {
      if (identical(_inFlight, future)) {
        _inFlight = null;
      }
    });
    return future;
  }

  Future<SyncRunResult> _runSync({
    required String userId,
    required bool force,
  }) async {
    var applied = 0;
    var conflicts = 0;
    DateTime? serverTime;

    try {
      final outboxItems = await _db.syncOutboxDao.getPending();
      final eligibleChanges = <Map<String, dynamic>>[];
      final eligibleOutbox = <SyncOutboxData>[];

      final now = DateTime.now().toUtc();

      for (final item in outboxItems) {
        if (!force && item.retryCount > 0) {
          final backoff = SyncBackoff.delayForRetry(item.retryCount);
          if (now.difference(item.localChangedAt) < backoff) {
            continue;
          }
        }

        final payloadItem = await _buildPushItem(userId: userId, item: item);
        if (payloadItem != null) {
          eligibleChanges.add(payloadItem);
          eligibleOutbox.add(item);
        }
      }

      if (eligibleChanges.isNotEmpty) {
        try {
          final pushResp = await _apiClient.dio.post<Map<String, dynamic>>(
            '/sync/push',
            data: {'changes': eligibleChanges},
          );
          final data = pushResp.data ?? const {};
          if (data['serverTime'] is String) {
            serverTime = DateTime.tryParse(data['serverTime'] as String);
          }

          final results = (data['results'] as List<dynamic>? ?? const [])
              .cast<Map<String, dynamic>>();

          final syncedAt = serverTime ?? DateTime.now().toUtc();
          for (final res in results) {
            final outboxId = res['outboxId'] as String;
            final entityType = res['entityType'] as String;
            final entityId = res['entityId'] as String;
            final status = res['status'] as String;
            final serverVersion = (res['serverVersion'] as num?)?.toInt() ?? 1;

            if (status == 'applied') {
              applied++;
              if (entityType == 'transaction') {
                await _db.transactionDao.markSynced(
                  id: entityId,
                  serverVersion: serverVersion,
                  syncedAt: syncedAt,
                );
              } else if (entityType == 'budget') {
                await _db.budgetDao.markSynced(
                  id: entityId,
                  serverVersion: serverVersion,
                  syncedAt: syncedAt,
                );
              }
              await _db.syncOutboxDao.removeById(outboxId);
            } else if (status == 'conflict') {
              conflicts++;
              if (entityType == 'transaction') {
                await _db.transactionDao.markConflict(entityId);
              } else if (entityType == 'budget') {
                await _db.budgetDao.markConflict(entityId);
              }
              await _db.syncOutboxDao.removeById(outboxId);
            } else {
              // Rejected unrecoverable payload.
              await _db.syncOutboxDao.removeById(outboxId);
            }
          }
        } on DioException catch (e) {
          final apiErr = ApiException.fromDio(e);
          for (final item in eligibleOutbox) {
            await _db.syncOutboxDao.recordFailure(
              id: item.id,
              retryCount: item.retryCount + 1,
              sanitizedError: apiErr.message,
            );
          }
          return SyncRunResult(
            appliedCount: applied,
            conflictCount: conflicts,
            serverTime: serverTime,
            errorMessage: apiErr.message,
          );
        }
      }

      // Pull delta changes from server.
      final pullResp = await _apiClient.dio.get<Map<String, dynamic>>(
        '/sync/pull',
        queryParameters: _lastPullTimestamp == null
            ? null
            : {'since': _lastPullTimestamp!.toIso8601String()},
      );

      final pullData = pullResp.data ?? const {};
      final pulledAt = pullData['serverTime'] is String
          ? (DateTime.tryParse(pullData['serverTime'] as String) ??
                DateTime.now().toUtc())
          : DateTime.now().toUtc();
      serverTime = pulledAt;

      final serverTransactions =
          (pullData['transactions'] as List<dynamic>? ?? const [])
              .cast<Map<String, dynamic>>();
      for (final tx in serverTransactions) {
        await _db.transactionDao.upsertFromServer(
          id: tx['id'] as String,
          userId: tx['userId'] as String,
          categoryId: tx['categoryId'] as String,
          type: tx['type'] as String,
          amountMinor: (tx['amountMinor'] as num).toInt(),
          currencyCode: tx['currencyCode'] as String,
          occurredAt: DateTime.parse(tx['occurredAt'] as String),
          note: tx['note'] as String?,
          paymentMethod: tx['paymentMethod'] as String?,
          createdAt: DateTime.parse(tx['createdAt'] as String),
          updatedAt: DateTime.parse(tx['updatedAt'] as String),
          deletedAt: tx['deletedAt'] == null
              ? null
              : DateTime.parse(tx['deletedAt'] as String),
          serverVersion: (tx['version'] as num).toInt(),
          syncedAt: pulledAt,
        );
      }

      final serverBudgets = (pullData['budgets'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
      for (final b in serverBudgets) {
        await _db.budgetDao.upsertFromServer(
          id: b['id'] as String,
          userId: b['userId'] as String,
          categoryId: b['categoryId'] as String?,
          period: (b['period'] as String?) ?? 'monthly',
          periodStart: DateTime.parse(b['periodStart'] as String),
          amountMinor: (b['amountMinor'] as num).toInt(),
          currencyCode: b['currencyCode'] as String,
          createdAt: DateTime.parse(b['createdAt'] as String),
          updatedAt: DateTime.parse(b['updatedAt'] as String),
          deletedAt: b['deletedAt'] == null
              ? null
              : DateTime.parse(b['deletedAt'] as String),
          serverVersion: (b['version'] as num).toInt(),
          syncedAt: pulledAt,
        );
      }

      _lastPullTimestamp = pulledAt;
      return SyncRunResult(
        appliedCount: applied,
        conflictCount: conflicts,
        serverTime: serverTime,
      );
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      return SyncRunResult(
        appliedCount: applied,
        conflictCount: conflicts,
        serverTime: serverTime,
        errorMessage: apiErr.message,
      );
    }
  }

  /// Resolves a conflicted transaction by adopting the server's latest version
  /// and re-enqueuing the user's local edit as a fresh update.
  Future<void> resolveTransactionConflictKeepLocal({
    required String transactionId,
    required int latestServerVersion,
  }) async {
    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      await _db.transactionDao.markSynced(
        id: transactionId,
        serverVersion: latestServerVersion,
        syncedAt: now,
      );
      await _db.syncOutboxDao.enqueue(
        SyncOutboxCompanion.insert(
          id: _uuid.v4(),
          entityType: 'transaction',
          entityId: transactionId,
          operation: 'update',
          localChangedAt: now,
          idempotencyKey: _uuid.v4(),
        ),
      );
    });
  }

  Future<Map<String, dynamic>?> _buildPushItem({
    required String userId,
    required SyncOutboxData item,
  }) async {
    if (item.entityType == 'transaction') {
      final row = await _db.transactionDao.getByIdIncludingDeleted(
        item.entityId,
      );
      if (row == null || row.userId != userId) {
        return null;
      }
      return {
        'outboxId': item.id,
        'idempotencyKey': item.idempotencyKey,
        'entityType': 'transaction',
        'entityId': row.id,
        'operation': item.operation,
        'expectedVersion': row.serverVersion,
        'payload': {
          'categoryId': row.categoryId,
          'type': row.type,
          'amountMinor': row.amountMinor,
          'currencyCode': row.currencyCode,
          'occurredAt': row.occurredAt.toUtc().toIso8601String(),
          'note': row.note,
          'paymentMethod': row.paymentMethod,
        },
      };
    }

    if (item.entityType == 'budget') {
      final row = await _db.budgetDao.getByIdIncludingDeleted(item.entityId);
      if (row == null || row.userId != userId) {
        return null;
      }
      return {
        'outboxId': item.id,
        'idempotencyKey': item.idempotencyKey,
        'entityType': 'budget',
        'entityId': row.id,
        'operation': item.operation,
        'expectedVersion': row.serverVersion,
        'payload': {
          'categoryId': row.categoryId,
          'period': row.period,
          'periodStart': row.periodStart.toUtc().toIso8601String(),
          'amountMinor': row.amountMinor,
          'currencyCode': row.currencyCode,
        },
      };
    }

    return null;
  }
}
