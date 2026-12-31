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
import 'package:bukutimbang/core/time/clock_skew_checker.dart';
import 'package:bukutimbang/features/staff/data/staff_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Synced tables that are strictly append-only in Postgres (no `UPDATE` RLS
/// policy or protected by immutability triggers).
///
/// Uploading these with `ignoreDuplicates: true` (`ON CONFLICT (id) DO NOTHING`)
/// avoids PostgreSQL `UPDATE` RLS evaluation and keeps duplicate retries
/// idempotent.
const Set<String> appendOnlySyncedTables = {
  'buku_kas',
  'foto_kesepakatan',
  'riwayat_perubahan',
  'panen_nota',
  'setoran_nota',
  'kabar_panen',
  'aturan_bonus',
  'potongan_timbangan',
};

bool _isTransientPostgrestOrPgCode(String? code) {
  if (code == null || code.isEmpty) return false;
  if (code == 'PGRST000' ||
      code == 'PGRST001' ||
      code == 'PGRST002' ||
      code == 'PGRST003') {
    return true;
  }
  if (code == '40001' || code == '40P01') return true;
  return code.startsWith('08') ||
      code.startsWith('53') ||
      code.startsWith('57');
}

bool _isJwtAuthPostgrestCode(String? code) {
  return code == 'PGRST301' || code == 'PGRST303';
}

String _formatDiagnosticMessage({
  required String message,
  String? code,
  Object? details,
  String? hint,
}) {
  final parts = <String>[message];
  if (code != null && code.isNotEmpty) {
    parts.add('[$code]');
  }
  final detailsStr = details?.toString().trim();
  if (detailsStr != null && detailsStr.isNotEmpty && detailsStr != 'null') {
    parts.add(detailsStr);
  }
  final hintStr = hint?.trim();
  if (hintStr != null && hintStr.isNotEmpty) {
    parts.add('($hintStr)');
  }
  return parts.join(' ');
}

/// Pure PostgREST / HTTP error mapper for `SupabaseSyncTransport` (`ENH-01`).
///
/// - HTTP `409` or Postgres `23505` (duplicate primary key `id`) is treated as
///   idempotent [SyncUploadSuccess].
/// - HTTP `401`, `408`, `429` or PostgREST JWT codes (`PGRST301`/`PGRST303`)
///   are returned as [SyncUploadClientRejected] with retryable status codes so
///   [BukuTimbangConnector] retries them as transient.
/// - HTTP `5xx` and transient Postgres/PostgREST codes (`08*`, `53*`, `57*`,
///   `40001`, `40P01`, `PGRST000..003`) return [SyncUploadServerFailure].
/// - Other `4xx` / RLS (`42501`) / check (`23514`) / FK (`23503`) / trigger
///   errors (`P0001`) return [SyncUploadClientRejected] so the row moves to
///   `kiriman_ditolak` ("Perlu tindakan").
SyncUploadResponse mapPostgrestErrorToSyncResponse({
  String? code,
  String? statusCode,
  required String message,
  Object? details,
  String? hint,
}) {
  final parsedStatus = int.tryParse(statusCode ?? '');
  final diagnostic = _formatDiagnosticMessage(
    message: message,
    code: code,
    details: details,
    hint: hint,
  );
  if (parsedStatus == 409 || code == '23505') {
    return const SyncUploadSuccess();
  }
  if (_isJwtAuthPostgrestCode(code) || parsedStatus == 401) {
    return SyncUploadClientRejected(statusCode: 401, reason: diagnostic);
  }
  if (parsedStatus != null && parsedStatus >= 500) {
    return SyncUploadServerFailure(
      statusCode: parsedStatus,
      message: diagnostic,
    );
  }
  if (_isTransientPostgrestOrPgCode(code)) {
    return SyncUploadServerFailure(
      statusCode: parsedStatus ?? 503,
      message: diagnostic,
    );
  }
  if (parsedStatus == 408 || parsedStatus == 429) {
    return SyncUploadClientRejected(
      statusCode: parsedStatus!,
      reason: diagnostic,
    );
  }
  if (code == '42501') {
    return SyncUploadClientRejected(
      statusCode: parsedStatus ?? 403,
      reason: diagnostic,
    );
  }
  return SyncUploadClientRejected(
    statusCode: parsedStatus ?? 400,
    reason: diagnostic,
  );
}

/// Real Supabase + PowerSync transport (`ENH-01`).
class SupabaseSyncTransport implements SyncTransport, DeviceConnectionMarker {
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
      if (_client.headers['x-kode-hp'] != code) {
        _client.headers = {..._client.headers, 'x-kode-hp': code};
      }
    }
  }

  Future<SyncUploadResponse> _handlePostgrestError(PostgrestException e) async {
    if (_isJwtAuthPostgrestCode(e.code)) {
      try {
        await _client.auth.refreshSession();
      } catch (_) {
        // Ignore refresh failures offline; connector retries with backoff.
      }
    }
    return mapPostgrestErrorToSyncResponse(
      code: e.code,
      statusCode: e.code == '42501' ? '403' : null,
      message: e.message,
      details: e.details,
      hint: e.hint,
    );
  }

  @override
  Future<DateTime?> markDeviceConnected() async {
    _attachDeviceHeader();
    final result = await _client.rpc<Object?>('tandai_perangkat_tersambung');
    return result is String ? DateTime.parse(result).toUtc() : null;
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
      final isAppendOnly = appendOnlySyncedTables.contains(table);
      await _client
          .from(table)
          .upsert(data, onConflict: 'id', ignoreDuplicates: isAppendOnly);
      return const SyncUploadSuccess();
    } on PostgrestException catch (e) {
      return _handlePostgrestError(e);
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
      return _handlePostgrestError(e);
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
      return _handlePostgrestError(e);
    } on SocketException catch (e) {
      return SyncUploadServerFailure(message: e.message);
    } on TimeoutException catch (e) {
      return SyncUploadServerFailure(message: e.message ?? 'Timeout');
    } catch (e) {
      return SyncUploadServerFailure(message: e.toString());
    }
  }
}

/// Drains local `ps_crud` transactions sequentially directly to Supabase when
/// `SUPABASE_URL` is configured without a `POWERSYNC_URL`.
///
/// Reuses [BukuTimbangConnector] so idempotency, 4xx rejection routing to
/// `kiriman_ditolak`, and 5xx/offline exponential backoff behave identically
/// with or without PowerSync.
class DirectSupabaseSyncRunner {
  final PowerSyncDatabase _db;
  final BukuTimbangConnector _connector;
  final ServerHealthTracker _healthTracker;
  final void Function(bool degraded)? _onServerDegradedChanged;

  bool _disposed = false;
  bool _draining = false;
  bool _needsAnotherPass = false;
  Timer? _retryTimer;

  DirectSupabaseSyncRunner({
    required PowerSyncDatabase db,
    required BukuTimbangConnector connector,
    required ServerHealthTracker healthTracker,
    void Function(bool degraded)? onServerDegradedChanged,
  }) : _db = db,
       _connector = connector,
       _healthTracker = healthTracker,
       _onServerDegradedChanged = onServerDegradedChanged;

  /// Triggers an asynchronous drain of all queued `ps_crud` transactions.
  Future<void> triggerSync() async {
    if (_disposed) return;
    if (_draining) {
      _needsAnotherPass = true;
      return;
    }
    _retryTimer?.cancel();
    _retryTimer = null;
    _draining = true;

    try {
      do {
        _needsAnotherPass = false;
        while (!_disposed) {
          final tx = await _db.getNextCrudTransaction();
          if (tx == null) break;
          try {
            await _connector.uploadTransaction(_db, tx);
            _onServerDegradedChanged?.call(
              _healthTracker.state.isServerDegraded,
            );
          } on TransientSyncException {
            _onServerDegradedChanged?.call(
              _healthTracker.state.isServerDegraded,
            );
            _scheduleRetry();
            return;
          }
        }
      } while (_needsAnotherPass && !_disposed);
    } finally {
      _draining = false;
    }
  }

  void _scheduleRetry() {
    if (_disposed) return;
    _retryTimer?.cancel();
    final delay = _healthTracker.state.nextRetryDelay;
    final effectiveDelay = delay > Duration.zero
        ? delay
        : const Duration(seconds: 10);
    _retryTimer = Timer(effectiveDelay, () {
      if (!_disposed) {
        unawaited(triggerSync());
      }
    });
  }

  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _retryTimer = null;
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

/// Coordinates data uploads to Supabase (via full PowerSync bidirectional sync
/// when `POWERSYNC_URL` is configured, or via [DirectSupabaseSyncRunner] when
/// only Supabase is configured) and keeps [syncIndicatorProvider] live from
/// `ps_crud` and `kiriman_ditolak` (`ENH-01`).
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
  final staffRepo = ref.watch(staffRepositoryProvider);
  var disposed = false;

  DirectSupabaseSyncRunner? directRunner;

  if (serverConfig.hasSupabaseConfig && !serverConfig.useLocalDemoAccount) {
    if (session == null || session.isDeviceRevoked) {
      unawaited(db.disconnect());
    } else {
      final transport = SupabaseSyncTransport(
        client: Supabase.instance.client,
        powerSyncUrl: serverConfig.powerSyncUrl,
        deviceCodeProvider: () =>
            ref.read(sessionControllerProvider)?.deviceCode ??
            session.deviceCode,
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
            ref.read(sessionControllerProvider)?.deviceCode ??
            session.deviceCode,
        connectionMarker: transport,
        onDeviceConnected: (serverNowUtc) async {
          await staffRepo.recordDeviceConnected(
            accountId: session.accountId,
            deviceCode: session.deviceCode,
          );
          if (disposed) return;
          ref
              .read(syncIndicatorProvider.notifier)
              .setClockSkewed(
                checkDeviceClockSkew(
                  deviceNowUtc: clock.nowUtc(),
                  serverNowUtc: serverNowUtc,
                ).isSkewed,
              );
        },
      );

      if (serverConfig.hasServerEndpoints) {
        unawaited(db.connect(connector: connector));
      } else {
        directRunner = DirectSupabaseSyncRunner(
          db: db,
          connector: connector,
          healthTracker: healthTracker,
          onServerDegradedChanged: (degraded) {
            if (!disposed) {
              Future.microtask(() {
                if (!disposed) {
                  ref
                      .read(syncIndicatorProvider.notifier)
                      .setServerDegraded(degraded);
                }
              });
            }
          },
        );
        unawaited(connector.markDeviceConnected());
        unawaited(directRunner.triggerSync());
      }
    }
  }

  // UC-02: unsent rows older than a day. `ps_crud` has no timestamp of its own,
  // so the age comes from the creation time inside each queued insert.
  Future<void> refreshOldestPending(int pendingCount) async {
    DateTime? oldest;
    if (pendingCount > 0) {
      final row = await db.get(
        r"""
        SELECT MIN(json_extract(data, '$.data.dibuat_pada')) AS tertua
        FROM ps_crud WHERE json_extract(data, '$.op') = 'PUT'
        """,
      );
      oldest = DateTime.tryParse((row['tertua'] as String?) ?? '')?.toUtc();
    }
    if (disposed) return;
    ref
        .read(syncIndicatorProvider.notifier)
        .setPendingOverOneDay(
          healthTracker.state.shouldShowDailyUnsyncedReminder(
            pendingCount: pendingCount,
            oldestPendingAtUtc: oldest,
            nowUtc: clock.nowUtc(),
          ),
        );
  }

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
              unawaited(refreshOldestPending(total));
            }
          });
          if (total > 0 && directRunner != null) {
            unawaited(directRunner.triggerSync());
          }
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
    directRunner?.dispose();
    crudSub.cancel();
    rejectedSub.cancel();
  });
});
