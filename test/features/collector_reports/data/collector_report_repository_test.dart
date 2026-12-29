import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/data/collector_home_repository.dart';
import 'package:bukutimbang/features/collector_reports/data/collector_report_repository.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;
  late SequenceIdGenerator idGen;
  late BusinessRepository businessRepo;
  late MemberRepository memberRepo;
  late WeighingRepository weighingRepo;
  late ReceiptRepository receiptRepo;
  late PaymentRepository paymentRepo;
  late CollectorReportRepository reportRepo;
  late CollectorHomeRepository homeRepo;

  const actorId = 'acc-collector-14';
  const deviceCode = 'RPT1';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bt_uc14_test_');
    db = await openLocalDatabase(
      path: '${tempDir.path}/uc14.sqlite',
    );
    clock = FixedClock(DateTime.utc(2026, 12, 20, 8, 0, 0));
    idGen = SequenceIdGenerator();
    businessRepo = BusinessRepository(db: db, idGenerator: idGen, clock: clock);
    memberRepo = MemberRepository(db: db, idGenerator: idGen, clock: clock);
    weighingRepo = WeighingRepository(db: db, idGenerator: idGen, clock: clock);
    receiptRepo = ReceiptRepository(db: db, idGenerator: idGen, clock: clock);
    paymentRepo = PaymentRepository(db: db, idGenerator: idGen, clock: clock);
    reportRepo = CollectorReportRepository(db);
    homeRepo = CollectorHomeRepository(db);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<({String businessId, String locationId, String qualityId, String m1, String m2})>
      seedBase() async {
    final biz = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet Jaya',
      commodity: Commodity.rubber,
      firstLocationName: 'Gudang Utama',
    );
    final locs = await businessRepo.listLocations(biz.id);
    final quals = await businessRepo.listQualities(biz.id);
    final m1 = await memberRepo.createMember(
      businessId: biz.id,
      actorAccountId: actorId,
      deviceCode: deviceCode,
      name: 'Pak Darto',
    );
    final m2 = await memberRepo.createMember(
      businessId: biz.id,
      actorAccountId: actorId,
      deviceCode: deviceCode,
      name: 'Bu Sari',
    );
    return (
      businessId: biz.id,
      locationId: locs.first.id,
      qualityId: quals.first.id,
      m1: m1.id,
      m2: m2.id,
    );
  }

  Future<Receipt> makeReceipt({
    required String businessId,
    required String locationId,
    required String qualityId,
    required String memberId,
    required String dateYmd,
    required int brutoGram,
    int? pricePerKg,
    int adjustmentRupiah = 0,
    bool lock = true,
    bool pricePending = false,
  }) async {
    final session = await weighingRepo.openOrContinueSession(
      businessId: businessId,
      locationId: locationId,
      dateYmd: dateYmd,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final draft = await weighingRepo.createDraftReceipt(
      businessId: businessId,
      sessionId: session.id,
      memberId: memberId,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    await weighingRepo.addWeighingItem(
      businessId: businessId,
      receiptId: draft.id,
      qualityId: qualityId,
      brutoGram: brutoGram,
      taraGram: 0,
      sackCount: 0,
      deductions: const [],
      roundingGram: 0,
      pricePerKg: pricePerKg,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    if (adjustmentRupiah != 0) {
      await weighingRepo.updateDraftDetails(
        receiptId: draft.id,
        adjustmentRupiah: adjustmentRupiah,
        adjustmentNote: 'Ongkos angkut',
      );
    }
    if (pricePending) {
      return receiptRepo.lockReceiptWithoutPrice(
        receiptId: draft.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
    }
    if (lock) {
      return receiptRepo.lockReceipt(
        receiptId: draft.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
    }
    return draft;
  }

  test(
    'UC-14-T1 & K1: 3 receipts with 1 cancelled counts only 2; partial pay and price-pending tracked separately',
    () async {
      final s = await seedBase();
      final r1 = await makeReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityId,
        memberId: s.m1,
        dateYmd: '2026-12-10',
        brutoGram: 50000,
        pricePerKg: 14000, // Rp700.000
      );
      final r2 = await makeReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityId,
        memberId: s.m2,
        dateYmd: '2026-12-10',
        brutoGram: 45000,
        pricePerKg: 14000, // Rp630.000
      );
      final r3 = await makeReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityId,
        memberId: s.m1,
        dateYmd: '2026-12-10',
        brutoGram: 30000,
        pricePerKg: 14000, // Rp420.000 -> will be cancelled
      );
      await receiptRepo.cancelReceiptOnly(
        receiptId: r3.id,
        reason: 'Salah input',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      // Price-pending receipt (must NOT count as Rp0 in rupiah total).
      await makeReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityId,
        memberId: s.m2,
        dateYmd: '2026-12-10',
        brutoGram: 20000,
        pricePending: true,
      );

      // Partial payment of Rp300.000 on r1.
      await paymentRepo.payReceipt(
        receiptId: r1.id,
        cashOrTransferRupiah: 300000,
        cashSource: LedgerSource.cash,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      // Per-month recap (excluding cancelled from list by default).
      final recap = await reportRepo.loadRecap(
        businessId: s.businessId,
        yearMonth: '2026-12',
      );
      expect(recap.lockedReceiptCount, 2); // K1: only r1 & r2 counted!
      expect(recap.totalNettoGram, 95000);
      expect(recap.totalValueRupiah, 1330000);
      expect(recap.totalPaidRupiah, 300000);
      expect(recap.totalUnpaidRupiah, 1030000);
      expect(recap.pendingPriceCount, 1);
      expect(recap.pendingPriceNettoGram, 20000);
      expect(recap.members, hasLength(2));
      expect(
        recap.receipts.where((e) => e.status == ReceiptStatus.cancelled),
        isEmpty,
      );

      // With includeCancelled = true: cancelled receipt shown, totals unchanged!
      final recapWithCancelled = await reportRepo.loadRecap(
        businessId: s.businessId,
        yearMonth: '2026-12',
        includeCancelled: true,
      );
      expect(recapWithCancelled.lockedReceiptCount, 2);
      expect(recapWithCancelled.totalValueRupiah, 1330000);
      expect(
        recapWithCancelled.receipts
            .where((e) => e.status == ReceiptStatus.cancelled),
        hasLength(1),
      );

      // Per-session and per-range queries return matching totals.
      final sessionRecap = await reportRepo.loadRecap(
        businessId: s.businessId,
        sessionId: r2.sessionId,
      );
      expect(sessionRecap.lockedReceiptCount, 2);
      expect(sessionRecap.totalValueRupiah, 1330000);

      final rangeRecap = await reportRepo.loadRecap(
        businessId: s.businessId,
        startYmd: '2026-12-01',
        endYmd: '2026-12-15',
      );
      expect(rangeRecap.lockedReceiptCount, 2);
      expect(rangeRecap.totalValueRupiah, 1330000);
    },
  );

  test('UC-14-T2 & K2: unpaid receipts list is strictly oldest-first', () async {
    final s = await seedBase();
    final newest = await makeReceipt(
      businessId: s.businessId,
      locationId: s.locationId,
      qualityId: s.qualityId,
      memberId: s.m1,
      dateYmd: '2026-12-20',
      brutoGram: 10000,
      pricePerKg: 14000,
    );
    final oldest = await makeReceipt(
      businessId: s.businessId,
      locationId: s.locationId,
      qualityId: s.qualityId,
      memberId: s.m2,
      dateYmd: '2026-12-05',
      brutoGram: 15000,
      pricePerKg: 14000,
    );
    final middle = await makeReceipt(
      businessId: s.businessId,
      locationId: s.locationId,
      qualityId: s.qualityId,
      memberId: s.m1,
      dateYmd: '2026-12-12',
      brutoGram: 20000,
      pricePerKg: 14000,
    );

    final unpaid = await reportRepo.listUnpaidReceipts(s.businessId);
    expect(unpaid.map((e) => e.receiptId).toList(), [
      oldest.id,
      middle.id,
      newest.id,
    ]);
  });

  test(
    'UC-14-T3 & K3: monthly chart computes Rp14.000/kg from timbangan before penyesuaian and leaves empty months null',
    () async {
      final s = await seedBase();

      // Oct 2026: 95 kg @ Rp14.000 = Rp1.330.000, WITH -Rp19.000 adjustment.
      // Adjustment MUST NOT affect average price per kg (`K3`).
      await makeReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityId,
        memberId: s.m1,
        dateYmd: '2026-10-15',
        brutoGram: 95000,
        pricePerKg: 14000,
        adjustmentRupiah: -19000,
      );

      // Nov 2026: NO receipts (empty month gap!).

      // Dec 2026: 50 kg @ Rp15.000 = Rp750.000.
      await makeReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityId,
        memberId: s.m2,
        dateYmd: '2026-12-10',
        brutoGram: 50000,
        pricePerKg: 15000,
      );

      final series = await reportRepo.loadMonthlySeries(
        businessId: s.businessId,
        yearMonths: const ['2026-10', '2026-11', '2026-12'],
      );
      expect(series, hasLength(3));
      expect(series[0].nettoGram, 95000);
      expect(series[0].averagePricePerKg, 14000); // K3!

      // Empty month stays empty (null), not interpolated!
      expect(series[1].hasData, isFalse);
      expect(series[1].nettoGram, isNull);
      expect(series[1].averagePricePerKg, isNull);

      expect(series[2].nettoGram, 50000);
      expect(series[2].averagePricePerKg, 15000);
    },
  );

  test(
    'UC-14-T4: Beranda Pengepul daily summary updates immediately upon locking receipt and separates harga_menyusul',
    () async {
      final s = await seedBase();
      const today = '2026-12-20';

      // Create a DRAFT receipt first -> NOT yet counted in Beranda locked totals.
      final draft = await makeReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityId,
        memberId: s.m1,
        dateYmd: today,
        brutoGram: 80000,
        pricePerKg: 14000, // Rp1.120.000
        lock: false,
      );

      final beforeLock = await homeRepo.loadDailySummary(
        businessId: s.businessId,
        dateIsoYmd: today,
      );
      expect(beforeLock.todayReceiptCount, 0);
      expect(beforeLock.todayNettoGram, 0);
      expect(beforeLock.todayValueRupiah, 0);

      // Lock the draft -> Beranda totals immediately reflect it!
      await receiptRepo.lockReceipt(
        receiptId: draft.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      // Also add a price-pending receipt today -> tracked in pendingPrice*, NOT as Rp0.
      await makeReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityId,
        memberId: s.m2,
        dateYmd: today,
        brutoGram: 25000,
        pricePending: true,
      );

      final afterLock = await homeRepo.loadDailySummary(
        businessId: s.businessId,
        dateIsoYmd: today,
      );
      expect(afterLock.todayReceiptCount, 1);
      expect(afterLock.todayNettoGram, 80000);
      expect(afterLock.todayValueRupiah, 1120000);
      expect(afterLock.unpaidReceiptCount, 1);
      expect(afterLock.unpaidTotalRupiah, 1120000);
      expect(afterLock.pendingPriceCount, 1);
      expect(afterLock.pendingPriceNettoGram, 25000);
    },
  );
}
