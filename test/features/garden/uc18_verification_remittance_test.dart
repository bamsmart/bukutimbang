import 'dart:io';
import 'dart:math';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/garden/domain/auto_checks.dart';
import 'package:bukutimbang/features/garden/domain/proof_status.dart';
import 'package:bukutimbang/features/garden/ui/inspect_report_screen.dart';
import 'package:bukutimbang/features/oversight/data/oversight_repository.dart';
import 'package:bukutimbang/features/oversight/domain/oversight_models.dart';
import 'package:bukutimbang/features/oversight/ui/oversight_summary_screen.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/remittances/data/remittance_repository.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:bukutimbang/features/remittances/ui/send_remittance_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _SeqId implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'u18-${++_n}';
}

class _FixedClock implements Clock {
  String _iso;
  _FixedClock(this._iso);
  void setIso(String iso) => _iso = iso;
  @override
  DateTime nowUtc() => DateTime.parse(_iso).toUtc();
  @override
  String nowIsoUtc() => _iso;
}

Future<({PowerSyncDatabase db, Directory tempDir})> _openTempDb() async {
  final dir = await Directory.systemTemp.createTemp('bt_uc18_');
  final db = await openLocalDatabase(path: p.join(dir.path, 'test.db'));
  return (db: db, tempDir: dir);
}

Future<void> _seedPlotAndReceipt(
  PowerSyncDatabase db, {
  required String plotId,
  required String ownerId,
  required String tenancyId,
  required String workerId,
  required String plotReceiptId,
  String plotName = 'Kebun Simpang',
  String dateYmd = '2026-06-01',
  String collectorName = 'Pak Jaya',
  int nettoGram = 95000,
  int valueRupiah = 1330000,
  int ownerShareRupiah = 665000,
  String sourceLabel = 'dicatat_sendiri',
  String? photoPath = '/tmp/nota.jpg',
  String createdAt = '2026-06-01T10:00:00Z',
}) async {
  await db.execute(
    '''
    INSERT OR IGNORE INTO lahan (
      id, dibuat_pada, dibuat_oleh, kode_hp,
      pemilik_akun_id, nama, komoditas, luas_m2,
      sudah_menghasilkan, batas_hari_kosong, batas_hari_setor, status
    ) VALUES (?, ?, ?, 'hp-1', ?, ?, 'karet', 20000, 1, 14, 3, 'aktif')
    ''',
    [plotId, createdAt, ownerId, ownerId, plotName],
  );
  await db.execute(
    '''
    INSERT OR IGNORE INTO garapan (
      id, dibuat_pada, dibuat_oleh, kode_hp,
      lahan_id, penggarap_akun_id, nama_penggarap,
      luas_m2, cara_upah, cara_bayar, batas_kasbon, mulai, status
    ) VALUES (?, ?, ?, 'hp-1', ?, ?, 'Budi', 20000, 'bagi_hasil', 'lewat_penggarap', 0, '2026-01-01', 'aktif')
    ''',
    [tenancyId, createdAt, ownerId, plotId, workerId],
  );
  await db.execute(
    '''
    INSERT INTO nota_lahan (
      id, dibuat_pada, dibuat_oleh, kode_hp,
      lahan_id, garapan_id, tanggal, nama_pengepul,
      bruto_gram, potongan_gram, netto_gram, kg_perkiraan,
      harga_per_kg, penyesuaian, nilai, bagian_pemilik, bagian_penggarap,
      label_sumber, pihak_sama, dihubungkan_susulan, foto_path
    ) VALUES (?, ?, ?, 'hp-1', ?, ?, ?, ?, ?, 0, ?, 0, 14000, 0, ?, ?, ?, ?, 0, 0, ?)
    ''',
    [
      plotReceiptId,
      createdAt,
      workerId,
      plotId,
      tenancyId,
      dateYmd,
      collectorName,
      nettoGram,
      nettoGram,
      valueRupiah,
      ownerShareRupiah,
      valueRupiah - ownerShareRupiah,
      sourceLabel,
      photoPath,
    ],
  );
  await const CashLedger().writeEntry(
    db,
    id: 'bk-share-$plotReceiptId',
    createdAt: createdAt,
    createdBy: workerId,
    deviceCode: 'hp-1',
    book: LedgerBook.workerOwner,
    type: LedgerEntryType.ownerShare,
    amount: ownerShareRupiah,
    source: LedgerSource.nonCash,
    plotId: plotId,
    tenancyId: tenancyId,
    plotReceiptId: plotReceiptId,
  );
}

Widget _wrapUi(Widget child, {Clock? clock}) {
  return ProviderScope(
    overrides: [
      if (clock != null) clockProvider.overrideWithValue(clock),
    ],
    child: MaterialApp(
      locale: const Locale('id'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  group('UC-18-T1: R13 ProofStatus calculation (K1, K2, K3, K13)', () {
    test('precedence order: needsInspection > pricePending > verified > sufficientProof', () {
      // No photo & not from collector -> Perlu diperiksa even if price pending
      final noPhoto = calculateProofStatus(
        sourceLabel: 'dicatat_sendiri',
        photoPath: null,
        checks: const [],
        valueRupiah: null,
        ownerShareRupiah: null,
        confirmedRemittedForReceiptRupiah: 0,
      );
      expect(noPhoto.status, ProofStatus.needsInspection);

      // Open check overrides verified
      final openCheck = calculateProofStatus(
        sourceLabel: 'dari_pengepul',
        photoPath: null,
        checks: const [InspectionFlagInput(type: 'harga_janggal')],
        valueRupiah: 1330000,
        ownerShareRupiah: 665000,
        confirmedRemittedForReceiptRupiah: 665000,
      );
      expect(openCheck.status, ProofStatus.needsInspection);

      // Rejected explanation keeps check open (UC-18-T11)
      final rejectedExp = calculateProofStatus(
        sourceLabel: 'dicatat_sendiri',
        photoPath: '/tmp/a.jpg',
        checks: const [
          InspectionFlagInput(
            type: 'harga_janggal',
            explainedAt: '2026-06-02T00:00:00Z',
            explanationRejectedAt: '2026-06-03T00:00:00Z',
          ),
        ],
        valueRupiah: 1330000,
        ownerShareRupiah: 665000,
        confirmedRemittedForReceiptRupiah: 665000,
      );
      expect(rejectedExp.status, ProofStatus.needsInspection);

      // Price pending when photo exists and no open checks
      final pendingPrice = calculateProofStatus(
        sourceLabel: 'dicatat_sendiri',
        photoPath: '/tmp/a.jpg',
        checks: const [],
        valueRupiah: null,
        ownerShareRupiah: null,
        confirmedRemittedForReceiptRupiah: 0,
      );
      expect(pendingPrice.status, ProofStatus.pricePending);

      // K1: photo exists, no open checks, money unconfirmed -> Cukup bukti
      final k1 = calculateProofStatus(
        sourceLabel: 'dicatat_sendiri',
        photoPath: '/tmp/a.jpg',
        checks: const [],
        valueRupiah: 1330000,
        ownerShareRupiah: 665000,
        confirmedRemittedForReceiptRupiah: 0,
      );
      expect(k1.status, ProofStatus.sufficientProof);
      expect(k1.remainingOwnerShareRupiah, 665000);

      // K2: share 665k and 665k confirmed -> Terverifikasi
      final k2 = calculateProofStatus(
        sourceLabel: 'dicatat_sendiri',
        photoPath: '/tmp/a.jpg',
        checks: const [],
        valueRupiah: 1330000,
        ownerShareRupiah: 665000,
        confirmedRemittedForReceiptRupiah: 665000,
      );
      expect(k2.status, ProofStatus.verified);
      expect(k2.remainingOwnerShareRupiah, 0);

      // K3: share 665k, 400k confirmed -> Cukup bukti + remaining 265k
      final k3 = calculateProofStatus(
        sourceLabel: 'dicatat_sendiri',
        photoPath: '/tmp/a.jpg',
        checks: const [],
        valueRupiah: 1330000,
        ownerShareRupiah: 665000,
        confirmedRemittedForReceiptRupiah: 400000,
      );
      expect(k3.status, ProofStatus.sufficientProof);
      expect(k3.remainingOwnerShareRupiah, 265000);

      // K13: share 420k, 500k confirmed -> Terverifikasi + overpayment 80k
      final k13 = calculateProofStatus(
        sourceLabel: 'dicatat_sendiri',
        photoPath: '/tmp/a.jpg',
        checks: const [],
        valueRupiah: 840000,
        ownerShareRupiah: 420000,
        confirmedRemittedForReceiptRupiah: 500000,
      );
      expect(k13.status, ProofStatus.verified);
      expect(k13.overpaymentRupiah, 80000);

      // Unuploaded photo <7d shows uploading (still Cukup bukti), >=7d -> needsInspection
      final uploading = calculateProofStatus(
        sourceLabel: 'dicatat_sendiri',
        photoPath: '/tmp/a.jpg',
        isPhotoUploadedToServer: false,
        photoAgeDays: 3,
        checks: const [],
        valueRupiah: 1330000,
        ownerShareRupiah: 665000,
        confirmedRemittedForReceiptRupiah: 0,
      );
      expect(uploading.status, ProofStatus.sufficientProof);
      expect(uploading.isPhotoStillUploading, isTrue);

      final overduePhoto = calculateProofStatus(
        sourceLabel: 'dicatat_sendiri',
        photoPath: '/tmp/a.jpg',
        isPhotoUploadedToServer: false,
        photoAgeDays: 7,
        checks: const [],
        valueRupiah: 1330000,
        ownerShareRupiah: 665000,
        confirmedRemittedForReceiptRupiah: 0,
      );
      expect(overduePhoto.status, ProofStatus.needsInspection);
      expect(overduePhoto.shouldCreateUnuploadedPhotoCheck, isTrue);
    });
  });

  group('UC-18-T2: Automatic checks (K4, K5, K7, K8 + split receipt NOT duplicate)', () {
    test('detects each check type on mismatch and stays clean when valid', () {
      final history = [
        for (var i = 1; i <= 5; i++)
          HistoricalReceiptCheckItem(
            plotReceiptId: 'hist-$i',
            plotId: 'plot-1',
            dateYmd: '2026-05-0$i',
            collectorName: 'Pak Jaya',
            receiptTotalNettoGram: 100000,
            deductionGram: 5000,
            pricePerKg: 14000,
            photoSha256: 'hash-$i',
            sourceLabel: 'dicatat_sendiri',
            createdAt: '2026-05-0${i}T10:00:00Z',
          ),
      ];

      // Clean report -> zero findings
      final clean = runAutomaticChecks(
        AutoCheckInput(
          plotReceiptId: 'nl-clean',
          plotId: 'plot-1',
          commodity: PlotCommodity.rubber,
          sourceLabel: 'dicatat_sendiri',
          dateYmd: '2026-06-01',
          collectorName: 'Pak Jaya',
          receiptTotalNettoGram: 95000,
          brutoGram: 100000,
          deductionGram: 5000,
          pricePerKg: 14000,
          totalOnReceiptRupiah: 1330000,
          photoPath: '/tmp/ok.jpg',
          photoSha256: 'hash-clean',
          linkedHarvestFieldWeightGram: 102000,
          harvestLat: -2.0,
          harvestLng: 104.0,
          plotLat: -2.001,
          plotLng: 104.001,
          recentPlotReceipts: history,
          workerReceiptsForDuplicateCheck: history,
          ownerPriceReferencePerKg: 14000,
        ),
      );
      expect(clean, isEmpty);

      // All anomalies triggered (including K4, K7, K8, distance, mock, mismatch)
      final flagged = runAutomaticChecks(
        AutoCheckInput(
          plotReceiptId: 'nl-bad',
          plotId: 'plot-1',
          commodity: PlotCommodity.rubber,
          sourceLabel: 'dicatat_sendiri',
          dateYmd: '2026-05-01',
          collectorName: 'Pengepul Baru',
          receiptTotalNettoGram: 100000,
          brutoGram: 80000,
          deductionGram: 9000, // >20% above 5000
          pricePerKg: 10500, // >20% below 14000 (K7!)
          totalOnReceiptRupiah: 900000, // mismatch vs 100kg * 10500 = 1,050,000
          photoPath: null,
          photoSha256: 'hash-1', // K8 duplicate photo!
          linkedHarvestFieldWeightGram: 100000, // 20% diff vs 80kg bruto
          daysBetweenHarvestAndSale: 1,
          harvestLat: -2.05,
          harvestLng: 104.05,
          harvestGpsAccuracyMeters: 20,
          isMockLocation: true,
          plotLat: -2.0,
          plotLng: 104.0,
          recentPlotReceipts: history,
          workerReceiptsForDuplicateCheck: [
            ...history,
            const HistoricalReceiptCheckItem(
              plotReceiptId: 'nl-dup-src',
              plotId: 'plot-1',
              dateYmd: '2026-05-01',
              collectorName: 'Pengepul Baru',
              receiptTotalNettoGram: 100000,
              pricePerKg: 10500,
              sourceLabel: 'dicatat_sendiri',
              createdAt: '2026-05-01T09:00:00Z',
            ),
          ],
          ownerPriceReferencePerKg: 14000,
        ),
      );

      final types = flagged.map((f) => f.type).toSet();
      expect(types, containsAll([
        'tanpa_foto_nota',
        'hitungan_tidak_cocok',
        'selisih_berat',
        'potongan_janggal',
        'harga_janggal',
        'harga_berbeda_acuan',
        'nota_ganda',
        'foto_ganda',
        'jauh_dari_kebun',
        'lokasi_tiruan',
        'pengepul_baru',
      ]));

      // K7: acuan_harga finding is ownerOnly
      final refFinding =
          flagged.firstWhere((f) => f.type == 'harga_berbeda_acuan');
      expect(refFinding.ownerOnly, isTrue);

      // New collector is neutralInfo (never turns red)
      final newCol = flagged.firstWhere((f) => f.type == 'pengepul_baru');
      expect(newCol.severity, AutoCheckSeverity.neutralInfo);

      // None of the messages contain accusatory word "curang"
      for (final f in flagged) {
        expect(f.message.toLowerCase(), isNot(contains('curang')));
      }
    });

    test('split receipt sharing kelompok_nota_id is NOT flagged duplicate, while K5 cross-plot duplicate IS flagged neutrally', () {
      const sibling = HistoricalReceiptCheckItem(
        plotReceiptId: 'nl-a',
        plotId: 'plot-a',
        receiptGroupId: 'group-1',
        dateYmd: '2026-06-05',
        collectorName: 'Pak Jaya',
        receiptTotalNettoGram: 100000,
        pricePerKg: 14000,
        photoSha256: 'shared-photo-hash',
        sourceLabel: 'dicatat_sendiri',
        createdAt: '2026-06-05T09:00:00Z',
      );

      // Same kelompok_nota_id -> NOT duplicate
      final splitRes = runAutomaticChecks(
        const AutoCheckInput(
          plotReceiptId: 'nl-b',
          plotId: 'plot-b',
          commodity: PlotCommodity.rubber,
          sourceLabel: 'dicatat_sendiri',
          receiptGroupId: 'group-1',
          dateYmd: '2026-06-05',
          collectorName: 'Pak Jaya',
          receiptTotalNettoGram: 100000,
          pricePerKg: 14000,
          totalOnReceiptRupiah: 1400000,
          photoPath: '/tmp/shared.jpg',
          photoSha256: 'shared-photo-hash',
          workerReceiptsForDuplicateCheck: [sibling],
        ),
      );
      expect(splitRes.where((f) => f.type.contains('ganda')), isEmpty);

      // K5: different kelompok_nota_id on another plot -> flagged with generic message
      final k5Res = runAutomaticChecks(
        const AutoCheckInput(
          plotReceiptId: 'nl-c',
          plotId: 'plot-other-owner',
          commodity: PlotCommodity.rubber,
          sourceLabel: 'dicatat_sendiri',
          receiptGroupId: 'group-2',
          dateYmd: '2026-06-05',
          collectorName: 'Pak Jaya',
          receiptTotalNettoGram: 100000,
          pricePerKg: 14000,
          totalOnReceiptRupiah: 1400000,
          photoPath: '/tmp/shared.jpg',
          photoSha256: 'shared-photo-hash',
          workerReceiptsForDuplicateCheck: [sibling],
        ),
      );
      final cross =
          k5Res.firstWhere((f) => f.type == 'nota_ganda_antar_kebun');
      expect(cross.message, 'Nota ini mungkin sudah dipakai di catatan lain');
      expect(cross.message, isNot(contains('plot-a')));
    });

    test('rubber stored >3 days with <3 samples shows neutral shrinkage info (not red)', () {
      final res = runAutomaticChecks(
        const AutoCheckInput(
          plotReceiptId: 'nl-rub',
          plotId: 'plot-1',
          commodity: PlotCommodity.rubber,
          sourceLabel: 'dicatat_sendiri',
          dateYmd: '2026-06-10',
          collectorName: 'Pak Jaya',
          receiptTotalNettoGram: 80000,
          brutoGram: 80000,
          pricePerKg: 14000,
          totalOnReceiptRupiah: 1120000,
          photoPath: '/tmp/rub.jpg',
          linkedHarvestFieldWeightGram: 100000,
          daysBetweenHarvestAndSale: 5,
          historicalRubberShrinkageDiffsBp: [1500, 1800], // < 3 samples
        ),
      );
      final shrink = res.firstWhere((f) => f.type == 'susut_simpan');
      expect(shrink.severity, AutoCheckSeverity.neutralInfo);
      expect(shrink.message, 'Getah menyusut saat disimpan');
    });
  });

  group('UC-18-T3, T7, T8, T9, T10: RemittanceRepository & deadlines', () {
    test('partial (K3), full (K2), overpayment (K13), undo (K12), dispute, owner-only enforcement', () async {
      final setup = await _openTempDb();
      addTearDown(() async {
        await setup.db.close();
        await setup.tempDir.delete(recursive: true);
      });

      final clock = _FixedClock('2026-06-02T10:00:00Z');
      final repo = RemittanceRepository(
        db: setup.db,
        clock: clock,
        idGenerator: _SeqId(),
      );

      await _seedPlotAndReceipt(
        setup.db,
        plotId: 'plot-1',
        ownerId: 'owner-1',
        tenancyId: 'ten-1',
        workerId: 'worker-1',
        plotReceiptId: 'nl-1',
        ownerShareRupiah: 665000,
      );

      // K3: Worker sends partial 400k
      final r1 = await repo.sendRemittance(
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
        amountRupiah: 400000,
        method: RemittanceMethod.transfer,
        proofPath: '/tmp/tf1.jpg',
        receiptAllocations: const [
          RemittanceReceiptAllocation(plotReceiptId: 'nl-1', amountRupiah: 400000),
        ],
      );

      // Worker CANNOT confirm own remittance!
      await expectLater(
        () => repo.confirmRemittanceReceived(
          remittanceId: r1.id,
          actorAccountId: 'worker-1',
          deviceCode: 'hp-w',
        ),
        throwsA(isA<OwnerOnlyActionException>()),
      );

      // Owner confirms 400k -> balance from buku_kas drops from 665k to 265k (K3)
      await repo.confirmRemittanceReceived(
        remittanceId: r1.id,
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
      );
      expect(await repo.getConfirmedRemittedForPlotReceipt('nl-1'), 400000);
      expect(await repo.getOwnerShareBalanceForTenancy('ten-1'), 265000);

      // K12: Owner undoes accidental confirmation -> pembalik written, balance returns to 665k, both rows visible!
      await repo.undoRemittanceConfirmation(
        remittanceId: r1.id,
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
        reason: 'Salah pencet, dana belum masuk mutasi',
      );
      expect(await repo.getOwnerShareBalanceForTenancy('ten-1'), 665000);
      final ledgerCount = await setup.db.get(
        "SELECT COUNT(*) AS cnt FROM buku_kas WHERE setoran_id = ?",
        [r1.id],
      );
      expect(ledgerCount['cnt'], 2); // original setoran_diterima + pembalik
      final r1AfterUndo = await repo.getRemittanceById(r1.id);
      expect(r1AfterUndo!.status, RemittanceStatus.sent);

      // Owner disputes remittance preserving both statements
      final disputed = await repo.disputeRemittance(
        remittanceId: r1.id,
        actorAccountId: 'owner-1',
        ownerStatement: 'Belum masuk BCA',
      );
      expect(disputed.status, RemittanceStatus.disputed);
      expect(disputed.note, contains('Belum masuk BCA'));

      // K13: Overpayment on second receipt (share 420k, remitted 500k -> excess 80k)
      await _seedPlotAndReceipt(
        setup.db,
        plotId: 'plot-1',
        ownerId: 'owner-1',
        tenancyId: 'ten-1',
        workerId: 'worker-1',
        plotReceiptId: 'nl-2',
        dateYmd: '2026-06-05',
        valueRupiah: 840000,
        ownerShareRupiah: 420000,
      );
      final rOver = await repo.sendRemittance(
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
        amountRupiah: 500000,
        method: RemittanceMethod.transfer,
        receiptAllocations: const [
          RemittanceReceiptAllocation(plotReceiptId: 'nl-2', amountRupiah: 500000),
        ],
      );
      final overRes = await repo.confirmRemittanceReceived(
        remittanceId: rOver.id,
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
      );
      expect(overRes.overpaymentExcessRupiah, 80000);
    });

    test('multi-plot single transfer succeeds for same owner and rejects different owners', () async {
      final setup = await _openTempDb();
      addTearDown(() async {
        await setup.db.close();
        await setup.tempDir.delete(recursive: true);
      });
      final repo = RemittanceRepository(
        db: setup.db,
        clock: _FixedClock('2026-06-03T10:00:00Z'),
        idGenerator: _SeqId(),
      );

      await _seedPlotAndReceipt(
        setup.db,
        plotId: 'p-a',
        ownerId: 'owner-1',
        tenancyId: 't-a',
        workerId: 'w-1',
        plotReceiptId: 'nl-a',
      );
      await _seedPlotAndReceipt(
        setup.db,
        plotId: 'p-b',
        ownerId: 'owner-1',
        tenancyId: 't-b',
        workerId: 'w-1',
        plotReceiptId: 'nl-b',
      );
      await _seedPlotAndReceipt(
        setup.db,
        plotId: 'p-other',
        ownerId: 'owner-2',
        tenancyId: 't-other',
        workerId: 'w-1',
        plotReceiptId: 'nl-other',
      );

      // Same owner -> creates 2 setoran rows sharing same proof_path
      final created = await repo.sendMultiPlotRemittance(
        actorAccountId: 'w-1',
        deviceCode: 'hp-w',
        totalTransferRupiah: 700000,
        method: RemittanceMethod.transfer,
        proofPath: '/tmp/combined.jpg',
        slices: const [
          MultiPlotRemittanceSlice(
            plotId: 'p-a',
            tenancyId: 't-a',
            ownerAccountId: 'owner-1',
            amountRupiah: 400000,
            receiptAllocations: [
              RemittanceReceiptAllocation(plotReceiptId: 'nl-a', amountRupiah: 400000),
            ],
          ),
          MultiPlotRemittanceSlice(
            plotId: 'p-b',
            tenancyId: 't-b',
            ownerAccountId: 'owner-1',
            amountRupiah: 300000,
            receiptAllocations: [
              RemittanceReceiptAllocation(plotReceiptId: 'nl-b', amountRupiah: 300000),
            ],
          ),
        ],
      );
      expect(created.length, 2);
      expect(created[0].proofPath, '/tmp/combined.jpg');
      expect(created[1].proofPath, '/tmp/combined.jpg');

      // Different owners -> throws DifferentOwnersRemittanceException
      await expectLater(
        () => repo.sendMultiPlotRemittance(
          actorAccountId: 'w-1',
          deviceCode: 'hp-w',
          totalTransferRupiah: 500000,
          method: RemittanceMethod.transfer,
          slices: const [
            MultiPlotRemittanceSlice(
              plotId: 'p-a',
              tenancyId: 't-a',
              ownerAccountId: 'owner-1',
              amountRupiah: 250000,
              receiptAllocations: [],
            ),
            MultiPlotRemittanceSlice(
              plotId: 'p-other',
              tenancyId: 't-other',
              ownerAccountId: 'owner-2',
              amountRupiah: 250000,
              receiptAllocations: [],
            ),
          ],
        ),
        throwsA(isA<DifferentOwnersRemittanceException>()),
      );
    });

    test('K6 late deadline, K11 collector pays day 10 -> day 11 NOT late, >14d suggests call', () {
      // K6: sale 2026-06-01, day 4 (2026-06-05), limit 3 -> 1 day late
      final k6 = evaluateRemittanceDeadline(
        hasValue: true,
        remainingOwnerShareRupiah: 665000,
        saleDateYmd: '2026-06-01',
        todayUtc: DateTime.utc(2026, 6, 5),
        maxRemitDays: 3,
      );
      expect(k6.isLate, isTrue);
      expect(k6.daysLate, 1);

      // K11: collector pays day 10 (2026-06-11), checked day 11 (2026-06-12), limit 3 -> NOT late
      final k11 = evaluateRemittanceDeadline(
        hasValue: true,
        remainingOwnerShareRupiah: 665000,
        saleDateYmd: '2026-06-01',
        todayUtc: DateTime.utc(2026, 6, 12),
        maxRemitDays: 3,
        collectorUnpaid: true,
        moneyReceivedByWorkerYmd: '2026-06-11',
      );
      expect(k11.isLate, isFalse);

      // Unpaid by collector >14 days -> suggest call collector
      final wait15 = evaluateRemittanceDeadline(
        hasValue: true,
        remainingOwnerShareRupiah: 665000,
        saleDateYmd: '2026-06-01',
        todayUtc: DateTime.utc(2026, 6, 16),
        collectorUnpaid: true,
      );
      expect(wait15.shouldSuggestCallCollector, isTrue);
      expect(shouldSuggestSeparatePayment(3), isTrue);
      expect(shouldSuggestSeparatePayment(2), isFalse);
    });

    test('UC-18-T8 (K10): same-plot duplicate prefers dari_pengepul & supports owner override', () async {
      final setup = await _openTempDb();
      addTearDown(() async {
        await setup.db.close();
        await setup.tempDir.delete(recursive: true);
      });
      final repo = RemittanceRepository(
        db: setup.db,
        clock: _FixedClock('2026-06-05T10:00:00Z'),
        idGenerator: _SeqId(),
      );

      await _seedPlotAndReceipt(
        setup.db,
        plotId: 'p-1',
        ownerId: 'o-1',
        tenancyId: 't-1',
        workerId: 'w-1',
        plotReceiptId: 'nl-worker',
        nettoGram: 95000,
        sourceLabel: 'dicatat_sendiri',
        createdAt: '2026-06-01T08:00:00Z',
      );
      await _seedPlotAndReceipt(
        setup.db,
        plotId: 'p-1',
        ownerId: 'o-1',
        tenancyId: 't-1',
        workerId: 'w-1',
        plotReceiptId: 'nl-collector',
        nettoGram: 95000,
        sourceLabel: 'dari_pengepul',
        createdAt: '2026-06-01T09:00:00Z',
      );

      final res = await repo.resolveSamePlotDuplicate(
        plotReceiptIdA: 'nl-worker',
        plotReceiptIdB: 'nl-collector',
      );
      expect(res.winnerId, 'nl-collector');
      expect(res.duplicateId, 'nl-worker');

      // Active monthly sum excludes ganda_dari_id IS NOT NULL -> 95 kg, NOT 190 kg (K10)
      final sumRow = await setup.db.get(
        '''
        SELECT COALESCE(SUM(netto_gram), 0) AS total_gram
        FROM nota_lahan
        WHERE lahan_id = 'p-1' AND ganda_dari_id IS NULL
        ''',
      );
      expect(sumRow['total_gram'], 95000);

      // Owner can declare them separate sales -> restores both (190 kg)
      await repo.markDifferentSalesOverride(
        duplicatePlotReceiptId: 'nl-worker',
        actorAccountId: 'o-1',
      );
      final sumAfterOverride = await setup.db.get(
        '''
        SELECT COALESCE(SUM(netto_gram), 0) AS total_gram
        FROM nota_lahan
        WHERE lahan_id = 'p-1' AND ganda_dari_id IS NULL
        ''',
      );
      expect(sumAfterOverride['total_gram'], 190000);
    });

    test('UC-18-T9: owner bank account is owner-only, notifies worker, and shows Baru diganti for 7 days', () async {
      final setup = await _openTempDb();
      addTearDown(() async {
        await setup.db.close();
        await setup.tempDir.delete(recursive: true);
      });
      final clock = _FixedClock('2026-06-01T10:00:00Z');
      final repo = RemittanceRepository(
        db: setup.db,
        clock: clock,
        idGenerator: _SeqId(),
      );

      await _seedPlotAndReceipt(
        setup.db,
        plotId: 'p-1',
        ownerId: 'o-1',
        tenancyId: 't-1',
        workerId: 'w-1',
        plotReceiptId: 'nl-1',
      );

      // Worker cannot write owner bank account
      await expectLater(
        () => repo.saveOwnerBankAccount(
          plotId: 'p-1',
          actorAccountId: 'w-1',
          deviceCode: 'hp-w',
          bank: 'BRI',
          accountNumber: '1234',
          accountHolderName: 'Fake',
        ),
        throwsA(isA<OwnerOnlyActionException>()),
      );

      // Owner writes bank account -> notifies worker & isRecentlyChanged == true for 7 days
      final saved = await repo.saveOwnerBankAccount(
        plotId: 'p-1',
        actorAccountId: 'o-1',
        deviceCode: 'hp-o',
        bank: 'BRI',
        accountNumber: '0011223344',
        accountHolderName: 'Haji Rahman',
      );
      expect(saved.isRecentlyChanged(DateTime.utc(2026, 6, 5)), isTrue);
      expect(saved.isRecentlyChanged(DateTime.utc(2026, 6, 9)), isFalse);

      final notif = await setup.db.getOptional(
        "SELECT * FROM pemberitahuan WHERE akun_id = 'w-1' AND jenis = 'rekening_diganti'",
      );
      expect(notif, isNotNull);
    });
  });

  group('UC-18-T6, T7, T11: OversightRepository (K7, K9, K14)', () {
    test('monthly random checks: 1 normal -> 2 after beda (K14) -> 1 after both cocok; rejects worker access', () async {
      final setup = await _openTempDb();
      addTearDown(() async {
        await setup.db.close();
        await setup.tempDir.delete(recursive: true);
      });
      final repo = OversightRepository(
        db: setup.db,
        clock: _FixedClock('2026-06-15T10:00:00Z'),
        idGenerator: _SeqId(),
      );

      for (final (id, date, col) in [
        ('nl-jun-1', '2026-06-02', 'Pak Jaya'),
        ('nl-jun-2', '2026-06-10', 'Pengepul Baru'),
        ('nl-jul-1', '2026-07-02', 'Pak Jaya'),
        ('nl-jul-2', '2026-07-10', 'Pak Jaya'),
        ('nl-jul-3', '2026-07-18', 'Pak Jaya'),
        ('nl-aug-1', '2026-08-05', 'Pak Jaya'),
        ('nl-aug-2', '2026-08-15', 'Pak Jaya'),
      ]) {
        await _seedPlotAndReceipt(
          setup.db,
          plotId: 'p-1',
          ownerId: 'o-1',
          tenancyId: 't-1',
          workerId: 'w-1',
          plotReceiptId: id,
          dateYmd: date,
          collectorName: col,
        );
      }

      // Price ref owner-only
      await expectLater(
        () => repo.savePriceReference(
          plotId: 'p-1',
          actorAccountId: 'w-1',
          deviceCode: 'hp-w',
          dateYmd: '2026-06-01',
          pricePerKg: 14000,
        ),
        throwsA(isA<OwnerOnlyActionException>()),
      );
      final refPrice = await repo.savePriceReference(
        plotId: 'p-1',
        actorAccountId: 'o-1',
        deviceCode: 'hp-o',
        dateYmd: '2026-06-01',
        pricePerKg: 14000,
      );
      expect(refPrice.pricePerKg, 14000);

      // Month 1 (June): selects 1 receipt
      final juneChecks = await repo.generateMonthlyRandomChecks(
        plotId: 'p-1',
        actorAccountId: 'o-1',
        deviceCode: 'hp-o',
        monthYm: '2026-06',
        previousMonthYm: '2026-05',
        random: Random(42),
      );
      expect(juneChecks.length, 1);

      // Mark June check as 'beda' -> creates pemeriksaan for worker explanation
      await repo.recordFieldCheckOutcome(
        fieldCheckId: juneChecks.first.id,
        actorAccountId: 'o-1',
        deviceCode: 'hp-o',
        outcome: FieldCheckOutcome.different,
        note: 'Pengepul bilang 105 kg',
      );
      final checkFlag = await setup.db.getOptional(
        "SELECT * FROM pemeriksaan WHERE jenis = 'cek_acak_beda'",
      );
      expect(checkFlag, isNotNull);

      // Worker explains, owner rejects ("Belum bisa diterima"), worker can re-explain
      await repo.submitExplanation(
        inspectionId: checkFlag!['id'] as String,
        explanation: 'Ada susut di jalan',
      );
      await repo.rejectExplanation(
        inspectionId: checkFlag['id'] as String,
        actorAccountId: 'o-1',
        reason: 'Susut 10 kg terlalu besar',
      );
      final rejectedRow = await setup.db.get(
        'SELECT * FROM pemeriksaan WHERE id = ?',
        [checkFlag['id']],
      );
      expect(rejectedRow['penjelasan_ditolak_pada'], isNotNull);

      // K14: Month 2 (July) after 'beda' selects TWO receipts!
      final julyChecks = await repo.generateMonthlyRandomChecks(
        plotId: 'p-1',
        actorAccountId: 'o-1',
        deviceCode: 'hp-o',
        monthYm: '2026-07',
        previousMonthYm: '2026-06',
        random: Random(42),
      );
      expect(julyChecks.length, 2);

      // Mark both July checks 'cocok' -> Month 3 (August) returns to ONE receipt
      for (final c in julyChecks) {
        await repo.recordFieldCheckOutcome(
          fieldCheckId: c.id,
          actorAccountId: 'o-1',
          deviceCode: 'hp-o',
          outcome: FieldCheckOutcome.match,
        );
      }
      final augChecks = await repo.generateMonthlyRandomChecks(
        plotId: 'p-1',
        actorAccountId: 'o-1',
        deviceCode: 'hp-o',
        monthYm: '2026-08',
        previousMonthYm: '2026-07',
        random: Random(42),
      );
      expect(augChecks.length, 1);

      // Record 'tidak_terhubung' -> does NOT create pemeriksaan
      final beforeCount = (await setup.db.get('SELECT COUNT(*) AS c FROM pemeriksaan'))['c'] as int;
      await repo.recordFieldCheckOutcome(
        fieldCheckId: augChecks.first.id,
        actorAccountId: 'o-1',
        deviceCode: 'hp-o',
        outcome: FieldCheckOutcome.unreachable,
      );
      final afterCount = (await setup.db.get('SELECT COUNT(*) AS c FROM pemeriksaan'))['c'] as int;
      expect(afterCount, beforeCount);

      // 3-month factual summary NEVER contains "curang"
      final summary = await repo.loadThreeMonthSummary(
        plotId: 'p-1',
        asOfUtc: DateTime.utc(2026, 8, 20),
      );
      expect(summary.fieldChecksDifferent, 1);
      for (final line in summary.toFactualLines()) {
        expect(line.toLowerCase(), isNot(contains('curang')));
      }
    });
  });

  group('UC-18-T5, T6, T9: SQL migration & PowerSync isolation verification', () {
    test('SQL migration enforces owner-only confirm, acuan_harga/cek_lapangan RLS, and neutral cross-plot duplicate message', () {
      final sql = File(
        'supabase/migrations/20261229000011_uc18_verification_and_oversight.sql',
      ).readAsStringSync();
      expect(sql, contains('trg_jaga_konfirmasi_setoran'));
      expect(sql, contains('trg_jaga_buku_kas_setoran_diterima'));
      expect(sql, contains('acuan_harga_owner_all'));
      expect(sql, contains('cek_lapangan_owner_all'));
      expect(sql, contains('rekening_pemilik_insert_owner_only'));
      expect(sql, contains('periksa_nota_ganda_antar_kebun'));
      expect(sql, contains('Nota ini mungkin sudah dipakai di catatan lain'));
      expect(sql, contains('security definer'));

      // PowerSync plot_worker bucket MUST NOT include acuan_harga or cek_lapangan (K7, K9)
      final syncYaml = File('powersync/sync-rules.yaml').readAsStringSync();
      final workerIdx = syncYaml.indexOf('plot_worker:');
      final workerSection = syncYaml.substring(workerIdx);
      expect(workerSection, isNot(contains('FROM acuan_harga')));
      expect(workerSection, isNot(contains('FROM cek_lapangan')));
    });
  });

  group('UC-18-T4, T7, T9 UI widget checks', () {
    testWidgets('InspectReportScreen shows Uang diterima ONLY for owner and hides ownerOnly findings from worker', (tester) async {
      const rem = RemittanceRecord(
        id: 'rem-1',
        plotId: 'p-1',
        tenancyId: 't-1',
        senderType: 'penggarap',
        amountRupiah: 665000,
        forLoanRupiah: 0,
        method: RemittanceMethod.transfer,
        status: RemittanceStatus.sent,
        createdAt: '2026-06-02T10:00:00Z',
      );
      const status = ProofStatusResult(
        status: ProofStatus.sufficientProof,
        isPhotoStillUploading: false,
        shouldCreateUnuploadedPhotoCheck: false,
        remainingOwnerShareRupiah: 665000,
        overpaymentRupiah: 0,
      );
      const findings = [
        AutoCheckFinding(
          type: 'harga_berbeda_acuan',
          severity: AutoCheckSeverity.needsCheck,
          message: 'Acuan pasar Rp14.000 berbeda jauh',
          ownerOnly: true,
        ),
      ];

      // Owner view: sees confirm button + bank reminder + ownerOnly finding
      await tester.pumpWidget(
        _wrapUi(
          const InspectReportScreen(
            args: InspectReportArgs(
              plotReceiptId: 'nl-1',
              plotName: 'Kebun Simpang',
              isOwner: true,
              proofStatus: status,
              findings: findings,
              pendingRemittance: rem,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('owner_confirm_received_button')), findsOneWidget);
      expect(find.byKey(const Key('verify_bank_reminder')), findsOneWidget);
      expect(find.text('Acuan pasar Rp14.000 berbeda jauh'), findsOneWidget);
    });

    testWidgets('InspectReportScreen hides confirm button and ownerOnly price reference for worker (K7)', (tester) async {
      const rem = RemittanceRecord(
        id: 'rem-1',
        plotId: 'p-1',
        tenancyId: 't-1',
        senderType: 'penggarap',
        amountRupiah: 665000,
        forLoanRupiah: 0,
        method: RemittanceMethod.transfer,
        status: RemittanceStatus.sent,
        createdAt: '2026-06-02T10:00:00Z',
      );
      const status = ProofStatusResult(
        status: ProofStatus.sufficientProof,
        isPhotoStillUploading: false,
        shouldCreateUnuploadedPhotoCheck: false,
        remainingOwnerShareRupiah: 665000,
        overpaymentRupiah: 0,
      );
      const findings = [
        AutoCheckFinding(
          type: 'harga_berbeda_acuan',
          severity: AutoCheckSeverity.needsCheck,
          message: 'Acuan pasar Rp14.000 berbeda jauh',
          ownerOnly: true,
        ),
      ];

      await tester.pumpWidget(
        _wrapUi(
          const InspectReportScreen(
            args: InspectReportArgs(
              plotReceiptId: 'nl-1',
              plotName: 'Kebun Simpang',
              isOwner: false,
              proofStatus: status,
              findings: findings,
              pendingRemittance: rem,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('owner_confirm_received_button')), findsNothing);
      expect(find.text('Acuan pasar Rp14.000 berbeda jauh'), findsNothing);
    });

    testWidgets('SendRemittanceScreen displays owner bank account with Baru diganti badge', (tester) async {
      await tester.pumpWidget(
        _wrapUi(
          const SendRemittanceScreen(
            args: SendRemittanceArgs(
              plotId: 'p-1',
              tenancyId: 't-1',
              plotReceiptId: 'nl-1',
              remainingOwnerShareRupiah: 665000,
              preloadedBankAccount: OwnerBankAccount(
                id: 'rek-1',
                plotId: 'p-1',
                bank: 'BRI',
                accountNumber: '0011223344',
                accountHolderName: 'Haji Rahman',
                createdAt: '2026-06-01T10:00:00Z',
              ),
            ),
          ),
          clock: _FixedClock('2026-06-03T10:00:00Z'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bank_recently_changed_badge')), findsOneWidget);
      expect(find.textContaining('0011223344'), findsOneWidget);
    });

    testWidgets('OversightSummaryScreen renders 3-month factual summary without curang and offers manual steps', (tester) async {
      await tester.pumpWidget(
        _wrapUi(
          const OversightSummaryScreen(
            args: OversightSummaryArgs(
              plotId: 'p-1',
              plotName: 'Kebun Simpang',
              preloadedSummary: ThreeMonthFactualSummary(
                totalReceipts: 8,
                receiptsWithoutPhoto: 3,
                harvestsWithoutPhoto: 1,
                lateRemittances: 2,
                calculationMismatches: 0,
                fieldChecksDifferent: 1,
                duplicateFlags: 0,
              ),
              preloadedChecks: [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('3 dari 8 nota tanpa foto'), findsOneWidget);
      expect(find.textContaining('curang'), findsNothing);
      expect(find.byKey(const Key('escalation_advice_card')), findsOneWidget);
    });
  });
}
