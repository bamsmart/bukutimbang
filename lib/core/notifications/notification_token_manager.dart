import 'dart:async';

import 'package:bukutimbang/core/db/database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Injectable push messaging adapter (`UC-20-T1`).
///
/// Default implementation is [NoopPushMessagingAdapter] so local/offline builds
/// and tests run cleanly without requiring a paid Firebase project or
/// `google-services.json`. Once Firebase is configured for Bams' account, bind
/// a `FirebaseMessaging` implementation here.
abstract class PushMessagingAdapter {
  Future<bool> requestPermission();
  Future<String?> getToken();
  Stream<String> get onTokenRefresh;
  Future<void> deleteToken();
}

class NoopPushMessagingAdapter implements PushMessagingAdapter {
  const NoopPushMessagingAdapter();

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> getToken() async => null;

  @override
  Stream<String> get onTokenRefresh => const Stream.empty();

  @override
  Future<void> deleteToken() async {}
}

/// Manages `perangkat.token_kabar` lifecycle (`UC-20-T1`):
/// - Saves current token on device registration / refresh.
/// - Clears `token_kabar = NULL` and deletes remote token on sign-out.
class NotificationTokenManager {
  final PowerSyncDatabase _db;
  final PushMessagingAdapter _adapter;
  StreamSubscription<String>? _refreshSub;

  NotificationTokenManager({
    required PowerSyncDatabase db,
    PushMessagingAdapter adapter = const NoopPushMessagingAdapter(),
  }) : _db = db,
       _adapter = adapter;

  /// Requests permission, fetches current token, writes it to `perangkat`, and
  /// subscribes to future token refreshes for [deviceId].
  Future<String?> syncTokenForDevice(String deviceId) async {
    await _refreshSub?.cancel();
    await _adapter.requestPermission();
    final token = await _adapter.getToken();
    if (token != null && token.trim().isNotEmpty) {
      await saveToken(deviceId: deviceId, token: token.trim());
    }
    _refreshSub = _adapter.onTokenRefresh.listen((newToken) {
      if (newToken.trim().isNotEmpty) {
        saveToken(deviceId: deviceId, token: newToken.trim());
      }
    });
    return token;
  }

  /// Writes [token] to `perangkat.token_kabar` for [deviceId].
  Future<void> saveToken({
    required String deviceId,
    required String token,
  }) {
    return _db.execute(
      'UPDATE perangkat SET token_kabar = ? WHERE id = ?',
      [token, deviceId],
    );
  }

  /// Clears `perangkat.token_kabar = NULL` for [deviceId] and unsubscribes on sign-out.
  Future<void> clearTokenForDevice(String deviceId) async {
    await _refreshSub?.cancel();
    _refreshSub = null;
    await _db.execute(
      'UPDATE perangkat SET token_kabar = NULL WHERE id = ?',
      [deviceId],
    );
    await _adapter.deleteToken();
  }

  /// Reads the stored token for [deviceId] (used in diagnostics/tests).
  Future<String?> readStoredToken(String deviceId) async {
    final row = await _db.getOptional(
      'SELECT token_kabar FROM perangkat WHERE id = ?',
      [deviceId],
    );
    return row?['token_kabar'] as String?;
  }

  Future<void> dispose() async {
    await _refreshSub?.cancel();
    _refreshSub = null;
  }
}

final pushMessagingAdapterProvider = Provider<PushMessagingAdapter>(
  (ref) => const NoopPushMessagingAdapter(),
);

final notificationTokenManagerProvider = Provider<NotificationTokenManager>((
  ref,
) {
  final manager = NotificationTokenManager(
    db: ref.watch(databaseProvider),
    adapter: ref.watch(pushMessagingAdapterProvider),
  );
  ref.onDispose(manager.dispose);
  return manager;
});
