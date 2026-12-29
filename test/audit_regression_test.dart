import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/photo/photo_queue.dart';
import 'package:bukutimbang/core/sync/rejected_upload_repository.dart';
import 'package:bukutimbang/core/sync/server_health.dart';
import 'package:bukutimbang/core/sync/sync_connector.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_reports/data/collector_report_repository.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/export/domain/excel_report_exporter.dart';
import 'package:bukutimbang/features/export/domain/report_export_models.dart';
import 'package:bukutimbang/features/factory_sales/data/factory_sales_repository.dart';
import 'package:bukutimbang/features/factory_sales/domain/profit_calculator.dart';
import 'package:bukutimbang/features/kasbon/data/kasbon_repository.dart';
import 'package:bukutimbang/features/kasbon/domain/kasbon_models.dart';
import 'package:bukutimbang/features/owner_reports/data/owner_report_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';

class _SeqIdGenerator implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'audit-id-${++_n}';
}

class _StubTransport implements SyncTransport {
  final SyncUploadResponse response;
  _StubTransport(this.response);

  @override
  Future<PowerSyncCredentials?> fetchCredentials() async => null;

  @override
  Future<SyncUploadResponse> upsertRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  }) async => response;

  @override
  Future<SyncUploadResponse> patchRow({
    required String table,
    required String id,
    required Map<String, dynamic> data,
  }) async => response;

  @override
  Future<SyncUploadResponse> deleteRow({
    required String table,
    required String id,
  }) async => response;
}

class _StubCompressor implements PhotoCompressor {
  @override
  Future<Uint8List> compress(
    Uint8List inputBytes, {
    required bool aggressiveShrink,
  }) async => inputBytes;
}

class _StubUploader implements PhotoUploader {
  @override
  Future<void> upload({
    required String localPath,
    required String serverPath,
  }) async {}
}

void main() {
  final clock = FixedClock(DateTime.utc(2026, 6, 15, 8, 0));

  test('parseKgToGram parses 0.500 / 0.250 / 0.050 as decimals, not thousands', () {
    expect(parseKgToGram('0.500'), 500);
    expect(parseKgToGram('0.250'), 250);
    expect(parseKgToGram('0.050'), 50);
    expect(parseKgToGram('0.005'), 5);
    expect(parseKgToGram('1.250'), 1250000);
    expect(parseKgToGram('12.500'), 12500000);
  });

  test('ExcelReportExporter strips illegal XML 1.0 control characters', () async {
    const exporter = ExcelReportExporter();
    final bytes = await exporter.export(
      const ReportExportDocument(
        fileBaseName: 'rekap_juni',
        title: 'UD\x00 Maju\x0B Jaya\x1F',
        periodLabel: 'Juni 2026',
        generatedDateYmd: '2026-06-15',
        unverifiedReportCount: 0,
        summaryMetrics: [
          ExportSummaryMetric(label: 'Total', rupiahValue: 2000000),
        ],
        rows: [
          ExportDetailRow(
            dateYmd: '2026-06-15',
            partyOrCategory: 'Pak\x07 Budi',
            description: 'Setoran',
            nettoGram: 100000,
            amountRupiah: 2000000,
            statusLabel: 'Terkunci',
            photoNote: '-',
          ),
        ],
      ),
    );
    expect(bytes, isNotEmpty);
    // Extract and inflate every ZIP entry in the .xlsx archive and verify XML.
    final entries = _unzipEntries(bytes);
    final sheet1 = utf8.decode(entries['xl/worksheets/sheet1.xml']!);
    final sheet2 = utf8.decode(entries['xl/worksheets/sheet2.xml']!);
    expect(sheet1, contains('UD Maju Jaya'));
    expect(sheet2, contains('Pak Budi'));
    for (final xml in [sheet1, sheet2]) {
      expect(xml, isNot(contains('\x00')));
      expect(xml, isNot(contains('\x0B')));
      expect(xml, isNot(contains('\x1F')));
      expect(xml, isNot(contains('\x07')));
    }
  });

  group('SQLite & Repository regressions', () {
    late PowerSyncDatabase db;
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bt_audit_');
      db = await openLocalDatabase(path: '${tempDir.path}/audit.db');
    });

    tearDown(() async {
      await db.close();
      await tempDir.delete(recursive: true);
    });

    test('CashLedger.writeReversal blocks double-reversal and reversal-of-reversal', () async {
      const ledger = CashLedger();
      await db.writeTransaction((tx) async {
        await ledger.writeEntry(
          tx,
          id: 'bk-1',
          createdAt: clock.nowIsoUtc(),
          createdBy: 'acc-1',
          deviceCode: 'AAAA',
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.deposit,
          amount: 50000,
          source: LedgerSource.cash,
          businessId: 'biz-1',
          memberId: 'mem-1',
        );
        await ledger.writeReversal(
          tx,
          id: 'bk-rev-1',
          createdAt: clock.nowIsoUtc(),
          createdBy: 'acc-1',
          deviceCode: 'AAAA',
          reversesId: 'bk-1',
        );
      });

      await expectLater(
        db.writeTransaction((tx) async {
          await ledger.writeReversal(
            tx,
            id: 'bk-rev-2',
            createdAt: clock.nowIsoUtc(),
            createdBy: 'acc-1',
            deviceCode: 'AAAA',
            reversesId: 'bk-1',
          );
        }),
        throwsStateError,
      );

      await expectLater(
        db.writeTransaction((tx) async {
          await ledger.writeReversal(
            tx,
            id: 'bk-rev-3',
            createdAt: clock.nowIsoUtc(),
            createdBy: 'acc-1',
            deviceCode: 'AAAA',
            reversesId: 'bk-rev-1',
          );
        }),
        throwsStateError,
      );
    });

    test('CollectorReportRepository.listSessions queries tempat table without crashing', () async {
      final now = clock.nowIsoUtc();
      await db.execute(
        '''
        INSERT INTO tempat (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nama, aktif)
        VALUES ('t-1', ?, 'acc-1', 'AAAA', 'biz-1', 'Gudang Utama', 1)
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO sesi_timbang (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, tanggal, tempat_id)
        VALUES ('s-1', ?, 'acc-1', 'AAAA', 'biz-1', '2026-06-15', 't-1')
        ''',
        [now],
      );

      final repo = CollectorReportRepository(db);
      final sessions = await repo.listSessions('biz-1');
      expect(sessions, hasLength(1));
      expect(sessions.first.locationName, 'Gudang Utama');
    });

    test('DebtRepository.getDepositBalance subtracts pembalik reversals of titipan', () async {
      const ledger = CashLedger();
      final debtRepo = DebtRepository(
        db: db,
        idGenerator: _SeqIdGenerator(),
        clock: clock,
      );
      await db.writeTransaction((tx) async {
        await ledger.writeEntry(
          tx,
          id: 'dep-1',
          createdAt: clock.nowIsoUtc(),
          createdBy: 'acc-1',
          deviceCode: 'AAAA',
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.deposit,
          amount: 100000,
          source: LedgerSource.cash,
          businessId: 'biz-1',
          memberId: 'mem-1',
        );
      });
      expect(
        await debtRepo.getDepositBalance(businessId: 'biz-1', memberId: 'mem-1'),
        100000,
      );

      await db.writeTransaction((tx) async {
        await ledger.writeReversal(
          tx,
          id: 'dep-rev-1',
          createdAt: clock.nowIsoUtc(),
          createdBy: 'acc-1',
          deviceCode: 'AAAA',
          reversesId: 'dep-1',
        );
      });
      expect(
        await debtRepo.getDepositBalance(businessId: 'biz-1', memberId: 'mem-1'),
        0,
      );
    });

    test('KasbonRepository populates path_server so PhotoQueueService does not crash', () async {
      final kasbonRepo = KasbonRepository(
        db: db,
        idGenerator: _SeqIdGenerator(),
        clock: clock,
      );
      await kasbonRepo.addAgreementPhoto(
        kasbonId: 'k-1',
        plotId: 'p-1',
        tenancyId: 'g-1',
        photoPath: '/tmp/agreement.jpg',
        origin: PhotoOrigin.camera,
        actorAccountId: 'acc-1',
        deviceCode: 'AAAA',
      );
      final photoQueue = PhotoQueueService(
        db: db,
        compressor: _StubCompressor(),
        uploader: _StubUploader(),
        clock: clock,
        idGenerator: _SeqIdGenerator(),
        resolvePhotoDirectory: () async => tempDir.path,
        currentAccountId: () => 'acc-1',
        currentDeviceCode: () => 'AAAA',
      );
      final pending = await photoQueue.listPending();
      expect(pending, hasLength(1));
      expect(pending.first.serverPath, isNotEmpty);
      expect(pending.first.localPath, '/tmp/agreement.jpg');
    });

    test('BusinessRepository.getPrimaryBusiness resolves employer business for petugas', () async {
      final bizRepo = BusinessRepository(
        db: db,
        idGenerator: _SeqIdGenerator(),
        clock: clock,
      );
      final biz = await bizRepo.createBusinessWithDefaults(
        ownerAccountId: 'owner-1',
        deviceCode: 'AAAA',
        businessName: 'UD Karet',
        commodity: Commodity.rubber,
        firstLocationName: 'Gudang 1',
      );
      await db.execute(
        '''
        INSERT INTO peran_pengguna (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, akun_id, peran)
        VALUES ('role-1', ?, 'owner-1', 'AAAA', ?, 'staff-1', 'petugas')
        ''',
        [clock.nowIsoUtc(), biz.id],
      );

      final staffBiz = await bizRepo.getPrimaryBusiness('staff-1');
      expect(staffBiz, isNotNull);
      expect(staffBiz!.id, biz.id);
      expect(staffBiz.name, 'UD Karet');
    });

    test('OwnerReportRepository counts status=diterima remittances in R10', () async {
      final now = clock.nowIsoUtc();
      await db.execute(
        '''
        INSERT INTO lahan (id, dibuat_pada, dibuat_oleh, kode_hp, pemilik_akun_id, nama, komoditas, luas_m2, status)
        VALUES ('plot-1', ?, 'owner-1', 'AAAA', 'owner-1', 'Kebun Utara', 'karet', 10000, 'aktif')
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO setoran (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id, jumlah, untuk_pinjaman, cara, status, dikonfirmasi_pada)
        VALUES ('set-1', ?, 'worker-1', 'BBBB', 'plot-1', 'gar-1', 500000, 100000, 'transfer', 'diterima', ?)
        ''',
        [now, now],
      );

      final repo = OwnerReportRepository(db: db);
      final report = await repo.loadAnnualReport(
        ownerAccountId: 'owner-1',
        year: 2026,
      );
      // 500_000 total - 100_000 for loan = 400_000 confirmed share remittance
      expect(report.totalCashInHandRupiah, 400000);
    });

    test('FactorySalesRepository rejects duplicate sessionId picks', () async {
      final now = clock.nowIsoUtc();
      await db.execute(
        '''
        INSERT INTO sesi_timbang (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, tanggal)
        VALUES ('s-1', ?, 'acc-1', 'AAAA', 'biz-1', '2026-06-15')
        ''',
        [now],
      );
      await db.execute(
        '''
        INSERT INTO nota (
          id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, sesi_id, anggota_id,
          nomor, status, total_netto_gram, penyesuaian, total_nilai, nota_akar_id, dikunci_pada
        ) VALUES ('n-1', ?, 'acc-1', 'AAAA', 'biz-1', 's-1', 'm-1', 'AAAA-0001', 'terkunci', 100000, 0, 1500000, 'n-1', ?)
        ''',
        [now, now],
      );

      final repo = FactorySalesRepository(
        db: db,
        clock: clock,
        idGenerator: _SeqIdGenerator(),
      );
      await expectLater(
        repo.recordSale(
          businessId: 'biz-1',
          factoryName: 'Pabrik A',
          dateYmd: '2026-06-15',
          factoryAcceptedGram: 120000,
          salePricePerKg: 18000,
          sessionPicks: const [
            SessionSalePick(sessionId: 's-1', gramToSell: 60000),
            SessionSalePick(sessionId: 's-1', gramToSell: 60000),
          ],
          actorAccountId: 'acc-1',
          deviceCode: 'AAAA',
        ),
        throwsArgumentError,
      );
    });

    test('BukuTimbangConnector treats HTTP 401/408/429 as transient retryable failures', () async {
      const rejectedRepo = RejectedUploadRepository();
      for (final code in [401, 408, 429]) {
        final connector = BukuTimbangConnector(
          transport: _StubTransport(
            SyncUploadClientRejected(statusCode: code, reason: 'Transient $code'),
          ),
          rejectedRepo: rejectedRepo,
          healthTracker: ServerHealthTracker(),
          clock: clock,
          idGenerator: _SeqIdGenerator(),
          currentAccountId: () => 'acc-1',
          currentDeviceCode: () => 'AAAA',
        );
        final tx = CrudTransaction(
          crud: [
            CrudEntry(1, UpdateType.put, 'nota', 'n-1', null, const {'status': 'draf'}),
          ],
          complete: ({String? writeCheckpoint}) async {},
          transactionId: 1,
        );
        await expectLater(
          connector.uploadTransaction(db, tx),
          throwsA(isA<TransientSyncException>()),
        );
      }
      expect(await rejectedRepo.countOpen(db), 0);
    });
  });

  group('Backend & Web security regressions', () {
    test('web_nota/nota.html avoids innerHTML interpolation of untrusted potText', () {
      final html = File('web_nota/nota.html').readAsStringSync();
      expect(html, isNot(contains(r'${potText}')));
      expect(html, contains('potDiv.textContent = potText'));
    });

    test('All 7 internal/cron Edge Functions enforce requireServiceAuth', () {
      const internalFunctions = [
        'supabase/functions/tutup-poin-bulanan/index.ts',
        'supabase/functions/kabar-bayar-anggota/index.ts',
        'supabase/functions/kirim-kabar/index.ts',
        'supabase/functions/cek-berhenti/index.ts',
        'supabase/functions/kabar-jadwal-kebun/index.ts',
        'supabase/functions/cek-harian/index.ts',
        'supabase/functions/cek-kasbon/index.ts',
      ];
      for (final path in internalFunctions) {
        final src = File(path).readAsStringSync();
        expect(src, contains('requireServiceAuth(req)'), reason: path);
      }
    });

    test('halaman-pemilik uses atomic setoran update and excludes duplicate nota_lahan', () {
      final src = File('supabase/functions/halaman-pemilik/index.ts').readAsStringSync();
      expect(src, contains('.select("id")\n      .maybeSingle()'));
      expect(src, contains('.is("ganda_dari_id", null)'));
      expect(src, contains('row.jenis === "pembalik"'));
    });

    test('Security hardening migration closes timbangan.nota_id bypass and adds missing RLS', () {
      final sql = File(
        'supabase/migrations/20261229000022_security_and_integrity_fixes.sql',
      ).readAsStringSync();
      expect(sql, contains('OLD.nota_id IS DISTINCT FROM NEW.nota_id'));
      expect(sql, contains('trg_jaga_persetujuan_aturan_bagi'));
      expect(sql, contains('trg_jaga_persetujuan_penyelesaian'));
      expect(sql, contains('buku_kas_garden_select'));
      expect(sql, contains('setoran_select_owner_or_worker'));
      expect(sql, contains('ux_buku_kas_setoran_jenis'));
    });
  });
}

Map<String, List<int>> _unzipEntries(Uint8List zip) {
  final bd = ByteData.sublistView(zip);
  final out = <String, List<int>>{};
  var offset = 0;
  while (offset + 30 <= zip.length && bd.getUint32(offset, Endian.little) == 0x04034b50) {
    final method = bd.getUint16(offset + 8, Endian.little);
    final compSize = bd.getUint32(offset + 18, Endian.little);
    final nameLen = bd.getUint16(offset + 26, Endian.little);
    final extraLen = bd.getUint16(offset + 28, Endian.little);
    final nameStart = offset + 30;
    final name = utf8.decode(zip.sublist(nameStart, nameStart + nameLen));
    final dataStart = nameStart + nameLen + extraLen;
    final dataEnd = dataStart + compSize;
    final raw = zip.sublist(dataStart, dataEnd);
    out[name] = method == 8 ? ZLibCodec(raw: true).decode(raw) : raw;
    offset = dataEnd;
  }
  return out;
}
