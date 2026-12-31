import 'dart:io';

import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/db/schema.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/notifications/device_notification_service.dart';
import 'package:bukutimbang/core/sync/rejected_upload_repository.dart';
import 'package:bukutimbang/core/sync/server_health.dart';
import 'package:bukutimbang/core/sync/supabase_sync_transport.dart';
import 'package:bukutimbang/core/sync/sync_connector.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';

class _SeqId implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'sanit-id-${++_n}';
}

class _RecordingTransport implements SyncTransport {
  final List<String> calls = [];

  @override
  Future<PowerSyncCredentials?> fetchCredentials() async => null;

  @override
  Future<SyncUploadResponse> upsertRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    calls.add('upsert:$table:$id');
    return const SyncUploadSuccess();
  }

  @override
  Future<SyncUploadResponse> patchRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    calls.add('patch:$table:$id:${data.keys.join(',')}');
    return const SyncUploadSuccess();
  }

  @override
  Future<SyncUploadResponse> deleteRow({
    required String table,
    required String id,
  }) async {
    calls.add('delete:$table:$id');
    return const SyncUploadSuccess();
  }
}

void main() {
  final clock = FixedClock(DateTime.utc(2026, 6, 15, 9, 0));

  group('ENH-01 & ENH-02: Sync transport & online status', () {
    test('mapPostgrestErrorToSyncResponse maps 409/23505, 42501, 429, 5xx', () {
      expect(
        mapPostgrestErrorToSyncResponse(code: '23505', message: 'duplicate'),
        isA<SyncUploadSuccess>(),
      );
      expect(
        mapPostgrestErrorToSyncResponse(statusCode: '409', message: 'conflict'),
        isA<SyncUploadSuccess>(),
      );
      final rls = mapPostgrestErrorToSyncResponse(
        code: '42501',
        message: 'row-level security',
      );
      expect(rls, isA<SyncUploadClientRejected>());
      expect((rls as SyncUploadClientRejected).statusCode, 403);

      final rateLimit = mapPostgrestErrorToSyncResponse(
        statusCode: '429',
        message: 'Too many requests',
      );
      expect(rateLimit, isA<SyncUploadClientRejected>());
      expect((rateLimit as SyncUploadClientRejected).statusCode, 429);

      final serverErr = mapPostgrestErrorToSyncResponse(
        statusCode: '503',
        message: 'Unavailable',
      );
      expect(serverErr, isA<SyncUploadServerFailure>());
    });

    test('BukuTimbangConnector routes UpdateType.patch to patchRow only', () async {
      final tempDir = await Directory.systemTemp.createTemp('bt_patch_');
      final db = await openLocalDatabase(path: '${tempDir.path}/patch.db');
      addTearDown(() async {
        await db.close();
        await tempDir.delete(recursive: true);
      });

      final transport = _RecordingTransport();
      final connector = BukuTimbangConnector(
        transport: transport,
        rejectedRepo: const RejectedUploadRepository(),
        healthTracker: ServerHealthTracker(),
        clock: clock,
        idGenerator: _SeqId(),
        currentAccountId: () => 'acc-1',
        currentDeviceCode: () => 'AAAA',
      );

      final tx = CrudTransaction(
        crud: [
          CrudEntry(1, UpdateType.put, 'nota', 'n-1', null, const {'status': 'draf'}),
          CrudEntry(2, UpdateType.patch, 'nota', 'n-1', null, const {'status': 'terkunci'}),
        ],
        complete: ({String? writeCheckpoint}) async {},
        transactionId: 1,
      );

      await connector.uploadTransaction(db, tx);
      expect(transport.calls, [
        'upsert:nota:n-1',
        'patch:nota:n-1:status',
      ]);
    });

    test('computeIsOnline respects server health and PowerSync connection', () {
      expect(
        computeIsOnline(
          useLocalDemoAccount: false,
          powerSyncConnected: false,
          isServerDegraded: false,
        ),
        isFalse,
      );
      expect(
        computeIsOnline(
          useLocalDemoAccount: false,
          powerSyncConnected: true,
          isServerDegraded: true,
        ),
        isFalse,
      );
      expect(
        computeIsOnline(
          useLocalDemoAccount: false,
          powerSyncConnected: true,
          isServerDegraded: false,
        ),
        isTrue,
      );
    });
  });

  group('ENH-03 / UC-13-T4 & potongan_timbangan.cara SQLite regressions', () {
    late PowerSyncDatabase db;
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bt_enh03_');
      db = await openLocalDatabase(path: '${tempDir.path}/enh03.db');
      final now = clock.nowIsoUtc();

      await db.execute(
        '''
        INSERT INTO bisnis (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          nama, komoditas, pemilik_akun_id, pembulatan_gram, boleh_ubah_potongan
        ) VALUES ('biz-1', ?, 'acc-col', 'AAAA', 'UD Maju', 'karet', 'acc-col', 0, 1)
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO tempat (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nama, aktif)
        VALUES ('loc-1', ?, 'acc-col', 'AAAA', 'biz-1', 'Gudang', 1)
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO kualitas (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nama, aktif)
        VALUES ('qual-1', ?, 'acc-col', 'AAAA', 'biz-1', 'Umum', 1)
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO anggota (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, nama, status_undangan, keadaan_utang, aktif
        ) VALUES ('mem-1', ?, 'acc-col', 'AAAA', 'biz-1', 'Pak Budi', 'aktif', 'normal', 1)
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO sesi_timbang (
          id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, tempat_id, tanggal, status
        ) VALUES ('ses-1', ?, 'acc-col', 'AAAA', 'biz-1', 'loc-1', '2026-06-15', 'buka')
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          pemilik_akun_id, nama, komoditas, luas_m2, sudah_menghasilkan,
          batas_hari_kosong, batas_hari_setor, status
        ) VALUES ('plot-1', ?, 'acc-own', 'BBBB', 'acc-own', 'Kebun Utara', 'karet', 20000, 1, 14, 7, 'aktif')
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO garapan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, penggarap_akun_id, nama_penggarap, cara_upah, cara_bayar, mulai, status
        ) VALUES ('ten-1', ?, 'acc-own', 'BBBB', 'plot-1', 'acc-wrk', 'Pak Budi', 'bagi_hasil', 'lewat_penggarap', '2026-01-01', 'aktif')
        ''',
        [now],
      );
      // 1/3 owner share (3333 bp -> exact 1/3 per R4)
      await db.execute(
        '''
        INSERT INTO aturan_bagi (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, bagian_pemilik_bp, berlaku_dari,
          disetujui_pemilik_pada, disetujui_penggarap_pada, cara_setuju_penggarap
        ) VALUES ('rule-1', ?, 'acc-own', 'BBBB', 'plot-1', 'ten-1', 3333, '2026-01-01', ?, ?, 'aplikasi')
        ''',
        [now, now, now],
      );
    });

    tearDown(() async {
      await db.close();
      await tempDir.delete(recursive: true);
    });

    test('fillPendingPrices finalizes linked nota_lahan and writes bagian_pemilik', () async {
      final now = clock.nowIsoUtc();
      await db.execute(
        '''
        INSERT INTO nota (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, sesi_id, anggota_id, nomor, status,
          total_netto_gram, penyesuaian, nota_akar_id
        ) VALUES ('n-pend', ?, 'acc-col', 'AAAA', 'biz-1', 'ses-1', 'mem-1', '', 'draf', 100000, 0, 'n-pend')
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO timbangan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, nota_id, urutan, kualitas_id,
          bruto_gram, tara_gram, jumlah_karung, potongan_gram, netto_gram, harga_per_kg, nilai
        ) VALUES ('t-pend', ?, 'acc-col', 'AAAA', 'biz-1', 'n-pend', 1, 'qual-1', 100000, 0, 2, 0, 100000, NULL, NULL)
        ''',
        [now],
      );

      final repo = ReceiptRepository(
        db: db,
        clock: clock,
        idGenerator: _SeqId(),
      );
      final lockedPending = await repo.lockReceiptWithPlots(
        receiptId: 'n-pend',
        actorAccountId: 'acc-col',
        deviceCode: 'AAAA',
        plotAllocations: const [
          PlotAllocationInput(
            plotId: 'plot-1',
            tenancyId: 'ten-1',
            plotName: 'Kebun Utara',
            commodity: PlotCommodity.rubber,
            ownerShareBp: 3333,
            nettoGram: 100000,
          ),
        ],
      );
      expect(lockedPending.status.dbValue, 'harga_menyusul');

      await repo.fillPendingPrices(
        businessId: 'biz-1',
        receiptIds: const ['n-pend'],
        pricePerKgByQualityId: const {'qual-1': 13300},
        actorAccountId: 'acc-col',
        deviceCode: 'AAAA',
      );

      final nlRow = await db.get(
        'SELECT nilai, bagian_pemilik, bagian_penggarap, harga_per_kg FROM nota_lahan WHERE nota_id = ?',
        ['n-pend'],
      );
      // 100 kg * 13300 = 1.330.000; 1/3 share = roundHalfUp(1330000, 3) = 443.333
      expect(nlRow['nilai'], 1330000);
      expect(nlRow['harga_per_kg'], 13300);
      expect(nlRow['bagian_pemilik'], roundHalfUp(1330000, 3));
      expect(nlRow['bagian_penggarap'], 1330000 - roundHalfUp(1330000, 3));

      final ledgerSum = await db.get(
        "SELECT COALESCE(SUM(efek_bagian), 0) AS bal FROM buku_kas WHERE buku = 'penggarap_pemilik' AND garapan_id = 'ten-1'",
      );
      expect(ledgerSum['bal'], roundHalfUp(1330000, 3));
    });

    test('UC-13-T4 & bulk correction: updates nota_lahan, reverses old bagian_pemilik, copies potongan_timbangan.cara', () async {
      final now = clock.nowIsoUtc();
      await db.execute(
        '''
        INSERT INTO nota (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, sesi_id, anggota_id, nomor, status,
          total_netto_gram, penyesuaian, total_nilai, nota_akar_id
        ) VALUES ('n-1', ?, 'acc-col', 'AAAA', 'biz-1', 'ses-1', 'mem-1', '', 'draf', 100000, 0, 1330000, 'n-1')
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO timbangan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, nota_id, urutan, kualitas_id,
          bruto_gram, tara_gram, jumlah_karung, potongan_gram, netto_gram, harga_per_kg, nilai
        ) VALUES ('t-1', ?, 'acc-col', 'AAAA', 'biz-1', 'n-1', 1, 'qual-1', 105000, 0, 2, 5000, 100000, 13300, 1330000)
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO potongan_timbangan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, timbangan_id, nama, cara, nilai, hasil_gram, alasan_diubah
        ) VALUES ('pt-1', ?, 'acc-col', 'AAAA', 'biz-1', 't-1', 'Potongan air', 'persen', 500, 5000, NULL)
        ''',
        [now],
      );

      final repo = ReceiptRepository(
        db: db,
        clock: clock,
        idGenerator: _SeqId(),
      );
      await repo.lockReceiptWithPlots(
        receiptId: 'n-1',
        actorAccountId: 'acc-col',
        deviceCode: 'AAAA',
        plotAllocations: const [
          PlotAllocationInput(
            plotId: 'plot-1',
            tenancyId: 'ten-1',
            plotName: 'Kebun Utara',
            commodity: PlotCommodity.rubber,
            ownerShareBp: 3333,
            nettoGram: 100000,
          ),
        ],
      );

      // Bulk correct price from 13.300 -> 13.000 (total 1.300.000, 1/3 owner share = 433.333)
      final comps = await repo.correctMultipleReceipts(
        businessId: 'biz-1',
        receiptIds: const ['n-1'],
        reason: 'Harga salah ketik',
        newPricePerKg: 13000,
        actorAccountId: 'acc-col',
        deviceCode: 'AAAA',
      );
      expect(comps.length, 1);
      final newReceiptId = comps.first.newReceipt.id;

      // Old nota_lahan is cancelled; new nota_lahan is active with 1.300.000
      final oldNl = await db.get(
        'SELECT dibatalkan_pada FROM nota_lahan WHERE nota_id = ?',
        ['n-1'],
      );
      expect(oldNl['dibatalkan_pada'], isNotNull);

      final newNl = await db.get(
        'SELECT nilai, bagian_pemilik, dibatalkan_pada FROM nota_lahan WHERE nota_id = ?',
        [newReceiptId],
      );
      expect(newNl['dibatalkan_pada'], isNull);
      expect(newNl['nilai'], 1300000);
      expect(newNl['bagian_pemilik'], roundHalfUp(1300000, 3));

      // Owner share balance in buku_kas equals ONLY new receipt's owner share!
      final balRow = await db.get(
        "SELECT COALESCE(SUM(efek_bagian), 0) AS bal FROM buku_kas WHERE buku = 'penggarap_pemilik' AND garapan_id = 'ten-1'",
      );
      expect(balRow['bal'], roundHalfUp(1300000, 3));

      // Copied potongan_timbangan row exists with `cara = 'persen'`
      final newDeds = await db.getAll(
        '''
        SELECT pt.nama, pt.cara, pt.nilai, pt.hasil_gram
        FROM potongan_timbangan pt
        JOIN timbangan tm ON tm.id = pt.timbangan_id
        WHERE tm.nota_id = ?
        ''',
        [newReceiptId],
      );
      expect(newDeds.length, 1);
      expect(newDeds.first['cara'], 'persen');
      expect(newDeds.first['hasil_gram'], 5000);
    });
  });

  group('ENH-07: Router fallback & ID routes', () {
    testWidgets('unknown route renders friendly fallback instead of crashing', (tester) async {
      final router = createRouter();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            routerConfig: router,
            locale: const Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pumpAndSettle();

      router.go('/rute-tidak-dikenal');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('route_fallback_screen')), findsOneWidget);
      expect(find.text('Halaman tidak ditemukan'), findsOneWidget);
    });
  });

  group('ENH-13, ENH-14, ENH-16, ENH-22, ENH-23 static & schema guards', () {
    test('ENH-13: no direct DateTime.now() calls outside lib/core/time/', () {
      final libDir = Directory('lib');
      final violations = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        if (normalized.contains('lib/core/time/')) continue;
        final content = entity.readAsStringSync();
        if (content.contains('DateTime.now(')) {
          violations.add(normalized);
        }
      }
      expect(violations, isEmpty, reason: 'Found DateTime.now() in: $violations');
    });

    test('ENH-16: buku_kas schema includes performance indexes', () {
      final bukuKas = appSchema.tables.singleWhere((t) => t.name == 'buku_kas');
      final indexNames = bukuKas.indexes.map((i) => i.name).toSet();
      expect(
        indexNames,
        containsAll([
          'buku_kas_membalik_id',
          'buku_kas_nota_lahan_id',
          'buku_kas_kelompok_bayar_id',
          'buku_kas_kasbon_id',
          'buku_kas_setoran_id',
        ]),
      );
    });

    test('ENH-22 & ENH-23: Edge Function guards and PowerSync mulai boundary', () {
      final cekKasbon = File('supabase/functions/cek-kasbon/index.ts').readAsStringSync();
      expect(cekKasbon, contains('log_kabar_harian'));

      for (final path in [
        'supabase/functions/cek-berhenti/index.ts',
        'supabase/functions/kabar-jadwal-kebun/index.ts',
        'supabase/functions/tutup-poin-bulanan/index.ts',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src, contains('ALLOW_TEST_OVERRIDES'), reason: path);
      }

      final syncRules = File('powersync/sync-rules.yaml').readAsStringSync();
      // The tenancy period is applied by the server column `garapan_boleh`;
      // `supabase/tests/uji_02_batas_data.sql` checks the rows it lets through.
      for (final table in ['panen_nota', 'setoran_nota', 'kegiatan_kebun']) {
        expect(
          syncRules,
          contains('bucket.garapan_id IN $table.garapan_boleh'),
        );
      }
    });

    test('ENH-04 & ENH-22: Edge Functions avoid PostgREST embedded joins and invalid calendar statuses', () {
      for (final path in [
        'supabase/functions/baca-nota/index.ts',
        'supabase/functions/cek-berhenti/index.ts',
        'supabase/functions/cek-harian/index.ts',
        'supabase/functions/kabar-jadwal-kebun/index.ts',
        'supabase/functions/tutup-poin-bulanan/index.ts',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src, isNot(contains('!inner')), reason: path);
        expect(src, isNot(contains('anggota:anggota_id')), reason: path);
        expect(src, isNot(contains('kualitas:kualitas_id')), reason: path);
      }

      final jadwalFn = File('supabase/functions/kabar-jadwal-kebun/index.ts')
          .readAsStringSync();
      expect(jadwalFn, contains("status: 'rencana'"));
      expect(jadwalFn, isNot(contains("'belum_disetujui'")));
      expect(jadwalFn, isNot(contains("'terlambat'")));
    });

    test('ENH-05: no fake /local/ photo paths remain in lib/', () {
      final libDir = Directory('lib');
      final violations = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final content = entity.readAsStringSync();
        if (content.contains("'/local/")) {
          violations.add(entity.path);
        }
      }
      expect(violations, isEmpty, reason: 'Found fake /local/ path in: $violations');
    });

    test('ENH-06: sanitizeLockScreenText strips Rupiah amounts & saveDevicePushToken stores token_kabar', () async {
      expect(
        sanitizeLockScreenText('Pembayaran Rp 1.330.000 berhasil dicatat'),
        isNot(contains('1.330.000')),
      );
      expect(
        sanitizeLockScreenText('Tagihan Rp50000 jatuh tempo'),
        isNot(contains('50000')),
      );

      final tempDir = await Directory.systemTemp.createTemp('bt_fcm_');
      final db = await openLocalDatabase(path: '${tempDir.path}/fcm.db');
      addTearDown(() async {
        await db.close();
        await tempDir.delete(recursive: true);
      });

      final now = clock.nowIsoUtc();
      await db.execute(
        '''
        INSERT INTO perangkat (id, dibuat_pada, dibuat_oleh, kode_hp, akun_id, nama_hp)
        VALUES ('dev-1', ?, 'acc-1', 'AAAA', 'acc-1', 'HP Lapangan')
        ''',
        [now],
      );
      await saveDevicePushToken(db, deviceId: 'dev-1', token: 'fcm-token-xyz');
      final row = await db.get('SELECT token_kabar FROM perangkat WHERE id = ?', ['dev-1']);
      expect(row['token_kabar'], 'fcm-token-xyz');
    });

    test('ENH-10: resolveOverpaidReceipt reverses excess potong_utang cleanly', () async {
      final tempDir = await Directory.systemTemp.createTemp('bt_overpay_');
      final db = await openLocalDatabase(path: '${tempDir.path}/overpay.db');
      addTearDown(() async {
        await db.close();
        await tempDir.delete(recursive: true);
      });

      final now = clock.nowIsoUtc();
      await db.execute(
        '''
        INSERT INTO anggota (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, nama, status_undangan, keadaan_utang, aktif
        ) VALUES ('m-1', ?, 'acc-1', 'AAAA', 'biz-1', 'Pak Budi', 'aktif', 'normal', 1)
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO nota (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, sesi_id, anggota_id, nomor, status,
          total_netto_gram, penyesuaian, total_nilai, nota_akar_id, dikunci_pada
        ) VALUES ('n-1', ?, 'acc-1', 'AAAA', 'biz-1', 's-1', 'm-1', 'AAAA-0001', 'terkunci', 50000, 0, 500000, 'n-1', ?)
        ''',
        [now, now],
      );

      const ledger = CashLedger();
      await db.writeTransaction((tx) async {
        // Member owes Rp 700.000
        await ledger.writeEntry(
          tx,
          id: 'bk-debt',
          createdAt: now,
          createdBy: 'acc-1',
          deviceCode: 'AAAA',
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.newDebt,
          amount: 700000,
          source: LedgerSource.cash,
          businessId: 'biz-1',
          memberId: 'm-1',
        );
        // Receipt value Rp 500.000 (after downward correction from 600.000)
        await ledger.writeEntry(
          tx,
          id: 'bk-val',
          createdAt: now,
          createdBy: 'acc-1',
          deviceCode: 'AAAA',
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.harvestValue,
          amount: 500000,
          source: LedgerSource.nonCash,
          businessId: 'biz-1',
          memberId: 'm-1',
          rootReceiptId: 'n-1',
        );
        // Existing potong_utang of Rp 600.000 -> overpaid by Rp 100.000!
        await ledger.writeEntry(
          tx,
          id: 'bk-cut',
          createdAt: now,
          createdBy: 'acc-1',
          deviceCode: 'AAAA',
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.debtDeduction,
          amount: 600000,
          source: LedgerSource.nonCash,
          businessId: 'biz-1',
          memberId: 'm-1',
          rootReceiptId: 'n-1',
        );
      });

      final payRepo = PaymentRepository(
        db: db,
        clock: clock,
        idGenerator: _SeqId(),
      );
      await payRepo.resolveOverpaidReceipt(
        businessId: 'biz-1',
        receiptId: 'n-1',
        action: OverpaymentAction.deposit,
        actorAccountId: 'acc-1',
        deviceCode: 'AAAA',
      );

      final summary = await payRepo.getReceiptPaymentSummary('n-1');
      expect(summary!.remainingBillRupiah, 0);
      // Debt was 700k - 600k = 100k, restored by 100k -> 200k!
      final debtBal = await payRepo.getMemberDebtBalance(
        businessId: 'biz-1',
        memberId: 'm-1',
      );
      expect(debtBal, 200000);
    });

    test('ENH-20: device allowlist hardening migration requires active registered x-kode-hp', () {
      final sql = File(
        'supabase/migrations/20261230000023_device_allowlist_hardening.sql',
      ).readAsStringSync();
      expect(sql, contains('p.dikeluarkan_pada IS NULL'));
      expect(sql, contains('length(trim(p_kode_hp)) > 0'));
      expect(sql, contains('perangkat_pemanggil_aktif'));
    });
  });
}
