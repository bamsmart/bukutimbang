import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Immutable snapshot of remote server health and retry backoff state.
class ServerHealthState {
  final bool isServerDegraded;
  final int consecutiveFailures;
  final DateTime? firstFailureAtUtc;
  final DateTime? lastFailureAtUtc;
  final String? lastErrorMessage;

  const ServerHealthState({
    this.isServerDegraded = false,
    this.consecutiveFailures = 0,
    this.firstFailureAtUtc,
    this.lastFailureAtUtc,
    this.lastErrorMessage,
  });

  /// Exponential retry delay capped at 30 minutes:
  /// 10s -> 20s -> 40s -> 80s -> 160s -> ... -> max 1800s.
  Duration get nextRetryDelay {
    if (consecutiveFailures <= 0) return Duration.zero;
    const baseSeconds = 10;
    const maxSeconds = 30 * 60;
    final shift = (consecutiveFailures - 1).clamp(0, 10);
    final seconds = baseSeconds << shift;
    return Duration(seconds: seconds > maxSeconds ? maxSeconds : seconds);
  }

  /// True when unsynced records have been waiting more than 24 hours and we
  /// should remind the user once per day.
  bool shouldShowDailyUnsyncedReminder({
    required int pendingCount,
    required DateTime? oldestPendingAtUtc,
    required DateTime nowUtc,
    DateTime? lastReminderShownAtUtc,
  }) {
    if (pendingCount <= 0 || oldestPendingAtUtc == null) return false;
    final waitingDuration = nowUtc.toUtc().difference(
      oldestPendingAtUtc.toUtc(),
    );
    if (waitingDuration < const Duration(hours: 24)) return false;

    if (lastReminderShownAtUtc != null) {
      final sinceLastReminder = nowUtc.toUtc().difference(
        lastReminderShownAtUtc.toUtc(),
      );
      if (sinceLastReminder < const Duration(hours: 24)) {
        return false;
      }
    }
    return true;
  }
}

/// Tracks transient server outages (5xx, paused Supabase project, or full
/// storage) so the app stays usable offline and retries with increasing backoff.
class ServerHealthTracker {
  ServerHealthState _state = const ServerHealthState();

  ServerHealthState get state => _state;

  void recordSuccess() {
    _state = const ServerHealthState();
  }

  void recordServerFailure({
    required DateTime nowUtc,
    required String message,
  }) {
    final utc = nowUtc.toUtc();
    _state = ServerHealthState(
      isServerDegraded: true,
      consecutiveFailures: _state.consecutiveFailures + 1,
      firstFailureAtUtc: _state.firstFailureAtUtc ?? utc,
      lastFailureAtUtc: utc,
      lastErrorMessage: message,
    );
  }
}

final serverHealthTrackerProvider = Provider<ServerHealthTracker>(
  (ref) => ServerHealthTracker(),
);
