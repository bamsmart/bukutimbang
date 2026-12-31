import 'dart:convert';
import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/notifications/local_reminder_scheduler.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_lifecycle.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/settlement/data/settlement_repository.dart';
import 'package:bukutimbang/features/settlement/domain/settlement_calculator.dart';
import 'package:bukutimbang/features/settlement/ui/settlement_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FixedClock implements Clock {
  DateTime _now;
  _FixedClock(this._now);

  void setNow(DateTime dt) => _now = dt;

  @override
  DateTime nowUtc() => _now.toUtc();

  @override
  String nowIsoUtc() => _now.toUtc().toIso8601String();
}

class _SeqId implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'set-id-${(++_n).toString().padLeft(4, '0')}';
}

void main() {
  group('UC-24-T1: Plot & tenancy status transition state machine', () {
    test('Valid and invalid PlotStatus transitions', () {
      expect(
        canTransitionPlotStatus(from: PlotStatus.active, to: PlotStatus.resting),
        isTrue,
      );
      expect(
        canTransitionPlotStatus(from: PlotStatus.resting, to: PlotStatus.active),
        isTrue,
      );
      expect(
        canTransitionPlotStatus(from: PlotStatus.active, to: PlotStatus.closed),
        isTrue,
      );
      expect(
        canTransitionPlotStatus(
          from: PlotStatus.resting,
          to: PlotStatus.transferred,
        ),
        isTrue,
      );
      // Terminal states cannot transition
      expect(
        canTransitionPlotStatus(from: PlotStatus.closed, to: PlotStatus.active),
        isFalse,
      );
      expect(
        canTransitionPlotStatus(
          from: PlotStatus.transferred,
          to: PlotStatus.active,
        ),
        isFalse,
      );
      expect(
        () => assertValidPlotStatusTransition(
          from: PlotStatus.closed,
          to: PlotStatus.resting,
        ),
        throwsStateError,
      );
    });

    test('Valid and invalid TenancyStatus transitions', () {
      expect(
        canTransitionTenancyStatus(
          from: TenancyStatus.waiting,
          to: TenancyStatus.active,
        ),
        isTrue,
      );
      expect(
        canTransitionTenancyStatus(
          from: TenancyStatus.active,
          to: TenancyStatus.settling,
        ),
        isTrue,
      );
      expect(
        canTransitionTenancyStatus(
          from: TenancyStatus.settling,
          to: TenancyStatus.finished,
        ),
        isTrue,
      );
      expect(
        canTransitionTenancyStatus(
          from: TenancyStatus.settling,
          to: TenancyStatus.disputed,
        ),
        isTrue,
      );
      expect(
        canTransitionTenancyStatus(
          from: TenancyStatus.disputed,
          to: TenancyStatus.finished,
        ),
        isTrue,
      );
      // Cannot jump directly active -> finished without settlement
      expect(
        canTransitionTenancyStatus(
          from: TenancyStatus.active,
          to: TenancyStatus.finished,
        ),
        isFalse,
      );
      // Terminal finished cannot reopen
      expect(
        canTransitionTenancyStatus(
          from: TenancyStatus.finished,
          to: TenancyStatus.active,
        ),
        isFalse,
      );
    });

    test('K2: Harvest before stop date synced after stop accepted with badge; after stop rejected', () {
      final beforeStopLateSync = evaluateHarvestAgainstStopDate(
        harvestDateYmd: '2026-07-09',
        syncDateYmd: '2026-07-12',
        stopDateYmd: '2026-07-10',
      );
      expect(beforeStopLateSync.accepted, isTrue);
      expect(beforeStopLateSync.sentAfterStopBadge, isTrue);

      final afterStop = evaluateHarvestAgainstStopDate(
        harvestDateYmd: '2026-07-11',
        syncDateYmd: '2026-07-12',
        stopDateYmd: '2026-07-10',
      );
      expect(afterStop.accepted, isFalse);
    });

    test('T7: Stop request progress day 3, day 7, and day 14 milestones', () {
      final day2 = evaluateStopRequestProgress(
        requestedAtDateYmd: '2026-07-01',
        todayYmd: '2026-07-03',
      );
      expect(day2.shouldSendDay3Reminder, isFalse);
      expect(day2.canUnilaterallyStop, isFalse);

      final day3 = evaluateStopRequestProgress(
        requestedAtDateYmd: '2026-07-01',
        todayYmd: '2026-07-04',
      );
      expect(day3.shouldSendDay3Reminder, isTrue);
      expect(day3.canUnilaterallyStop, isFalse);

      final day7 = evaluateStopRequestProgress(
        requestedAtDateYmd: '2026-07-01',
        todayYmd: '2026-07-08',
      );
      expect(day7.shouldSendDay7Reminder, isTrue);
      expect(day7.canUnilaterallyStop, isFalse);

      final day14 = evaluateStopRequestProgress(
        requestedAtDateYmd: '2026-07-01',
        todayYmd: '2026-07-15',
      );
      expect(day14.canUnilaterallyStop, isTrue);
    });
  });

  group('UC-24-T2: R14_penyelesaian vectors (K1)', () {
    test('ALL vectors in docs/contoh-hitungan.json#R14_penyelesaian pass', () {
      final raw = File('docs/contoh-hitungan.json').readAsStringSync();
      final jsonMap = jsonDecode(raw) as Map<String, dynamic>;
      final vectors = (jsonMap['R14_penyelesaian'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(vectors, isNotEmpty);

      for (final v in vectors) {
        final m = v['masukan'] as Map<String, dynamic>;
        final h = v['hasil'] as Map<String, dynamic>;
        final res = calculateFinalSettlementR14(
          remainingShareRupiah: m['sisa_bagian'] as int,
          reimbursementRupiah: m['penggantian'] as int,
          loanDeductionRupiah: m['potong_pinjaman'] as int,
        );
        expect(res.ownerPaysRupiah, h['dibayar_pemilik']);
      }

      // Bonus shown alongside never alters R14
      final withBonus = calculateFinalSettlementR14(
        remainingShareRupiah: 665000,
        reimbursementRupiah: 150000,
        loanDeductionRupiah: 200000,
        separateUnpaidBonusRupiah: 100000,
      );
      expect(withBonus.ownerPaysRupiah, 615000);
      expect(withBonus.separateUnpaidBonusRupiah, 100000);
    });
  });

  group('UC-24 SQLite repository integration (K1, K3, K4, K5, K6, T3-T8)', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late _FixedClock clock;
    late _SeqId ids;
    late InMemoryLocalNotificationAdapter notifAdapter;
    late PlotRepository plotRepo;
    late SettlementRepository settleRepo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('uc24_settle_test_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'uc24.sqlite'));
      clock = _FixedClock(DateTime.utc(2026, 7, 10, 9, 0));
      ids = _SeqId();
      notifAdapter = InMemoryLocalNotificationAdapter();
      plotRepo = PlotRepository(db: db, idGenerator: ids, clock: clock);
      settleRepo = SettlementRepository(
        db: db,
        idGenerator: ids,
        clock: clock,
        reminderScheduler: LocalReminderScheduler(adapter: notifAdapter),
      );
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('K1 + K3 + K4 + T3 + T8: stop tenancy deactivates ONLY its code, computes R14=615000, requires both approvals, supports paper approval, keeps worker other plot active', () async {
      final p1 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-o',
        plotName: 'Kebun Karet 1',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Budi',
        ownerShareBp: 5000,
        startDateYmd: '2026-01-01',
      );
      final p2 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-2',
        ownerName: 'Ibu Pemilik',
        deviceCode: 'dev-o2',
        plotName: 'Kebun Karet 2',
        commodity: PlotCommodity.rubber,
        areaM2: 15000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Budi',
        ownerShareBp: 5000,
        startDateYmd: '2026-01-01',
      );

      // Seed ledger entries for p1 matching K1:
      // efek_bagian = -665000 -> sisa_bagian = +665000
      // efek_ganti = +150000 -> penggantian = +150000
      // efek_pinjam = +200000 -> pinjaman = +200000
      const ledger = CashLedger();
      await db.writeTransaction((tx) async {
        await ledger.writeEntry(
          tx,
          id: ids.nextId(),
          createdAt: clock.nowIsoUtc(),
          createdBy: 'owner-1',
          deviceCode: 'dev-o',
          book: LedgerBook.workerOwner,
          type: LedgerEntryType.remittanceReceived,
          amount: 665000,
          source: LedgerSource.transfer,
          plotId: p1.plot.id,
          tenancyId: p1.tenancy.id,
        );
        await ledger.writeEntry(
          tx,
          id: ids.nextId(),
          createdAt: clock.nowIsoUtc(),
          createdBy: 'owner-1',
          deviceCode: 'dev-o',
          book: LedgerBook.workerOwner,
          type: LedgerEntryType.reimbursement,
          amount: 150000,
          source: LedgerSource.nonCash,
          plotId: p1.plot.id,
          tenancyId: p1.tenancy.id,
        );
        await ledger.writeEntry(
          tx,
          id: ids.nextId(),
          createdAt: clock.nowIsoUtc(),
          createdBy: 'owner-1',
          deviceCode: 'dev-o',
          book: LedgerBook.workerOwner,
          type: LedgerEntryType.loan,
          amount: 200000,
          source: LedgerSource.cash,
          plotId: p1.plot.id,
          tenancyId: p1.tenancy.id,
        );
      });

      // Track plot equipment item (barang_kebun)
      final item = await settleRepo.addPlotItem(
        plotId: p1.plot.id,
        tenancyId: p1.tenancy.id,
        itemName: 'Pisau sadap 3 buah',
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );
      await settleRepo.markPlotItemReturned(item.id);
      expect((await settleRepo.listPlotItems(p1.tenancy.id)).single.isReturned, isTrue);

      // Stop p1 tenancy -> R14 = 665000 + 150000 - 200000 = 615000 (K1)
      final settlement = await settleRepo.initiateOwnerStopTenancy(
        tenancyId: p1.tenancy.id,
        stopDateYmd: '2026-07-10',
        reasonType: TenancyStopReason.terminated,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );
      expect(settlement.ownerPaysRupiah, 615000);

      // K3: p1 code deactivated; K4: p2 code STILL active!
      final p1CodeRow = await db.get(
        'SELECT aktif FROM kode_lahan WHERE garapan_id = ?',
        [p1.tenancy.id],
      );
      final p2CodeRow = await db.get(
        'SELECT aktif FROM kode_lahan WHERE garapan_id = ?',
        [p2.tenancy.id],
      );
      expect(p1CodeRow['aktif'], 0);
      expect(p2CodeRow['aktif'], 1);

      // T3: Owner approves alone -> tenancy STILL settling (not finished yet!)
      final afterOwner = await settleRepo.approveSettlement(
        tenancyId: p1.tenancy.id,
        asOwner: true,
      );
      expect(afterOwner.tenancyStatus, TenancyStatus.settling);
      expect(afterOwner.settlement.isApprovedByBoth, isFalse);

      // T8: Worker approves on paper with representative + photo -> finished + hasPaperApproval
      final afterBoth = await settleRepo.approveSettlement(
        tenancyId: p1.tenancy.id,
        asOwner: false,
        method: AgreementMethod.paper,
        representativeName: 'Siti (istri)',
        approvalPhotoPath: 'kamera/kertas_setuju.jpg',
      );
      expect(afterBoth.tenancyStatus, TenancyStatus.finished);
      expect(afterBoth.settlement.isApprovedByBoth, isTrue);
      expect(afterBoth.settlement.hasPaperApproval, isTrue);
      expect(afterBoth.settlement.representativeName, 'Siti (istri)');
      final queuedPhoto = await db.get(
        "SELECT baris_id, path_hp FROM antrean_foto WHERE tabel = 'penyelesaian'",
      );
      expect(queuedPhoto['baris_id'], afterBoth.settlement.id);
      expect(queuedPhoto['path_hp'], 'kamera/kertas_setuju.jpg');

      // The owner held Rp665.000 for the worker: paying it closes the share
      // balance to exactly zero, and a second tap writes nothing more.
      for (var i = 0; i < 2; i++) {
        await settleRepo.recordSettlementPayment(
          tenancyId: p1.tenancy.id,
          actorAccountId: 'owner-1',
          deviceCode: 'dev-o',
        );
      }
      final sharePaid = await db.getAll(
        "SELECT jumlah, efek_bagian FROM buku_kas WHERE jenis = 'bayar_bagian_penggarap'",
      );
      expect(sharePaid, hasLength(1));
      expect(sharePaid.single['jumlah'], 665000);
      expect(sharePaid.single['efek_bagian'], 665000);
      final left = await db.get(
        '''
        SELECT SUM(efek_bagian) AS bagian, SUM(efek_ganti) AS ganti, SUM(efek_pinjam) AS pinjam
        FROM buku_kas WHERE garapan_id = ?
        ''',
        [p1.tenancy.id],
      );
      expect([left['bagian'], left['ganti'], left['pinjam']], [0, 0, 0]);
    });

    test('K5 + T8: post-stop sale of pre-stop harvest uses old share rule; post-stop harvest rejected', () async {
      final p1 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-o',
        plotName: 'Kebun Karet 1',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Budi',
        ownerShareBp: 4000, // 40% owner historical share
        startDateYmd: '2026-01-01',
      );

      // Insert harvest on 2026-07-09 (before Jul 10 stop) and on 2026-07-11 (after stop)
      await db.execute(
        '''
        INSERT INTO panen (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, waktu, foto_path,
          berat_kebun_gram, jumlah_satuan, lat, lng, lokasi_tiruan,
          keadaan, alasan_belakangan, catatan
        ) VALUES
          ('panen-before', '2026-07-09T07:00:00Z', 'worker-1', 'd', ?, ?, '2026-07-09T07:00:00Z', 'p.jpg', 50000, 10, NULL, NULL, 0, 'di_kebun', NULL, NULL),
          ('panen-after',  '2026-07-11T07:00:00Z', 'worker-1', 'd', ?, ?, '2026-07-11T07:00:00Z', 'p.jpg', 50000, 10, NULL, NULL, 0, 'di_kebun', NULL, NULL)
        ''',
        [p1.plot.id, p1.tenancy.id, p1.plot.id, p1.tenancy.id],
      );

      await settleRepo.initiateOwnerStopTenancy(
        tenancyId: p1.tenancy.id,
        stopDateYmd: '2026-07-10',
        reasonType: TenancyStopReason.resigned,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );

      // K5: Sale on Jul 13 of Jul 9 harvest succeeds using old 40% share!
      // 50 kg * Rp14.000 = Rp700.000 -> 40% owner = Rp280.000, 60% worker = Rp420.000
      final sale = await settleRepo.recordPostStopSaleOfOldHarvest(
        harvestId: 'panen-before',
        saleDateYmd: '2026-07-13',
        collectorName: 'Toke Ali',
        nettoGram: 50000,
        pricePerKg: 14000,
        actorAccountId: 'worker-1',
        deviceCode: 'dev-w',
      );
      expect(sale.ownerShareRupiah, 280000);
      expect(sale.workerShareRupiah, 420000);

      // Sale of post-stop harvest (Jul 11) is REJECTED!
      expect(
        () => settleRepo.recordPostStopSaleOfOldHarvest(
          harvestId: 'panen-after',
          saleDateYmd: '2026-07-13',
          collectorName: 'Toke Ali',
          nettoGram: 50000,
          pricePerKg: 14000,
          actorAccountId: 'worker-1',
          deviceCode: 'dev-w',
        ),
        throwsStateError,
      );

      // The owner's screen recomputes: the 280.000 sale adds to what the
      // worker owes, and the earlier approval no longer counts.
      final tenancyId = p1.tenancy.id;
      await settleRepo.approveSettlement(tenancyId: tenancyId, asOwner: false);
      final fresh = (await settleRepo.refreshOpenSettlement(
        tenancyId: tenancyId,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      ))!;
      expect(fresh.remainingShareRupiah, -280000);
      expect(fresh.ownerPaysRupiah, -280000);
      expect(fresh.isWorkerApproved, isFalse);
      Future<void> pay() => settleRepo.recordSettlementPayment(
        tenancyId: tenancyId,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );
      await expectLater(pay(), throwsStateError);
      expect(await settleRepo.workerAgreesOnPaper(tenancyId), isTrue);
      for (final asOwner in [true, false]) {
        await settleRepo.approveSettlement(
          tenancyId: tenancyId,
          asOwner: asOwner,
        );
      }
      await pay();
      await pay();
      expect(await settleRepo.isSettlementPaid(fresh.id), isTrue);
      final rows = await db.getAll(
        "SELECT jumlah FROM buku_kas WHERE jenis = 'setoran_diterima'",
      );
      expect(rows.map((r) => r['jumlah']), [280000]);
      await expectLater(
        settleRepo.updateLoanDeduction(
          tenancyId: tenancyId,
          loanDeductionRupiah: 0,
        ),
        throwsStateError,
      );
    });

    test('K6 + T7: Ajukan berhenti cancel before 14d, and unilateral stop after 14d -> belum_sepakat', () async {
      final p1 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-o',
        plotName: 'Kebun Karet 1',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Budi',
        ownerShareBp: 5000,
      );

      // Worker requests stop on Jul 1, then cancels on Jul 5
      clock.setNow(DateTime.utc(2026, 7, 1, 9, 0));
      await settleRepo.requestStopTenancy(
        tenancyId: p1.tenancy.id,
        proposedStopDateYmd: '2026-07-15',
        actorAccountId: 'worker-1',
        deviceCode: 'dev-w',
      );
      await settleRepo.cancelStopRequest(
        tenancyId: p1.tenancy.id,
        actorAccountId: 'worker-1',
      );
      var gRow = await db.get(
        'SELECT status, diajukan_berhenti_pada FROM garapan WHERE id = ?',
        [p1.tenancy.id],
      );
      expect(gRow['status'], 'aktif');
      expect(gRow['diajukan_berhenti_pada'], isNull);

      // Worker requests stop again on Jul 1; trying unilateral stop on day 10 fails
      await settleRepo.requestStopTenancy(
        tenancyId: p1.tenancy.id,
        proposedStopDateYmd: '2026-07-15',
        actorAccountId: 'worker-1',
        deviceCode: 'dev-w',
      );
      expect(
        () => settleRepo.finalizeUnansweredStopAfter14Days(
          tenancyId: p1.tenancy.id,
          actorAccountId: 'worker-1',
          deviceCode: 'dev-w',
          todayYmd: '2026-07-11',
        ),
        throwsStateError,
      );

      // K6: After 14 days unanswered (Jul 15) -> stops tenancy as belum_sepakat & disables code
      await settleRepo.finalizeUnansweredStopAfter14Days(
        tenancyId: p1.tenancy.id,
        actorAccountId: 'worker-1',
        deviceCode: 'dev-w',
        todayYmd: '2026-07-15',
      );
      gRow = await db.get('SELECT status FROM garapan WHERE id = ?', [
        p1.tenancy.id,
      ]);
      expect(gRow['status'], TenancyStatus.disputed.dbValue);
      final codeRow = await db.get(
        'SELECT aktif FROM kode_lahan WHERE garapan_id = ?',
        [p1.tenancy.id],
      );
      expect(codeRow['aktif'], 0);
    });

    test('T5 & T6: temporary replacement auto-expires after end date; plot resting/closed cancels reminders', () async {
      final p1 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-o',
        plotName: 'Kebun Karet 1',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Budi',
        ownerShareBp: 5000,
      );

      // Create temporary replacement for Jul 10 - Jul 20 (original tenancy stays aktif)
      final temp = await settleRepo.createTemporaryReplacement(
        plotId: p1.plot.id,
        replacementWorkerName: 'Anton Pengganti',
        ownerShareBp: 5000,
        startDateYmd: '2026-07-10',
        endDateYmd: '2026-07-20',
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );

      // On Jul 20 still active; on Jul 21 auto-expires & deactivates temp code
      expect(
        await settleRepo.expireTemporaryReplacements(todayYmd: '2026-07-20'),
        isEmpty,
      );
      final expired = await settleRepo.expireTemporaryReplacements(
        todayYmd: '2026-07-21',
      );
      expect(expired, [temp.tenancyId]);

      final tempRow = await db.get('SELECT status FROM garapan WHERE id = ?', [
        temp.tenancyId,
      ]);
      final origRow = await db.get('SELECT status FROM garapan WHERE id = ?', [
        p1.tenancy.id,
      ]);
      expect(tempRow['status'], 'selesai');
      expect(origRow['status'], 'aktif');

      // T6: Plot resting pauses monitoring and cancels local reminders
      await settleRepo.setPlotResting(
        plotId: p1.plot.id,
        restingUntilYmd: '2026-09-01',
        actorAccountId: 'owner-1',
      );
      final plotAfterRest = await db.get(
        'SELECT status, istirahat_sampai FROM lahan WHERE id = ?',
        [p1.plot.id],
      );
      expect(plotAfterRest['status'], 'istirahat');
      expect(plotAfterRest['istirahat_sampai'], '2026-09-01');
      expect(isMonitoringPausedForPlot(PlotStatus.resting), isTrue);
      expect(notifAdapter.cancelledIds, isNotEmpty);

      // Transfer ownership with history consent
      await settleRepo.transferPlotOwnership(
        plotId: p1.plot.id,
        carryHistoryToNewOwner: true,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );
      final plotAfterTransfer = await db.get(
        'SELECT status FROM lahan WHERE id = ?',
        [p1.plot.id],
      );
      expect(plotAfterTransfer['status'], 'pindah_pemilik');
    });
  });

  group('UC-24-T3 & T8 Widget tests', () {
    testWidgets('SettlementScreen displays R14 Rp615.000 and "Di kertas" badge for paper approval', (tester) async {
      const settlement = SettlementRecord(
        id: 'set-1',
        plotId: 'p1',
        tenancyId: 'g1',
        remainingShareRupiah: 665000,
        reimbursementRupiah: 150000,
        totalLoanRupiah: 200000,
        loanDeductionRupiah: 200000,
        ownerPaysRupiah: 615000,
        ownerApprovedAt: '2026-07-10T10:00:00Z',
        ownerApprovalMethod: AgreementMethod.app,
        workerApprovedAt: '2026-07-10T11:00:00Z',
        workerApprovalMethod: AgreementMethod.paper,
        representativeName: 'Siti',
        approvalPhotoPath: 'kamera/kertas.jpg',
        createdAt: '2026-07-10T09:00:00Z',
      );

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            locale: Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SettlementScreen(
              args: SettlementScreenArgs(
                tenancyId: 'g1',
                isOwner: true,
                actorAccountId: 'owner-1',
                deviceCode: 'dev-o',
              ),
              preloadedSettlement: settlement,
              preloadedTenancyStatus: TenancyStatus.finished,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('615.000'), findsOneWidget);
      expect(find.byKey(const Key('settlement_paper_badge')), findsOneWidget);
      expect(find.text('Di kertas'), findsOneWidget);
    });
  });

  group('UC-24-T4 & T7 Server migration, Edge Function & sync rules', () {
    test('SQL migration enforces code deactivation, panen stop boundary, and post-stop sale guard', () {
      final sql = File(
        'supabase/migrations/20261229000015_uc24_settlement_and_access_closure.sql',
      ).readAsStringSync();
      expect(sql, contains('deactivate_codes_on_tenancy_stop'));
      expect(sql, contains('enforce_panen_stop_date_boundary'));
      expect(sql, contains('terkirim setelah berhenti'));
      expect(sql, contains('enforce_post_stop_sale_harvest_date'));
      expect(sql, contains('penyelesaian_select_owner_or_worker'));
    });

    test('cek-berhenti handles day 3, day 7, day 14 & temporary replacement expiry', () {
      final fn = File(
        'supabase/functions/cek-berhenti/index.ts',
      ).readAsStringSync();
      expect(fn, contains("milestone = 'day14'"));
      expect(fn, contains("milestone = 'day7'"));
      expect(fn, contains("milestone = 'day3'"));
      expect(fn, contains('pengganti_sementara'));
    });

    test('PowerSync sync-rules bounds stopped worker to batas_tanggal and active schedules', () {
      final yaml = File('powersync/sync-rules.yaml').readAsStringSync();
      expect(yaml, contains('plot_worker_active_schedules'));
      expect(yaml, contains('bucket.garapan_id IN kegiatan_kebun.garapan_boleh'));
      expect(yaml, contains('SELECT * FROM biaya_kebun WHERE garapan_id = bucket.garapan_id'));
    });
  });
}
