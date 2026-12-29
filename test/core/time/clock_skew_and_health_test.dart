import 'package:bukutimbang/core/sync/server_health.dart';
import 'package:bukutimbang/core/time/clock_skew_checker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UC-02-T6: checkDeviceClockSkew', () {
    final serverTime = DateTime.utc(2026, 12, 28, 12, 0, 0);

    test('9 minutes difference is accepted', () {
      final result = checkDeviceClockSkew(
        deviceNowUtc: serverTime.add(const Duration(minutes: 9)),
        serverNowUtc: serverTime,
      );
      expect(result.isSkewed, isFalse);
      expect(result.difference, const Duration(minutes: 9));
    });

    test('10 minutes exact difference is accepted', () {
      final result = checkDeviceClockSkew(
        deviceNowUtc: serverTime.subtract(const Duration(minutes: 10)),
        serverNowUtc: serverTime,
      );
      expect(result.isSkewed, isFalse);
    });

    test('11 minutes difference (ahead or behind) is flagged as skewed', () {
      final ahead = checkDeviceClockSkew(
        deviceNowUtc: serverTime.add(const Duration(minutes: 11)),
        serverNowUtc: serverTime,
      );
      expect(ahead.isSkewed, isTrue);

      final behind = checkDeviceClockSkew(
        deviceNowUtc: serverTime.subtract(const Duration(minutes: 11)),
        serverNowUtc: serverTime,
      );
      expect(behind.isSkewed, isTrue);
    });
  });

  group('UC-02-T7: ServerHealthTracker outage for 1 day', () {
    test('grows exponential backoff and fires daily unsynced reminder after 24h', () {
      final tracker = ServerHealthTracker();
      final day1 = DateTime.utc(2026, 12, 20, 8, 0, 0);

      tracker.recordServerFailure(nowUtc: day1, message: '503');
      expect(tracker.state.isServerDegraded, isTrue);
      expect(tracker.state.nextRetryDelay, const Duration(seconds: 10));

      tracker.recordServerFailure(
        nowUtc: day1.add(const Duration(seconds: 10)),
        message: '503',
      );
      expect(tracker.state.nextRetryDelay, const Duration(seconds: 20));

      for (var i = 0; i < 10; i++) {
        tracker.recordServerFailure(
          nowUtc: day1.add(Duration(hours: i + 1)),
          message: '503',
        );
      }
      // Capped at 30 minutes.
      expect(tracker.state.nextRetryDelay, const Duration(minutes: 30));

      // Before 24 hours: no daily reminder.
      expect(
        tracker.state.shouldShowDailyUnsyncedReminder(
          pendingCount: 4,
          oldestPendingAtUtc: day1,
          nowUtc: day1.add(const Duration(hours: 23)),
        ),
        isFalse,
      );

      // After 24 hours: reminder fires once per day.
      final day2 = day1.add(const Duration(hours: 25));
      expect(
        tracker.state.shouldShowDailyUnsyncedReminder(
          pendingCount: 4,
          oldestPendingAtUtc: day1,
          nowUtc: day2,
        ),
        isTrue,
      );
      expect(
        tracker.state.shouldShowDailyUnsyncedReminder(
          pendingCount: 4,
          oldestPendingAtUtc: day1,
          nowUtc: day2.add(const Duration(hours: 2)),
          lastReminderShownAtUtc: day2,
        ),
        isFalse,
      );
    });
  });
}
