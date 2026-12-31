import 'dart:async';

import 'package:bukutimbang/core/config/server_config.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/notifications/local_reminder_scheduler.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Strips any Rupiah money amounts (`Rp...`) from notification text so
/// lock-screen notifications NEVER expose financial amounts (`ENH-06`, `UC-20`).
String sanitizeLockScreenText(String raw) {
  return raw
      .replaceAll(
        RegExp(r'Rp\.?\s*[0-9][0-9.,]*', caseSensitive: false),
        'jumlah tercatat',
      )
      .trim();
}

/// Real on-device notification adapter backed by `flutter_local_notifications`
/// (`ENH-06`). Works completely offline / in airplane mode.
class FlutterLocalNotificationAdapter implements LocalNotificationAdapter {
  static const String _channelId = 'bukutimbang_jadwal_kebun';
  static const String _channelName = 'Jadwal Kebun';
  static const String _channelDescription =
      'Pengingat lokal perawatan kebun yang berjalan tanpa sinyal.';

  final FlutterLocalNotificationsPlugin _plugin;
  final Clock _clock;
  bool _initialized = false;
  bool _permissionAsked = false;

  /// Opens the page named in a tapped reminder.
  void Function(String route)? onOpenRoute;

  FlutterLocalNotificationAdapter({
    FlutterLocalNotificationsPlugin? plugin,
    Clock clock = const SystemClock(),
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _clock = clock;

  Future<void> _ensureInitialized() async {
    if (_initialized || kIsWeb) return;
    tz_data.initializeTimeZones();
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings();
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) => _open(response.payload),
    );
    _initialized = true;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _open(launch?.notificationResponse?.payload);
    }
  }

  void _open(String? route) {
    if (route != null && route.startsWith('/')) onOpenRoute?.call(route);
  }

  /// Android 13+ hides reminders until the user agrees. Asked once, when there
  /// is a real reminder to set.
  Future<void> _askPermissionOnce() async {
    if (_permissionAsked) return;
    _permissionAsked = true;
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  @override
  Future<void> schedule(ScheduledLocalReminder reminder) async {
    if (kIsWeb) return;
    await _ensureInitialized();
    final parts = reminder.triggerDateYmd.split('-');
    if (parts.length != 3) return;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return;

    final scheduled = tz.TZDateTime(tz.UTC, y, m, d, 0, 0);
    final now = tz.TZDateTime.from(_clock.nowUtc(), tz.UTC);
    if (!scheduled.isAfter(now)) return;
    await _askPermissionOnce();

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      id: reminder.notificationId,
      scheduledDate: scheduled,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: sanitizeLockScreenText(reminder.title),
      body: sanitizeLockScreenText(reminder.body),
      payload: '/garden/calendar?plotId=${reminder.plotId}',
    );
  }

  @override
  Future<void> cancel(int notificationId) async {
    if (kIsWeb) return;
    await _ensureInitialized();
    await _plugin.cancel(id: notificationId);
  }

  @override
  Future<void> cancelAll() async {
    if (kIsWeb) return;
    await _ensureInitialized();
    await _plugin.cancelAll();
  }
}

/// Persists an FCM device token into local SQLite `perangkat.token_kabar`
/// so PowerSync syncs it to Supabase (`ENH-06`).
Future<void> saveDevicePushToken(
  PowerSyncDatabase db, {
  required String deviceId,
  required String token,
}) async {
  final clean = token.trim();
  if (deviceId.isEmpty || clean.isEmpty) return;
  await db.execute(
    'UPDATE perangkat SET token_kabar = ? WHERE id = ?',
    [clean, deviceId],
  );
}

/// Coordinates Firebase Messaging token registration into `perangkat.token_kabar`
/// whenever a live server session is active (`ENH-06`). Safely no-ops offline,
/// in demo builds, or when `google-services.json` is not yet provisioned.
final fcmTokenLifecycleProvider = Provider<void>((ref) {
  final serverConfig = ref.watch(serverConfigProvider);
  final session = ref.watch(sessionControllerProvider);
  if (!serverConfig.hasSupabaseConfig ||
      serverConfig.useLocalDemoAccount ||
      session == null ||
      session.isDeviceRevoked) {
    return;
  }

  final PowerSyncDatabase db;
  try {
    db = ref.watch(databaseProvider);
  } catch (_) {
    return;
  }

  StreamSubscription<String>? refreshSub;
  var disposed = false;

  unawaited(() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      // Keep FCM token API until Edge Functions migrate from token to FID.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (!disposed && token != null && token.isNotEmpty) {
        await saveDevicePushToken(db, deviceId: session.deviceId, token: token);
      }
      // ignore: deprecated_member_use
      refreshSub = messaging.onTokenRefresh.listen((newToken) {
        if (!disposed && newToken.isNotEmpty) {
          unawaited(
            saveDevicePushToken(
              db,
              deviceId: session.deviceId,
              token: newToken,
            ),
          );
        }
      });
    } catch (_) {
      // Safe fallback when offline or Firebase config files are not provisioned.
    }
  }());

  ref.onDispose(() {
    disposed = true;
    refreshSub?.cancel();
  });
});
