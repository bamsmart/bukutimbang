import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/sync/rejected_upload_repository.dart';
import 'package:bukutimbang/core/sync/server_health.dart';
import 'package:bukutimbang/core/sync/supabase_sync_transport.dart';
import 'package:bukutimbang/core/sync/sync_connector.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/data/account_repository.dart';
import 'package:bukutimbang/features/account/data/auth_client.dart';
import 'package:bukutimbang/features/account/data/local_session_store.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/verification/data/external_verification_repository.dart';
import 'package:bukutimbang/features/verification/domain/external_verification_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _StubSyncTransport implements SyncTransport {
  final Map<String, Map<String, dynamic>> remoteRows = {};
  final Map<String, SyncUploadResponse> responseById = {};
  bool offline = false;

  @override
  Future<PowerSyncCredentials?> fetchCredentials() async => null;

  @override
  Future<SyncUploadResponse> upsertRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    if (offline) {
      return const SyncUploadServerFailure(
        statusCode: 503,
        message: 'No internet',
      );
    }
    final custom = responseById[id];
    if (custom != null) return custom;
    remoteRows['$table:$id'] = Map<String, dynamic>.from(data);
    return const SyncUploadSuccess();
  }

  @override
  Future<SyncUploadResponse> patchRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    if (offline) {
      return const SyncUploadServerFailure(
        statusCode: 503,
        message: 'No internet',
      );
    }
    final custom = responseById[id];
    if (custom != null) return custom;
    final prev = remoteRows['$table:$id'] ?? <String, dynamic>{'id': id};
    remoteRows['$table:$id'] = <String, dynamic>{...prev, ...data};
    return const SyncUploadSuccess();
  }

  @override
  Future<SyncUploadResponse> deleteRow({
    required String table,
    required String id,
  }) async {
    if (offline) {
      return const SyncUploadServerFailure(
        statusCode: 503,
        message: 'No internet',
      );
    }
    remoteRows.remove('$table:$id');
    return const SyncUploadSuccess();
  }
}

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bt_direct_sync_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'direct.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 31, 6, 0, 0));
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('DirectSupabaseSyncRunner (Supabase-only mode without PowerSync)', () {
    test(
      'drains queued SQLite mutations, retries after offline outage, and routes 4xx to kiriman_ditolak',
      () async {
        final transport = _StubSyncTransport();
        final rejectedRepo = const RejectedUploadRepository();
        final healthTracker = ServerHealthTracker();
        final degradedEvents = <bool>[];

        final connector = BukuTimbangConnector(
          transport: transport,
          rejectedRepo: rejectedRepo,
          healthTracker: healthTracker,
          clock: clock,
          idGenerator: SequenceIdGenerator(),
          currentAccountId: () => 'acc-1',
          currentDeviceCode: () => 'DEV1',
        );

        final runner = DirectSupabaseSyncRunner(
          db: db,
          connector: connector,
          healthTracker: healthTracker,
          onServerDegradedChanged: degradedEvents.add,
        );
        addTearDown(runner.dispose);

        // Simulate airplane mode: write business + member locally while offline.
        transport.offline = true;
        final now = clock.nowIsoUtc();
        await db.execute(
          '''
          INSERT INTO bisnis (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            nama, komoditas, pemilik_akun_id, pembulatan_gram, boleh_ubah_potongan
          ) VALUES ('biz-1', ?, 'acc-1', 'DEV1', 'UD Makmur', 'karet', 'acc-1', 0, 0)
          ''',
          [now],
        );
        await db.execute(
          '''
          INSERT INTO anggota (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, nama, status_undangan, keadaan_utang, aktif
          ) VALUES ('mem-bad', ?, 'acc-1', 'DEV1', 'biz-1', 'Rusak', 'belum', 'normal', 1)
          ''',
          [now],
        );
        await db.execute(
          '''
          INSERT INTO anggota (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, nama, status_undangan, keadaan_utang, aktif
          ) VALUES ('mem-ok', ?, 'acc-1', 'DEV1', 'biz-1', 'Pak Budi', 'belum', 'normal', 1)
          ''',
          [now],
        );

        await runner.triggerSync();
        expect(healthTracker.state.isServerDegraded, isTrue);
        expect(degradedEvents.last, isTrue);
        expect((await db.get('SELECT COUNT(*) AS c FROM ps_crud'))['c'], 3);

        // Signal returns; mem-bad fails 403 while biz-1 & mem-ok succeed.
        transport.offline = false;
        transport.responseById['mem-bad'] = const SyncUploadClientRejected(
          statusCode: 403,
          reason: 'RLS ditolak',
        );

        await runner.triggerSync();

        expect(healthTracker.state.isServerDegraded, isFalse);
        expect(degradedEvents.last, isFalse);
        expect((await db.get('SELECT COUNT(*) AS c FROM ps_crud'))['c'], 0);
        expect(transport.remoteRows.containsKey('bisnis:biz-1'), isTrue);
        expect(transport.remoteRows.containsKey('anggota:mem-ok'), isTrue);
        expect(transport.remoteRows.containsKey('anggota:mem-bad'), isFalse);

        final rejected = await rejectedRepo.listOpen(db);
        expect(rejected.length, 1);
        expect(rejected.single.table, 'anggota');
        expect(rejected.single.rowId, 'mem-bad');
      },
    );
  });

  group('SupabaseSyncTransport error mapping & append-only classification', () {
    test('maps JWT expiry and transient Postgres/PostgREST codes as retryable', () {
      final jwtExpired = mapPostgrestErrorToSyncResponse(
        code: 'PGRST303',
        message: 'JWT expired',
      );
      expect(jwtExpired, isA<SyncUploadClientRejected>());
      expect((jwtExpired as SyncUploadClientRejected).statusCode, 401);

      final jwtInvalid = mapPostgrestErrorToSyncResponse(
        code: 'PGRST301',
        message: 'JWSError',
      );
      expect(jwtInvalid, isA<SyncUploadClientRejected>());
      expect((jwtInvalid as SyncUploadClientRejected).statusCode, 401);

      for (final transientCode in [
        'PGRST000',
        'PGRST002',
        '08006',
        '53300',
        '57P01',
        '40001',
      ]) {
        final resp = mapPostgrestErrorToSyncResponse(
          code: transientCode,
          message: 'Transient failure',
        );
        expect(
          resp,
          isA<SyncUploadServerFailure>(),
          reason: '$transientCode must be retried as SyncUploadServerFailure',
        );
      }

      final rlsWithDetails = mapPostgrestErrorToSyncResponse(
        code: '42501',
        message: 'permission denied',
        details: 'policy buku_kas',
        hint: 'check x-kode-hp',
      );
      expect(rlsWithDetails, isA<SyncUploadClientRejected>());
      final rej = rlsWithDetails as SyncUploadClientRejected;
      expect(rej.statusCode, 403);
      expect(rej.reason, contains('42501'));
      expect(rej.reason, contains('policy buku_kas'));
      expect(rej.reason, contains('check x-kode-hp'));
    });

    test('appendOnlySyncedTables protects append-only ledger & audit tables', () {
      expect(
        appendOnlySyncedTables,
        containsAll([
          'buku_kas',
          'foto_kesepakatan',
          'riwayat_perubahan',
          'panen_nota',
          'setoran_nota',
          'kabar_panen',
          'aturan_bonus',
          'potongan_timbangan',
        ]),
      );
      expect(appendOnlySyncedTables, isNot(contains('akun')));
      expect(appendOnlySyncedTables, isNot(contains('perangkat')));
      expect(appendOnlySyncedTables, isNot(contains('nota')));
      expect(appendOnlySyncedTables, isNot(contains('bisnis')));
    });

    test('computeIsOnline supports Supabase-only mode without PowerSync', () {
      expect(
        computeIsOnline(
          useLocalDemoAccount: false,
          powerSyncConnected: false,
          isServerDegraded: false,
          hasPowerSyncEndpoint: false,
        ),
        isTrue,
      );
      expect(
        computeIsOnline(
          useLocalDemoAccount: false,
          powerSyncConnected: false,
          isServerDegraded: true,
          hasPowerSyncEndpoint: false,
        ),
        isFalse,
      );
      expect(
        computeIsOnline(
          useLocalDemoAccount: false,
          powerSyncConnected: false,
          isServerDegraded: false,
          hasPowerSyncEndpoint: true,
        ),
        isFalse,
      );
    });
  });

  group('Multi-device bootstrap & external verification persistence', () {
    test('AccountRepository writes perangkat before akun in ps_crud', () async {
      final repo = AccountRepository(
        db: db,
        authClient: LocalDemoAuthClient(),
        sessionStore: InMemorySessionStore(),
        clock: clock,
        idGenerator: SequenceIdGenerator(),
        generateCode: () => 'HP2A',
      );

      final outcome = await repo.signInWithGoogle();
      expect(outcome.session, isNotNull);

      final tx = await db.getNextCrudTransaction();
      expect(tx, isNotNull);
      final tables = tx!.crud.map((e) => e.table).toList();
      expect(tables.indexOf('perangkat'), greaterThanOrEqualTo(0));
      expect(tables.indexOf('akun'), greaterThanOrEqualTo(0));
      expect(
        tables.indexOf('perangkat'),
        lessThan(tables.indexOf('akun')),
        reason: 'perangkat must upload before akun for multi-device RLS',
      );
    });

    test(
      'ExternalVerificationRepository persists issued link to server writer',
      () async {
        final now = clock.nowIsoUtc();
        await db.execute(
          '''
          INSERT INTO lahan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            pemilik_akun_id, nama, komoditas, luas_m2,
            sudah_menghasilkan, batas_hari_kosong, batas_hari_setor, status
          ) VALUES ('plot-1', ?, 'owner-1', 'DEV1', 'owner-1', 'Kebun Utara', 'karet', 10000, 1, 14, 7, 'aktif')
          ''',
          [now],
        );

        ExternalVerificationLink? persistedLink;
        String? persistedActor;
        String? persistedDeviceCode;

        final repo = ExternalVerificationRepository(
          db,
          clock: clock,
          persistLinkToServer: (
            link, {
            required actorAccountId,
            required deviceCode,
          }) async {
            persistedLink = link;
            persistedActor = actorAccountId;
            persistedDeviceCode = deviceCode;
          },
        );

        await repo.approveCollectorPhone(
          plotId: 'plot-1',
          collectorName: 'Toke Luar',
          whatsappNumber: '081234567890',
          actorAccountId: 'owner-1',
          deviceCode: 'DEV1',
        );

        final issued = await repo.prepareVerificationRequest(
          plotId: 'plot-1',
          plotReceiptId: 'nl-1',
          collectorPhone: '081234567890',
          actorAccountId: 'owner-1',
          deviceCode: 'DEV1',
        );

        expect(persistedLink, isNotNull);
        expect(persistedLink!.id, issued.link.id);
        expect(persistedLink!.tokenHash, issued.link.tokenHash);
        expect(persistedActor, 'owner-1');
        expect(persistedDeviceCode, 'DEV1');
      },
    );
  });
}
