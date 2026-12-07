/// Synchronization status phases for UI visibility.
enum SyncPhase {
  idle('Synced'),
  syncing('Syncing...'),
  error('Sync paused'),
  conflict('Conflict needs review');

  const SyncPhase(this.label);
  final String label;
}

/// Snapshot of local offline synchronization state.
class SyncStatusSummary {
  const SyncStatusSummary({
    this.phase = SyncPhase.idle,
    this.pendingCount = 0,
    this.conflictCount = 0,
    this.lastSyncedAt,
    this.lastError,
  });

  final SyncPhase phase;
  final int pendingCount;
  final int conflictCount;
  final DateTime? lastSyncedAt;
  final String? lastError;

  SyncStatusSummary copyWith({
    SyncPhase? phase,
    int? pendingCount,
    int? conflictCount,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearError = false,
  }) {
    return SyncStatusSummary(
      phase: phase ?? this.phase,
      pendingCount: pendingCount ?? this.pendingCount,
      conflictCount: conflictCount ?? this.conflictCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

/// Computes bounded exponential backoff durations for failed sync retries.
abstract final class SyncBackoff {
  static const Duration baseDelay = Duration(seconds: 2);
  static const Duration maxDelay = Duration(minutes: 5);

  static Duration delayForRetry(int retryCount) {
    if (retryCount <= 0) return Duration.zero;
    final cappedShift = retryCount > 10 ? 10 : retryCount;
    final seconds = baseDelay.inSeconds * (1 << (cappedShift - 1));
    final computed = Duration(seconds: seconds);
    return computed > maxDelay ? maxDelay : computed;
  }
}
