import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/sync_engine.dart';
import '../domain/sync_state.dart';

/// Singleton [SyncEngine] wired to local Drift DB and Dio [ApiClient].
final syncEngineProvider = Provider<SyncEngine>((ref) {
  return SyncEngine(
    db: ref.watch(appDatabaseProvider),
    apiClient: ref.watch(apiClientProvider),
  );
});

/// Reactive count of pending items in the local outbox queue.
final pendingOutboxCountProvider = StreamProvider.autoDispose<int>((ref) {
  return ref.watch(appDatabaseProvider).syncOutboxDao.watchPendingCount();
});

/// Reactive count of transaction conflicts awaiting review for active user.
final syncConflictCountProvider = StreamProvider.autoDispose<int>((ref) {
  final userId = ref.watch(activeUserIdProvider);
  return ref
      .watch(appDatabaseProvider)
      .transactionDao
      .watchConflictCount(userId);
});

/// Coordinates manual and lifecycle-driven background synchronization.
class SyncController extends Notifier<SyncStatusSummary> {
  @override
  SyncStatusSummary build() {
    final pending = ref.watch(pendingOutboxCountProvider).asData?.value ?? 0;
    final conflicts = ref.watch(syncConflictCountProvider).asData?.value ?? 0;
    final phase = conflicts > 0 ? SyncPhase.conflict : SyncPhase.idle;
    return SyncStatusSummary(
      phase: phase,
      pendingCount: pending,
      conflictCount: conflicts,
    );
  }

  Future<void> syncIfAuthenticated({bool force = false}) async {
    final session = ref.read(authSessionProvider);
    if (!session.isAuthenticated || session.user == null) return;

    state = state.copyWith(phase: SyncPhase.syncing, clearError: true);
    final result = await ref
        .read(syncEngineProvider)
        .synchronize(userId: session.user!.id, force: force);

    if (!ref.mounted) return;
    final pending = ref.read(pendingOutboxCountProvider).asData?.value ?? 0;
    final conflicts = ref.read(syncConflictCountProvider).asData?.value ?? 0;

    if (result.errorMessage != null) {
      state = state.copyWith(
        phase: SyncPhase.error,
        pendingCount: pending,
        conflictCount: conflicts,
        lastError: result.errorMessage,
      );
      return;
    }

    state = state.copyWith(
      phase: (conflicts > 0 || result.conflictCount > 0)
          ? SyncPhase.conflict
          : SyncPhase.idle,
      pendingCount: pending,
      conflictCount: conflicts > 0 ? conflicts : result.conflictCount,
      lastSyncedAt: result.serverTime ?? DateTime.now().toUtc(),
      clearError: true,
    );
  }
}

final syncControllerProvider =
    NotifierProvider<SyncController, SyncStatusSummary>(SyncController.new);
