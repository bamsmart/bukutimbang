import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/sync/rejected_upload_repository.dart';
import 'package:bukutimbang/core/sync/server_health.dart';
import 'package:bukutimbang/core/sync/sync_connector.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FakeSyncTransport implements SyncTransport {
  /// Remote rows keyed by `table:id` to verify idempotent upsert (K2).
  final Map<String, Map<String, dynamic>> remoteRows = {};

  /// Optional per-id override response (e.g. 4xx or 5xx).
  final Map<String, SyncUploadResponse> responsesById = {};
  bool failAllWith5xx = false;

  @override
  Future<PowerSyncCredentials?> fetchCredentials() async {
    return PowerSyncCredentials(
      endpoint: 'https://example.powersync.local',
      token: 'fake-jwt-token',
    );
  }

  @override
  Future<SyncUploadResponse> upsertRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    if (failAllWith5xx) {
      return const SyncUploadServerFailure(
        statusCode: 503,
        message: 'Service Unavailable',
      );
    }
    final override = responsesById[id];
    if (override != null) return override;

    remoteRows['$table:$id'] = Map<String, dynamic>.from(data);
    return const SyncUploadSuccess();
  }

  @override
  Future<SyncUploadResponse> patchRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    if (failAllWith5xx) {
      return const SyncUploadServerFailure(
        statusCode: 503,
        message: 'Service Unavailable',
      );
    }
    final override = responsesById[id];
    if (override != null) return override;

    final existing = remoteRows['$table:$id'] ?? <String, dynamic>{'id': id};
    remoteRows['$table:$id'] = <String, dynamic>{...existing, ...data};
    return const SyncUploadSuccess();
  }

  @override
  Future<SyncUploadResponse> deleteRow({
    required String table,
    required String id,
  }) async {
    remoteRows.remove('$table:$id');
    return const SyncUploadSuccess();
  }
}

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late _FakeSyncTransport transport;
  late RejectedUploadRepository rejectedRepo;
  late ServerHealthTracker healthTracker;
  late FixedClock clock;
  late BukuTimbangConnector connector;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_sync_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'sync.db'));
    transport = _FakeSyncTransport();
    rejectedRepo = const RejectedUploadRepository();
    healthTracker = ServerHealthTracker();
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
    connector = BukuTimbangConnector(
      transport: transport,
      rejectedRepo: rejectedRepo,
      healthTracker: healthTracker,
      clock: clock,
      idGenerator: SequenceIdGenerator(),
      currentAccountId: () => 'acc-1',
      currentDeviceCode: () => 'K7QD',
    );
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> insertReceipt(String id, String number) {
    return db.execute(
      '''
      INSERT INTO nota (
        id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, sesi_id,
        anggota_id, nomor, status, total_netto_gram, penyesuaian, nota_akar_id
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        id,
        clock.nowIsoUtc(),
        'acc-1',
        'K7QD',
        'biz-1',
        'ses-1',
        'mem-1',
        number,
        'draf',
        50000,
        0,
        id,
      ],
    );
  }

  test(
    'K1 & K2: saves 5 receipts offline, uploads idempotently without duplicates',
    () async {
      for (var i = 1; i <= 5; i++) {
        await insertReceipt('nota-00$i', 'K7QD-000$i');
      }

      final localCount = await db.get('SELECT COUNT(*) AS c FROM nota');
      expect(localCount['c'], 5);

      final crudCount = await db.get('SELECT COUNT(*) AS c FROM ps_crud');
      expect(crudCount['c'], 5);

      // Upload all 5 pending transactions.
      while (await db.getNextCrudTransaction() != null) {
        await connector.uploadData(db);
      }

      expect(transport.remoteRows.length, 5);
      expect((await db.get('SELECT COUNT(*) AS c FROM ps_crud'))['c'], 0);

      // K2: Re-sending the same id twice keeps only 1 row on server.
      await transport.upsertRow(
        table: 'nota',
        id: 'nota-001',
        data: {'id': 'nota-001', 'nomor': 'K7QD-0001'},
      );
      expect(transport.remoteRows.length, 5);
    },
  );

  test(
    'K3: 4xx rejection moves row to kiriman_ditolak and continues queue',
    () async {
      await insertReceipt('nota-bad', 'K7QD-0001');
      await insertReceipt('nota-good', 'K7QD-0002');

      transport.responsesById['nota-bad'] = const SyncUploadClientRejected(
        statusCode: 400,
        reason: 'Nota sudah terkunci',
      );

      while (await db.getNextCrudTransaction() != null) {
        await connector.uploadData(db);
      }

      // Bad row moved to kiriman_ditolak with readable reason.
      final rejected = await rejectedRepo.listOpen(db);
      expect(rejected.length, 1);
      expect(rejected.single.table, 'nota');
      expect(rejected.single.rowId, 'nota-bad');
      expect(rejected.single.reason, contains('Nota sudah terkunci'));

      // Good row still uploaded cleanly!
      expect(transport.remoteRows.containsKey('nota:nota-good'), isTrue);
      expect(transport.remoteRows.containsKey('nota:nota-bad'), isFalse);
    },
  );

  test('5xx error keeps transaction queued and succeeds on retry', () async {
    await insertReceipt('nota-retry', 'K7QD-0009');

    transport.failAllWith5xx = true;
    await expectLater(
      connector.uploadData(db),
      throwsA(isA<TransientSyncException>()),
    );

    expect(healthTracker.state.isServerDegraded, isTrue);
    expect(healthTracker.state.consecutiveFailures, 1);
    expect(await db.getNextCrudTransaction(), isNotNull);

    // Server recovers -> retry succeeds and clears degraded flag.
    transport.failAllWith5xx = false;
    await connector.uploadData(db);

    expect(healthTracker.state.isServerDegraded, isFalse);
    expect(transport.remoteRows.containsKey('nota:nota-retry'), isTrue);
    expect(await db.getNextCrudTransaction(), isNull);
  });

  group('UC-26-T3: phone is marked as connected before uploading', () {
    late _FakeMarker marker;
    late List<DateTime> reported;

    BukuTimbangConnector markedConnector() => BukuTimbangConnector(
      transport: transport,
      rejectedRepo: rejectedRepo,
      healthTracker: healthTracker,
      clock: clock,
      idGenerator: SequenceIdGenerator(),
      currentAccountId: () => 'acc-1',
      currentDeviceCode: () => 'K7QD',
      connectionMarker: marker,
      onDeviceConnected: (serverNow) async => reported.add(serverNow),
    );

    setUp(() {
      marker = _FakeMarker(() => transport.remoteRows.length);
      reported = [];
    });

    test(
      'marks first, once per interval, and reports the server clock',
      () async {
        final marked = markedConnector();
        await insertReceipt('nota-1', 'N1');
        await marked.uploadData(db);
        await insertReceipt('nota-2', 'N2');
        await marked.uploadData(db);

        expect(marker.uploadedRowsAtCall, [0]);
        expect(reported, [marker.serverNow]);
        expect(
          transport.remoteRows.keys,
          containsAll(['nota:nota-1', 'nota:nota-2']),
        );
      },
    );

    test('a failing mark never stops the upload and is retried', () async {
      final marked = markedConnector();
      marker.fail = true;
      await insertReceipt('nota-1', 'N1');
      await marked.uploadData(db);
      expect(transport.remoteRows, contains('nota:nota-1'));
      expect(reported, isEmpty);

      marker.fail = false;
      await marked.markDeviceConnected();
      expect(reported, hasLength(1));
    });
  });
}

class _FakeMarker implements DeviceConnectionMarker {
  _FakeMarker(this._uploadedRows);

  final int Function() _uploadedRows;
  final serverNow = DateTime.utc(2026, 12, 28, 8);
  final uploadedRowsAtCall = <int>[];
  bool fail = false;

  @override
  Future<DateTime?> markDeviceConnected() async {
    uploadedRowsAtCall.add(_uploadedRows());
    if (fail) throw StateError('offline');
    return serverNow;
  }
}
