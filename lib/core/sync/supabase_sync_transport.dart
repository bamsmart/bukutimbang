import 'dart:async';
import 'dart:io';

import 'package:bukutimbang/core/config/server_config.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/sync/rejected_upload_repository.dart';
import 'package:bukutimbang/core/sync/server_health.dart';
import 'package:bukutimbang/core/sync/sync_connector.dart';
import 'package:bukutimbang/core/sync/sync_status_badge.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Pure PostgREST / HTTP error mapper for `SupabaseSyncTransport` (`ENH-01`).
///
/// - HTTP `409` or Postgres `23505` (duplicate primary key `id`) is treated as
///   idempotent [SyncUploadSuccess].
/// - HTTP `401`, `408`, `429` are returned as [SyncUploadClientRejected] with
///   their status code so [BukuTimbangConnector] retries them as transient.
/// - HTTP `5xx` returns [SyncUploadServerFailure] (retryable).
/// - Other `4xx` / RLS (`42501`) / check (`23514`) / FK (`23503`) / trigger
///   errors (`P0001`) return [SyncUploadClientRejected] so the row moves to
///   `kiriman_ditolak` ("Perlu tindakan").
SyncUploadResponse mapPostgrestErrorToSyncResponse({
  String? code,
  String? statusCode,
  required String message,
}) {
  final parsedStatus = int.tryParse(statusCode ?? '');
  if (parsedStatus == 409 || code == '23505') {
    return const SyncUploadSuccess();
  }
  if (parsedStatus != null && parsedStatus >= 500) {
    return SyncUploadServerFailure(statusCode: parsedStatus, message: message);
  }
  if (parsedStatus == 401 || parsedStatus == 408 || parsedStatus == 429) {
    return SyncUploadClientRejected(statusCode: parsedStatus!, reason: message);
  }
  if (code == '42501') {
    return SyncUploadClientRejected(
      statusCode: parsedStatus ?? 403,
      reason: message,
    );
  }
  return SyncUploadClientRejected(
    statusCode: parsedStatus ?? 400,
    reason: message,
  );
}

/// Real Supabase + PowerSync transport (`ENH-01`).
class SupabaseSyncTransport implements SyncTransport {
  final SupabaseClient _client;
  final String _powerSyncUrl;
  final String Function()? _deviceCodeProvider;

  const SupabaseSyncTransport({
    required SupabaseClient client,
    required String powerSyncUrl,
    String Function()? deviceCodeProvider,
  }) : _client = client,
       _powerSyncUrl = powerSyncUrl,
       _deviceCodeProvider = deviceCodeProvider;

  void _attachDeviceHeader() {
    final code = _deviceCodeProvider?.call().trim();
    if (code != null && code.isNotEmpty) {
      _client.rest.headers['x-kode-hp'] = code;
    }
  }

  @override
  Future<PowerSyncCredentials?> fetchCredentials() async {
    final session = _client.auth.currentSession;
    if (session == null || _powerSyncUrl.isEmpty) return null;
    final expiresAt = session.expiresAt != null
        ? DateTime.fromMillisecondsSinceEpoch(
            session.expiresAt! * 1000,
            isUtc: true,
          )
        : null;
    return PowerSyncCredentials(
      endpoint: _powerSyncUrl,
      token: session.accessToken,
      userId: session.user.id,
      expiresAt: expiresAt,
    );
  }

  @override
  Future<SyncUploadResponse> upsertRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    try {
      _attachDeviceHeader();
      await _client.from(table).upsert(data, onConflict: 'id');
      return const SyncUploadSuccess();
    } on PostgrestException catch (e) {
      return mapPostgrestErrorToSyncResponse(
        code: e.code,
        statusCode: e.code == '42501' ? '403' : null,
        message: e.message,
      );
    } on SocketException catch (e) {
      return SyncUploadServerFailure(message: e.message);
    } on TimeoutException catch (e) {
      return SyncUploadServerFailure(message: e.message ?? 'Timeout');
    } catch (e) {
      return SyncUploadServerFailure(message: e.toString());
    }
  }

  @override
  Future<SyncUploadResponse> patchRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    if (data.isEmpty) return const SyncUploadSuccess();
    try {
      final payload = Map<String, dynamic>.from(data)..remove('id');
      if (payload.isEmpty) return const SyncUploadSuccess();
      _attachDeviceHeader();
      await _client.from(table).update(payload).eq('id', id);
      return const SyncUploadSuccess();
    } on PostgrestException catch (e) {
      return mapPostgrestErrorToSyncResponse(
        code: e.code,
        statusCode: e.code == '42501' ? '403' : null,
        message: e.message,
      );
    } on SocketException catch (e) {
      return SyncUploadServerFailure(message: e.message);
    } on TimeoutException catch (e) {
      return SyncUploadServerFailure(message: e.message ?? 'Timeout');
    } catch (e) {
      return SyncUploadServerFailure(message: e.toString());
    }
  }

  @override
  Future<SyncUploadResponse> deleteRow({
    required String table,
    required String id,
  }) async {
    try {
      _attachDeviceHeader();
      await _client.from(table).delete().eq('id', id);
      return const SyncUploadSuccess();
    } on PostgrestException catch (e) {
      return mapPostgrestErrorToSyncResponse(
        code: e.code,
        statusCode: e.code == '42501' ? '403' : null,
        message: e.message,
      );
    } on SocketException catch (e) {
      return SyncUploadServerFailure(message: e.message);
    } on TimeoutException catch (e) {
      return SyncUploadServerFailure(message: e.message ?? 'Timeout');
    } catch (e) {
      return SyncUploadServerFailure(message: e.toString());
    }
  }
}

/// Live connection state from `PowerSyncDatabase.statusStream` (`ENH-02`).
final syncConnectedProvider = StreamProvider<bool>((ref) {
  final PowerSyncDatabase db;
  try {
    db = ref.watch(databaseProvider);
  } catch (_) {
    return Stream<bool>.value(false);
  }
  return db.statusStream.map((status) => status.connected).distinct();
});

/// Coordinates `PowerSyncDatabase.connect` / `disconnect` with the active
/// [UserSession] and keeps [syncIndicatorProvider] live from `ps_crud` and
/// `kiriman_ditolak` (`ENH-01`).
final syncLifecycleProvider = Provider<void>((ref) {
  final serverConfig = ref.watch(serverConfigProvider);
  final session = ref.watch(sessionControllerProvider);
  final PowerSyncDatabase db;
  try {
    db = ref.watch(databaseProvider);
  } catch (_) {
    return;
  }
  final rejectedRepo = ref.watch(rejectedUploadRepositoryProvider);
  final healthTracker = ref.watch(serverHealthTrackerProvider);
  final clock = ref.watch(clockProvider);
  final idGenerator = ref.watch(idGeneratorProvider);
  var disposed = false;

  // Watch local pending uploads and rejected uploads so SyncStatusBadge stays live.
  final crudSub = db
      .watch('SELECT COUNT(*) AS total FROM ps_crud')
      .listen(
        (rows) {
          if (disposed) return;
          final total = rows.isNotEmpty
              ? ((rows.first['total'] as int?) ?? 0)
              : 0;
          Future.microtask(() {
            if (!disposed) {
              ref.read(syncIndicatorProvider.notifier).setPendingCount(total);
            }
          });
        },
        onError: (_) {},
      );
  final rejectedSub = db
      .watch(
        'SELECT COUNT(*) AS total FROM kiriman_ditolak WHERE selesai_pada IS NULL',
      )
      .listen(
        (rows) {
          if (disposed) return;
          final total = rows.isNotEmpty
              ? ((rows.first['total'] as int?) ?? 0)
              : 0;
          Future.microtask(() {
            if (!disposed) {
              final notifier = ref.read(syncIndicatorProvider.notifier);
              notifier.setRejectedCount(total);
              notifier.setServerDegraded(healthTracker.state.isServerDegraded);
            }
          });
        },
        onError: (_) {},
      );

  ref.onDispose(() {
    disposed = true;
    crudSub.cancel();
    rejectedSub.cancel();
  });

  if (!serverConfig.hasServerEndpoints || serverConfig.useLocalDemoAccount) {
    return;
  }

  if (session == null || session.isDeviceRevoked) {
    unawaited(db.disconnect());
    return;
  }

  final transport = SupabaseSyncTransport(
    client: Supabase.instance.client,
    powerSyncUrl: serverConfig.powerSyncUrl,
    deviceCodeProvider: () =>
        ref.read(sessionControllerProvider)?.deviceCode ?? session.deviceCode,
  );
  final connector = BukuTimbangConnector(
    transport: transport,
    rejectedRepo: rejectedRepo,
    healthTracker: healthTracker,
    clock: clock,
    idGenerator: idGenerator,
    currentAccountId: () =>
        ref.read(sessionControllerProvider)?.accountId ?? session.accountId,
    currentDeviceCode: () =>
        ref.read(sessionControllerProvider)?.deviceCode ?? session.deviceCode,
  );

  unawaited(db.connect(connector: connector));
});
