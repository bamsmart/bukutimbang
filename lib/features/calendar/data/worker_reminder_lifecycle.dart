import 'dart:async';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/notifications/local_reminder_scheduler.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/calendar/data/calendar_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Rebuilds every reminder on this phone from the plots the account works on
/// (`UC-21-T3`, K3). Starting from an empty list also drops reminders for
/// stopped tenancies, other accounts, and plots the user only owns.
Future<void> refreshWorkerReminders({
  required CalendarRepository calendar,
  required LocalNotificationAdapter adapter,
  required String accountId,
}) async {
  await adapter.cancelAll();
  await calendar.syncAllWorkerReminders(workerAccountId: accountId);
}

/// Keeps the worker's reminders in step with schedules that the owner changes
/// on another phone. Without this only a change made on the worker's own phone
/// would set a reminder.
final workerReminderLifecycleProvider = Provider<void>((ref) {
  final accountId = ref.watch(
    sessionControllerProvider.select(
      (s) => s == null || s.isDeviceRevoked ? null : s.accountId,
    ),
  );
  final PowerSyncDatabase db;
  try {
    db = ref.watch(databaseProvider);
  } catch (_) {
    return;
  }
  final adapter = ref.watch(localNotificationAdapterProvider);
  if (accountId == null) {
    unawaited(adapter.cancelAll().catchError((Object _) {}));
    return;
  }
  final calendar = ref.watch(calendarRepositoryProvider);

  var running = false;
  var again = false;
  var disposed = false;
  Future<void> refresh() async {
    if (running) {
      again = true;
      return;
    }
    running = true;
    try {
      do {
        again = false;
        await refreshWorkerReminders(
          calendar: calendar,
          adapter: adapter,
          accountId: accountId,
        );
      } while (again && !disposed);
    } catch (_) {
      // Reminders are a convenience: a phone that refuses them must still open.
    } finally {
      running = false;
    }
  }

  final sub = db
      .onChange(
        const ['jadwal_kebun', 'kegiatan_kebun', 'garapan', 'lahan'],
        throttle: const Duration(seconds: 2),
      )
      .listen((_) => unawaited(refresh()), onError: (_) {});
  ref.onDispose(() {
    disposed = true;
    sub.cancel();
  });
});
