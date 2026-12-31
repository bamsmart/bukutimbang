import 'dart:convert';

import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/sync/rejected_upload_repository.dart';
import 'package:bukutimbang/core/sync/server_health.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:powersync/powersync.dart';

/// Result of sending a single mutation row to the remote server.
sealed class SyncUploadResponse {
  const SyncUploadResponse();
}

class SyncUploadSuccess extends SyncUploadResponse {
  const SyncUploadSuccess();
}

/// Permanent rule/validation rejection (HTTP 4xx). Must NOT be retried; row is
/// moved to `kiriman_ditolak` and the queue continues.
class SyncUploadClientRejected extends SyncUploadResponse {
  final int statusCode;
  final String reason;

  const SyncUploadClientRejected({
    required this.statusCode,
    required this.reason,
  });
}

/// Transient network or server failure (HTTP 5xx or offline). Must be retried
/// with backoff without losing local records.
class SyncUploadServerFailure extends SyncUploadResponse {
  final int? statusCode;
  final String message;

  const SyncUploadServerFailure({
    required this.message,
    this.statusCode,
  });
}

/// Exception thrown when a transient 5xx/network error occurs so PowerSync
/// keeps the transaction in the queue and retries later.
class TransientSyncException implements Exception {
  final int? statusCode;
  final String message;

  const TransientSyncException(this.message, {this.statusCode});

  @override
  String toString() =>
      'TransientSyncException(statusCode: $statusCode, message: $message)';
}

/// Transport abstraction for uploading a single CRUD entry using idempotent
/// upsert by `id`.
abstract interface class SyncTransport {
  Future<PowerSyncCredentials?> fetchCredentials();

  Future<SyncUploadResponse> upsertRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  });

  Future<SyncUploadResponse> patchRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  });

  Future<SyncUploadResponse> deleteRow({
    required String table,
    required String id,
  });
}

/// Tells the server that this phone is online right now (`UC-26-T3`).
///
/// Must run before queued rows are uploaded: the server refuses staff rows from
/// a phone that has not been marked as connected within 7 days.
abstract interface class DeviceConnectionMarker {
  /// Returns the server clock, or `null` when the phone could not be marked
  /// (offline, not registered yet, or removed from the account).
  Future<DateTime?> markDeviceConnected();
}

/// How often a connected phone refreshes its "last connected" mark.
const Duration deviceConnectionMarkInterval = Duration(hours: 6);

/// PowerSync backend connector that uploads per transaction with idempotent
/// upsert by `id`, routes 4xx rejections to `kiriman_ditolak`, and retries 5xx.
class BukuTimbangConnector extends PowerSyncBackendConnector {
  final SyncTransport _transport;
  final RejectedUploadRepository _rejectedRepo;
  final ServerHealthTracker _healthTracker;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final String Function() _currentAccountId;
  final String Function() _currentDeviceCode;
  final DeviceConnectionMarker? _connectionMarker;
  final Future<void> Function(DateTime serverNowUtc)? _onDeviceConnected;
  DateTime? _lastMarkedAtUtc;

  BukuTimbangConnector({
    required SyncTransport transport,
    required RejectedUploadRepository rejectedRepo,
    required ServerHealthTracker healthTracker,
    required Clock clock,
    required IdGenerator idGenerator,
    required String Function() currentAccountId,
    required String Function() currentDeviceCode,
    DeviceConnectionMarker? connectionMarker,
    Future<void> Function(DateTime serverNowUtc)? onDeviceConnected,
  }) : _transport = transport,
       _rejectedRepo = rejectedRepo,
       _healthTracker = healthTracker,
       _clock = clock,
       _idGenerator = idGenerator,
       _currentAccountId = currentAccountId,
       _currentDeviceCode = currentDeviceCode,
       _connectionMarker = connectionMarker,
       _onDeviceConnected = onDeviceConnected;

  @override
  Future<PowerSyncCredentials?> fetchCredentials() async {
    final credentials = await _transport.fetchCredentials();
    if (credentials != null) await markDeviceConnected();
    return credentials;
  }

  /// Marks this phone as connected, at most once per
  /// [deviceConnectionMarkInterval]. Never blocks or fails an upload.
  Future<void> markDeviceConnected() async {
    final marker = _connectionMarker;
    if (marker == null) return;
    final now = _clock.nowUtc();
    final last = _lastMarkedAtUtc;
    if (last != null &&
        now.difference(last).abs() < deviceConnectionMarkInterval) {
      return;
    }
    try {
      final serverNow = await marker.markDeviceConnected();
      if (serverNow == null) return;
      _lastMarkedAtUtc = now;
      await _onDeviceConnected?.call(serverNow);
    } catch (_) {
      // Tried again on the next upload or reconnect.
    }
  }

  @override
  Future<void> uploadData(PowerSyncDatabase database) async {
    final transaction = await database.getNextCrudTransaction();
    if (transaction == null) return;

    await uploadTransaction(database, transaction);
  }

  /// Processes a single [CrudTransaction] sequentially.
  ///
  /// - 2xx: continues to next entry, then completes transaction.
  /// - 4xx: records row in `kiriman_ditolak`, does NOT retry, continues queue.
  /// - 5xx / network: records server outage state and throws
  ///   [TransientSyncException] without completing the transaction so it retries.
  Future<void> uploadTransaction(
    PowerSyncDatabase database,
    CrudTransaction transaction,
  ) async {
    await markDeviceConnected();
    for (final entry in transaction.crud) {
      final response = await _sendEntry(entry);

      switch (response) {
        case SyncUploadSuccess():
          _healthTracker.recordSuccess();
        case SyncUploadClientRejected(:final statusCode, :final reason):
          // Transient auth/timeout/rate-limit 4xx codes must be retried rather
          // than permanently moved to kiriman_ditolak.
          if (statusCode == 401 || statusCode == 408 || statusCode == 429) {
            _healthTracker.recordServerFailure(
              nowUtc: _clock.nowUtc(),
              message: reason,
            );
            throw TransientSyncException(reason, statusCode: statusCode);
          }
          _healthTracker.recordSuccess();
          await _rejectedRepo.recordRejection(
            database,
            id: _idGenerator.nextId(),
            createdAt: _clock.nowIsoUtc(),
            createdBy: _currentAccountId(),
            deviceCode: _currentDeviceCode(),
            table: entry.table,
            rowId: entry.id,
            payloadJson: jsonEncode({
              'id': entry.id,
              'op': entry.op.name,
              ...?entry.opData,
            }),
            reason: reason,
          );
        case SyncUploadServerFailure(:final statusCode, :final message):
          _healthTracker.recordServerFailure(
            nowUtc: _clock.nowUtc(),
            message: message,
          );
          throw TransientSyncException(message, statusCode: statusCode);
      }
    }

    await transaction.complete();
  }

  Future<SyncUploadResponse> _sendEntry(CrudEntry entry) {
    return switch (entry.op) {
      UpdateType.put => _transport.upsertRow(
        table: entry.table,
        id: entry.id,
        data: <String, dynamic>{'id': entry.id, ...?entry.opData},
      ),
      UpdateType.patch => _transport.patchRow(
        table: entry.table,
        id: entry.id,
        data: <String, dynamic>{...?entry.opData},
      ),
      UpdateType.delete => _transport.deleteRow(
        table: entry.table,
        id: entry.id,
      ),
    };
  }
}
