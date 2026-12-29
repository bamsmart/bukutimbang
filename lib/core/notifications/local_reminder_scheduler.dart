import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A scheduled local device reminder (works offline / airplane mode, `UC-21-T3`, `K3`).
class ScheduledLocalReminder {
  final int notificationId;
  final String scheduleId;
  final String plotId;
  final String title;
  final String body;
  final String triggerDateYmd;
  final bool ownerApproved;

  const ScheduledLocalReminder({
    required this.notificationId,
    required this.scheduleId,
    required this.plotId,
    required this.title,
    required this.body,
    required this.triggerDateYmd,
    required this.ownerApproved,
  });
}

/// Injectable local notification adapter (`UC-21-T3`).
///
/// Allows unit/widget tests to inspect scheduled & cancelled reminders in
/// airplane mode without requiring Android platform channels, and binds cleanly
/// to `flutter_local_notifications` at runtime.
abstract class LocalNotificationAdapter {
  Future<void> schedule(ScheduledLocalReminder reminder);
  Future<void> cancel(int notificationId);
  Future<void> cancelAll();
}

/// In-memory adapter that tracks active scheduled local notifications (great
/// for tests and offline verification).
class InMemoryLocalNotificationAdapter implements LocalNotificationAdapter {
  final Map<int, ScheduledLocalReminder> _active = {};
  final List<int> cancelledIds = [];

  Map<int, ScheduledLocalReminder> get active => Map.unmodifiable(_active);

  @override
  Future<void> schedule(ScheduledLocalReminder reminder) async {
    _active[reminder.notificationId] = reminder;
  }

  @override
  Future<void> cancel(int notificationId) async {
    _active.remove(notificationId);
    cancelledIds.add(notificationId);
  }

  @override
  Future<void> cancelAll() async {
    cancelledIds.addAll(_active.keys);
    _active.clear();
  }

  /// Returns reminders due on [todayYmd] (simulating airplane-mode trigger, `K3`).
  List<ScheduledLocalReminder> dueOn(String todayYmd) {
    return _active.values
        .where((r) => r.triggerDateYmd == todayYmd)
        .toList(growable: false);
  }
}

class NoopLocalNotificationAdapter implements LocalNotificationAdapter {
  const NoopLocalNotificationAdapter();

  @override
  Future<void> schedule(ScheduledLocalReminder reminder) async {}

  @override
  Future<void> cancel(int notificationId) async {}

  @override
  Future<void> cancelAll() async {}
}

/// Deterministic positive 31-bit notification ID derived from a schedule ID
/// so rescheduling or cancelling always hits the exact same OS notification slot.
int reminderIdForSchedule(String scheduleId) {
  var hash = 0x811c9dc5;
  for (final unit in scheduleId.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash == 0 ? 1 : hash;
}

/// Manages 3-day-before local care reminders on the worker's device (`UC-21-T3`, `K3`).
///
/// Guarantees:
/// - Always cancels the previous reminder ID whenever a schedule's date changes,
///   is completed, deactivated, or its plot is closed (`UC-21-T3`).
/// - If the owner has not responded, still schedules the worker's reminder with
///   the label `"belum disetujui"` (`UC-21`).
/// - Runs purely locally on-device so reminders fire even in airplane mode (`K3`).
class LocalReminderScheduler {
  final LocalNotificationAdapter _adapter;

  const LocalReminderScheduler({
    required LocalNotificationAdapter adapter,
  }) : _adapter = adapter;

  /// Cancels any previous reminder for [schedule.id], then schedules a new
  /// reminder 3 days before [schedule.nextDateYmd] if the plot/schedule is eligible.
  Future<ScheduledLocalReminder?> syncScheduleReminder({
    required PlotSchedule schedule,
    required String plotName,
    required PlotStatus plotStatus,
    required bool ownerApproved,
    int leadDays = kWorkerReminderLeadDays,
  }) async {
    final notifId = reminderIdForSchedule(schedule.id);

    // Always remove the old reminder first when a schedule changes (`UC-21-T3`).
    await _adapter.cancel(notifId);

    final nextDate = schedule.nextDateYmd;
    if (nextDate == null || nextDate.isEmpty) {
      return null;
    }
    if (!shouldSendScheduleNotifications(
      plotStatus: plotStatus,
      scheduleActive: schedule.active,
    )) {
      return null;
    }

    final triggerYmd = addDaysYmd(nextDate, -leadDays);
    final title = ownerApproved
        ? '${schedule.taskName} - $plotName'
        : '${schedule.taskName} - $plotName (belum disetujui)';
    final body = ownerApproved
        ? 'Jadwal ${schedule.taskName} pada $nextDate di $plotName.'
        : 'Jadwal ${schedule.taskName} pada $nextDate di $plotName (belum disetujui pemilik).';

    final reminder = ScheduledLocalReminder(
      notificationId: notifId,
      scheduleId: schedule.id,
      plotId: schedule.plotId,
      title: title,
      body: body,
      triggerDateYmd: triggerYmd,
      ownerApproved: ownerApproved,
    );
    await _adapter.schedule(reminder);
    return reminder;
  }

  /// Explicitly cancels the local reminder for [scheduleId].
  Future<void> cancelScheduleReminder(String scheduleId) {
    return _adapter.cancel(reminderIdForSchedule(scheduleId));
  }
}

final localNotificationAdapterProvider = Provider<LocalNotificationAdapter>(
  (ref) => InMemoryLocalNotificationAdapter(),
);

final localReminderSchedulerProvider = Provider<LocalReminderScheduler>(
  (ref) => LocalReminderScheduler(
    adapter: ref.watch(localNotificationAdapterProvider),
  ),
);
