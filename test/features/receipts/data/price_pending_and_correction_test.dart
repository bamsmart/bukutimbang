import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/sync/rejected_upload_repository.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/correction.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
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
  late DebtRepository debtRepo;

  const actorId = 'acc-collector';
  const deviceCode = 'K7QD';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_uc12_13_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'uc12_13.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
    idGen = SequenceIdGenerator();
    businessRepo = BusinessRepository(db: db, clock: clock, idGenerator: idGen);
    memberRepo = MemberRepository(db: db, clock: clock, idGenerator: idGen);
    weighingRepo = WeighingRepository(db: db, clock: clock, idGenerator: idGen);
    receiptRepo = ReceiptRepository(db: db, clock: clock, idGenerator: idGen);
    paymentRepo = PaymentRepository(db: db, clock: clock, idGenerator: idGen);
    debtRepo = DebtRepository(db: db, clock: clock, idGenerator: idGen);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<
    ({
      String businessId,
      String locationId,
      String qualityAId,
      String qualityBId,
      String member1Id,
      String member2Id,
    })
  >
  seed() async {
    final biz = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );
    final locs = await businessRepo.listLocations(biz.id);
    final quals = await businessRepo.listQualities(biz.id);
    final qualB = await businessRepo.addQuality(
      businessId: biz.id,
      name: 'Biasa',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final m1 = await memberRepo.createMember(
      businessId: biz.id,
      name: 'Pak Darto',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final m2 = await memberRepo.createMember(
      businessId: biz.id,
      name: 'Pak Slamet',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    return (
      businessId: biz.id,
      locationId: locs.first.id,
      qualityAId: quals.first.id,
      qualityBId: qualB.id,
      member1Id: m1.id,
      member2Id: m2.id,
    );
  }

  group('UC-12: Harga menyusul', () {
    test('UC-12-T1 & K1: 95 kg pending receipt with Rp500.000 uang_muka -> fill Rp14.000 -> total Rp1.330.000, sisa Rp830.000', () async {
      final s = await seed();
      final session = await weighingRepo.openOrContinueSession(
        businessId: s.businessId,
        locationId: s.locationId,
        dateYmd: '2026-12-28',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final draft = await weighingRepo.createDraftReceipt(
        businessId: s.businessId,
        sessionId: session.id,
        memberId: s.member1Id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      await weighingRepo.addWeighingItem(
        businessId: s.businessId,
        receiptId: draft.id,
        qualityId: s.qualityAId,
        brutoGram: 95000,
        taraGram: 0,
        sackCount: 0,
        deductions: const [],
        roundingGram: 0,
        pricePerKg: null,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      final pending = await receiptRepo.lockReceiptWithoutPrice(
        receiptId: draft.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      expect(pending.status, ReceiptStatus.pricePending);
      expect(pending.totalValueRupiah, isNull);
      expect(pending.number, 'K7QD-0001');

      // Advance payment uses `uang_muka`, NOT `utang_baru`.
      await receiptRepo.recordAdvancePayment(
        receiptId: pending.id,
        amountRupiah: 500000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      expect(
        await debtRepo.getDebtBalance(
          businessId: s.businessId,
          memberId: s.member1Id,
        ),
        0,
      );

      // Fill price Rp14.000 -> locked with total Rp1.330.000, remaining Rp830.000.
      final outcomes = await receiptRepo.fillPendingPrices(
        businessId: s.businessId,
        receiptIds: [pending.id],
        pricePerKgByQualityId: {s.qualityAId: 14000},
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      expect(outcomes, hasLength(1));
      expect(outcomes.first.becomesLocked, isTrue);
      expect(outcomes.first.totalValueRupiah, 1330000);
      expect(outcomes.first.remainingBillRupiah, 830000);

      final summary = await paymentRepo.getReceiptPaymentSummary(pending.id);
      expect(summary!.remainingBillRupiah, 830000);
      expect(summary.status, ReceiptPaymentStatus.partial);
    });

    test('UC-12-T1 & K2: advance Rp1.500.000 on 95 kg @ Rp14.000 -> overpaid Rp170.000 -> resolvable as titipan', () async {
      final s = await seed();
      final session = await weighingRepo.openOrContinueSession(
        businessId: s.businessId,
        locationId: s.locationId,
        dateYmd: '2026-12-28',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final draft = await weighingRepo.createDraftReceipt(
        businessId: s.businessId,
        sessionId: session.id,
        memberId: s.member1Id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      await weighingRepo.addWeighingItem(
        businessId: s.businessId,
        receiptId: draft.id,
        qualityId: s.qualityAId,
        brutoGram: 95000,
        taraGram: 0,
        sackCount: 0,
        deductions: const [],
        roundingGram: 0,
        pricePerKg: null,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final pending = await receiptRepo.lockReceiptWithoutPrice(
        receiptId: draft.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      await receiptRepo.recordAdvancePayment(
        receiptId: pending.id,
        amountRupiah: 1500000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      final outcomes = await receiptRepo.fillPendingPrices(
        businessId: s.businessId,
        receiptIds: [pending.id],
        pricePerKgByQualityId: {s.qualityAId: 14000},
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      expect(outcomes.first.overpaidRupiah, 170000);
      expect(outcomes.first.remainingBillRupiah, -170000);

      final beforeResolve = await paymentRepo.getReceiptPaymentSummary(pending.id);
      expect(beforeResolve!.status, ReceiptPaymentStatus.overpaid);
      expect(beforeResolve.remainingBillRupiah, -170000);

      // Resolve excess as titipan (UC-11 flow).
      await paymentRepo.resolveOverpaidReceipt(
        businessId: s.businessId,
        receiptId: pending.id,
        action: OverpaymentAction.deposit,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final afterResolve = await paymentRepo.getReceiptPaymentSummary(pending.id);
      expect(afterResolve!.status, ReceiptPaymentStatus.paid);
      expect(afterResolve.remainingBillRupiah, 0);
      expect(afterResolve.memberDepositBalanceRupiah, 170000);
    });

    test('UC-12-T2: bulk fill 3 pending receipts across 2 qualities; missing 1 quality keeps receipt harga_menyusul', () async {
      final s = await seed();
      final session = await weighingRepo.openOrContinueSession(
        businessId: s.businessId,
        locationId: s.locationId,
        dateYmd: '2026-12-28',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      // Receipt 1: Quality A only (30 kg)
      final d1 = await weighingRepo.createDraftReceipt(
        businessId: s.businessId,
        sessionId: session.id,
        memberId: s.member1Id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      await weighingRepo.addWeighingItem(
        businessId: s.businessId,
        receiptId: d1.id,
        qualityId: s.qualityAId,
        brutoGram: 30000,
        taraGram: 0,
        sackCount: 0,
        deductions: const [],
        roundingGram: 0,
        pricePerKg: null,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final r1 = await receiptRepo.lockReceiptWithoutPrice(
        receiptId: d1.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      // Receipt 2: Quality A (20 kg) + Quality B (10 kg)
      final d2 = await weighingRepo.createDraftReceipt(
        businessId: s.businessId,
        sessionId: session.id,
        memberId: s.member1Id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      await weighingRepo.addWeighingItem(
        businessId: s.businessId,
        receiptId: d2.id,
        qualityId: s.qualityAId,
        brutoGram: 20000,
        taraGram: 0,
        sackCount: 0,
        deductions: const [],
        roundingGram: 0,
        pricePerKg: null,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      await weighingRepo.addWeighingItem(
        businessId: s.businessId,
        receiptId: d2.id,
        qualityId: s.qualityBId,
        brutoGram: 10000,
        taraGram: 0,
        sackCount: 0,
        deductions: const [],
        roundingGram: 0,
        pricePerKg: null,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final r2 = await receiptRepo.lockReceiptWithoutPrice(
        receiptId: d2.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      // Receipt 3: Quality B only (25 kg)
      final d3 = await weighingRepo.createDraftReceipt(
        businessId: s.businessId,
        sessionId: session.id,
        memberId: s.member2Id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      await weighingRepo.addWeighingItem(
        businessId: s.businessId,
        receiptId: d3.id,
        qualityId: s.qualityBId,
        brutoGram: 25000,
        taraGram: 0,
        sackCount: 0,
        deductions: const [],
        roundingGram: 0,
        pricePerKg: null,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final r3 = await receiptRepo.lockReceiptWithoutPrice(
        receiptId: d3.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      // First fill ONLY Quality A -> r1 locks, r2 stays harga_menyusul (missing B!), r3 stays harga_menyusul.
      final step1 = await receiptRepo.fillPendingPrices(
        businessId: s.businessId,
        receiptIds: [r1.id, r2.id, r3.id],
        pricePerKgByQualityId: {s.qualityAId: 14000},
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      expect(step1[0].becomesLocked, isTrue);
      expect(step1[0].totalValueRupiah, 420000);
      expect(step1[1].becomesLocked, isFalse);
      expect(step1[1].totalValueRupiah, isNull);
      expect(step1[2].becomesLocked, isFalse);

      // Still 2 receipts waiting for Quality B.
      expect(await receiptRepo.listPricePendingReceipts(s.businessId), hasLength(2));

      // Now fill Quality B -> both r2 and r3 lock!
      final step2 = await receiptRepo.fillPendingPrices(
        businessId: s.businessId,
        receiptIds: [r2.id, r3.id],
        pricePerKgByQualityId: {s.qualityBId: 12000},
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      expect(step2[0].becomesLocked, isTrue);
      expect(step2[0].totalValueRupiah, 20 * 14000 + 10 * 12000); // 400.000
      expect(step2[1].becomesLocked, isTrue);
      expect(step2[1].totalValueRupiah, 25 * 12000); // 300.000
      expect(await receiptRepo.listPricePendingReceipts(s.businessId), isEmpty);
    });
  });

  group('UC-13: Koreksi atau batalkan nota', () {
    Future<Receipt> makeLockedReceipt({
      required String businessId,
      required String locationId,
      required String qualityId,
      required String memberId,
      required int brutoGram,
      required int pricePerKg,
      String dateYmd = '2026-12-28',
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
      return receiptRepo.lockReceipt(
        receiptId: draft.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
    }

    test('UC-13-T1, K1, K2: paid Rp1.330.000 receipt corrected to Rp1.300.000 -> overpaid Rp30.000; old receipt still readable as cancelled', () async {
      final s = await seed();
      final oldReceipt = await makeLockedReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityAId,
        memberId: s.member1Id,
        brutoGram: 95000,
        pricePerKg: 14000, // Rp1.330.000
      );
      await paymentRepo.payReceipt(
        receiptId: oldReceipt.id,
        cashOrTransferRupiah: 1330000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      // Creating correction draft does NOT cancel old receipt yet.
      final corrDraft = await receiptRepo.createCorrectionDraft(
        oldReceiptId: oldReceipt.id,
        reason: 'Penyesuaian harga turun Rp30.000',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final stillLocked = await receiptRepo.getReceiptDetail(oldReceipt.id);
      expect(stillLocked!.receipt.status, ReceiptStatus.locked);

      // Update draft adjustment -30.000 -> total Rp1.300.000, then lock correction.
      await weighingRepo.updateDraftDetails(
        receiptId: corrDraft.id,
        adjustmentRupiah: -30000,
        adjustmentNote: 'Koreksi selisih harga',
      );
      final comp = await receiptRepo.lockCorrectionReceipt(
        draftReceiptId: corrDraft.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      expect(comp.oldTotalRupiah, 1330000);
      expect(comp.newTotalRupiah, 1300000);
      expect(comp.overpaidRupiah, 30000);
      expect(comp.newReceipt.rootReceiptId, oldReceipt.rootReceiptId);

      // K2: Old receipt still readable with `dibatalkan` status and replacement pointer.
      final oldDetail = await receiptRepo.getReceiptDetail(oldReceipt.id);
      expect(oldDetail!.receipt.status, ReceiptStatus.cancelled);
      expect(oldDetail.replacedByReceipt?.id, comp.newReceipt.id);

      // New receipt carries payment -> overpaid Rp30.000.
      final newPay = await paymentRepo.getReceiptPaymentSummary(comp.newReceipt.id);
      expect(newPay!.status, ReceiptPaymentStatus.overpaid);
      expect(newPay.remainingBillRupiah, -30000);
    });

    test('UC-13-T1 & K3: wrong member already paid (cash + debt deduction) -> old member gets titipan + debt restored, new member unpaid', () async {
      final s = await seed();
      await debtRepo.recordNewDebt(
        businessId: s.businessId,
        memberId: s.member1Id,
        amountRupiah: 300000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final oldReceipt = await makeLockedReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityAId,
        memberId: s.member1Id,
        brutoGram: 100000,
        pricePerKg: 10000, // Rp1.000.000
      );
      await paymentRepo.payReceipt(
        receiptId: oldReceipt.id,
        debtDeductionRupiah: 300000,
        cashOrTransferRupiah: 700000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      // Correct to member2.
      final draft = await receiptRepo.createCorrectionDraft(
        oldReceiptId: oldReceipt.id,
        reason: 'Salah pilih anggota',
        newMemberId: s.member2Id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final comp = await receiptRepo.lockCorrectionReceipt(
        draftReceiptId: draft.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      // New receipt has a fresh rootReceiptId and is unpaid for member2.
      expect(comp.newReceipt.rootReceiptId, comp.newReceipt.id);
      expect(comp.newReceipt.rootReceiptId, isNot(oldReceipt.rootReceiptId));
      final m2Pay = await paymentRepo.getReceiptPaymentSummary(comp.newReceipt.id);
      expect(m2Pay!.status, ReceiptPaymentStatus.unpaid);
      expect(m2Pay.remainingBillRupiah, 1000000);

      // Member1's cash Rp700.000 became titipan, and Rp300.000 debt deduction reversed (debt back to Rp300.000).
      expect(
        await paymentRepo.getMemberDepositBalance(
          businessId: s.businessId,
          memberId: s.member1Id,
        ),
        700000,
      );
      expect(
        await paymentRepo.getMemberDebtBalance(
          businessId: s.businessId,
          memberId: s.member1Id,
        ),
        300000,
      );
    });

    test('UC-13-T1: cancelReceiptOnly cancels without replacement and moves paid cash to titipan', () async {
      final s = await seed();
      final r = await makeLockedReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityAId,
        memberId: s.member1Id,
        brutoGram: 50000,
        pricePerKg: 10000, // Rp500.000
      );
      await paymentRepo.payReceipt(
        receiptId: r.id,
        cashOrTransferRupiah: 500000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      await receiptRepo.cancelReceiptOnly(
        receiptId: r.id,
        reason: 'Nota ganda tidak jadi setor',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );

      final detail = await receiptRepo.getReceiptDetail(r.id);
      expect(detail!.receipt.status, ReceiptStatus.cancelled);
      expect(
        await paymentRepo.getMemberDepositBalance(
          businessId: s.businessId,
          memberId: s.member1Id,
        ),
        500000,
      );
    });

    test('UC-13-T3: getReceiptChain returns full chain across 2 consecutive corrections', () async {
      final s = await seed();
      final r1 = await makeLockedReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityAId,
        memberId: s.member1Id,
        brutoGram: 50000,
        pricePerKg: 10000,
      );
      final c1 = (await receiptRepo.correctMultipleReceipts(
        businessId: s.businessId,
        receiptIds: [r1.id],
        reason: 'Koreksi pertama',
        newPricePerKg: 11000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      )).single;
      final c2 = (await receiptRepo.correctMultipleReceipts(
        businessId: s.businessId,
        receiptIds: [c1.newReceipt.id],
        reason: 'Koreksi kedua',
        newPricePerKg: 12000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      )).single;

      final chain = await receiptRepo.getReceiptChain(r1.id);
      expect(chain.map((r) => r.id).toList(), [
        r1.id,
        c1.newReceipt.id,
        c2.newReceipt.id,
      ]);
      expect(chain[0].status, ReceiptStatus.cancelled);
      expect(chain[1].status, ReceiptStatus.cancelled);
      expect(chain[2].status, ReceiptStatus.locked);
    });

    test('UC-13-T5 & K4: bulk correction of 8 receipts creates 8 correction receipts atomically; failure rolls back all', () async {
      final s = await seed();
      final ids = <String>[];
      for (var i = 0; i < 8; i++) {
        final r = await makeLockedReceipt(
          businessId: s.businessId,
          locationId: s.locationId,
          qualityId: s.qualityAId,
          memberId: i.isEven ? s.member1Id : s.member2Id,
          brutoGram: (50 + i) * 1000,
          pricePerKg: 13000,
        );
        ids.add(r.id);
      }

      // First verify full rollback when the 5th receipt throws mid-transaction.
      await expectLater(
        receiptRepo.correctMultipleReceipts(
          businessId: s.businessId,
          receiptIds: ids,
          reason: 'Harga salah Rp13.000 seharusnya Rp14.000',
          newPricePerKg: 14000,
          actorAccountId: actorId,
          deviceCode: deviceCode,
          onBeforeEachForTest: (idx) async {
            if (idx == 4) throw StateError('Simulasi gagal di tengah');
          },
        ),
        throwsStateError,
      );
      for (final id in ids) {
        final d = await receiptRepo.getReceiptDetail(id);
        expect(d!.receipt.status, ReceiptStatus.locked);
      }

      // Now run cleanly for all 8 receipts (price change).
      final results = await receiptRepo.correctMultipleReceipts(
        businessId: s.businessId,
        receiptIds: ids,
        reason: 'Harga salah Rp13.000 seharusnya Rp14.000',
        newPricePerKg: 14000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      expect(results, hasLength(8));
      for (var i = 0; i < 8; i++) {
        final expectedKg = 50 + i;
        expect(results[i].oldTotalRupiah, expectedKg * 13000);
        expect(results[i].newTotalRupiah, expectedKg * 14000);
        expect(results[i].deltaRupiah, expectedKg * 1000);
      }

      // Also verify bulk weight correction on the new receipts.
      final newIds = results.map((r) => r.newReceipt.id).take(2).toList();
      final weightResults = await receiptRepo.correctMultipleReceipts(
        businessId: s.businessId,
        receiptIds: newIds,
        reason: 'Timbangan geser +1 kg',
        weightDeltaGram: -1000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      expect(weightResults, hasLength(2));
      expect(weightResults[0].newReceipt.totalNettoGram, 49000);
      expect(weightResults[1].newReceipt.totalNettoGram, 50000);
    });

    test('UC-13-T6 & K5: second correction on same receipt is rejected; offline paid-on-HP1 + cancelled-on-HP2 offers titipan', () async {
      final s = await seed();
      final r = await makeLockedReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityAId,
        memberId: s.member1Id,
        brutoGram: 50000,
        pricePerKg: 14000, // Rp700.000
      );

      // Device 1 creates & locks correction.
      final draft1 = await receiptRepo.createCorrectionDraft(
        oldReceiptId: r.id,
        reason: 'Koreksi HP 1',
        actorAccountId: actorId,
        deviceCode: 'HP01',
      );
      // Device 2 also drafted correction offline before knowing about HP01.
      final draft2 = await receiptRepo.createCorrectionDraft(
        oldReceiptId: r.id,
        reason: 'Koreksi HP 2',
        actorAccountId: actorId,
        deviceCode: 'HP02',
      );

      await receiptRepo.lockCorrectionReceipt(
        draftReceiptId: draft1.id,
        actorAccountId: actorId,
        deviceCode: 'HP01',
      );

      // Second correction rejected (K5) -> goes to Perlu tindakan (`kiriman_ditolak`).
      await expectLater(
        receiptRepo.lockCorrectionReceipt(
          draftReceiptId: draft2.id,
          actorAccountId: actorId,
          deviceCode: 'HP02',
        ),
        throwsA(isA<DuplicateCorrectionException>()),
      );

      const rejectedRepo = RejectedUploadRepository();
      await rejectedRepo.recordRejection(
        db,
        id: idGen.nextId(),
        createdAt: clock.nowIsoUtc(),
        createdBy: actorId,
        deviceCode: 'HP02',
        table: 'nota',
        rowId: draft2.id,
        payloadJson: '{"mengoreksi_nota_id":"${r.id}"}',
        reason: 'Nota asal sudah dikoreksi perangkat lain',
      );
      expect(await rejectedRepo.listOpen(db), hasLength(1));

      // Offline conflict: r2 paid on HP01, cancelled on HP02.
      final r2 = await makeLockedReceipt(
        businessId: s.businessId,
        locationId: s.locationId,
        qualityId: s.qualityAId,
        memberId: s.member1Id,
        brutoGram: 40000,
        pricePerKg: 10000, // Rp400.000
      );
      // HP02 cancels r2 offline (before HP01 payment synced).
      await receiptRepo.cancelReceiptOnly(
        receiptId: r2.id,
        reason: 'Batal dari HP 2',
        actorAccountId: actorId,
        deviceCode: 'HP02',
      );
      // HP01's offline payment arrives afterward -> accepted because cash left.
      await const CashLedger().writeEntry(
        db,
        id: idGen.nextId(),
        createdAt: '2026-12-28T09:10:00Z',
        createdBy: actorId,
        deviceCode: 'HP01',
        book: LedgerBook.collectorMember,
        type: LedgerEntryType.cashPayment,
        amount: 400000,
        source: LedgerSource.cash,
        businessId: s.businessId,
        memberId: s.member1Id,
        rootReceiptId: r2.rootReceiptId,
      );

      final orphaned = await receiptRepo.listOrphanedPaymentsOnCancelledReceipts(
        s.businessId,
      );
      expect(orphaned, hasLength(1));
      expect(orphaned.first.paidAmountRupiah, 400000);
      expect(orphaned.first.paymentDeviceCode, 'HP01');

      // Offer accepted: move orphaned payment into member titipan.
      await receiptRepo.convertOrphanedPaymentToDeposit(
        receiptId: r2.id,
        reason: 'Uang sudah diserahkan di HP01, dijadikan titipan',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      expect(
        await receiptRepo.listOrphanedPaymentsOnCancelledReceipts(s.businessId),
        isEmpty,
      );
      expect(
        await paymentRepo.getMemberDepositBalance(
          businessId: s.businessId,
          memberId: s.member1Id,
        ),
        400000,
      );
    });
  });

  group('UC-13: koreksi dari layar', () {
    Future<({String businessId, String member1Id, String member2Id, String receiptId})>
    lockedReceipt() async {
      final s = await seed();
      final session = await weighingRepo.openOrContinueSession(
        businessId: s.businessId,
        locationId: s.locationId,
        dateYmd: '2026-12-28',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final draft = await weighingRepo.createDraftReceipt(
        businessId: s.businessId,
        sessionId: session.id,
        memberId: s.member1Id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      // 100 kg - 5% = 95 kg x Rp14.000 = Rp1.330.000
      await weighingRepo.addWeighingItem(
        businessId: s.businessId,
        receiptId: draft.id,
        qualityId: s.qualityAId,
        brutoGram: 100000,
        deductions: const [
          DeductionInput(
            name: 'Air',
            method: DeductionMethod.percent,
            value: 500,
          ),
        ],
        pricePerKg: 14000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      final locked = await receiptRepo.lockReceipt(
        receiptId: draft.id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      await paymentRepo.payReceipt(
        receiptId: locked.id,
        cashOrTransferRupiah: 1330000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      return (
        businessId: s.businessId,
        member1Id: s.member1Id,
        member2Id: s.member2Id,
        receiptId: locked.id,
      );
    }

    test('berat baru menghitung ulang potongan persen dan lebih bayar', () async {
      final r = await lockedReceipt();
      final items = await weighingRepo.listWeighingItems(r.receiptId);
      final result = await receiptRepo.correctReceipt(
        receiptId: r.receiptId,
        reason: 'Salah baca timbangan',
        newBrutoGramByItemId: {items.single.id: 80000},
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      // 80 kg - 4 kg = 76 kg x Rp14.000 = Rp1.064.000
      expect(result.newTotalRupiah, 1064000);
      expect(result.overpaidRupiah, 266000);
      final fresh = await weighingRepo.listWeighingItems(result.newReceipt.id);
      expect(fresh.single.brutoGram, 80000);
      expect(fresh.single.deductionGram, 4000);
      expect(fresh.single.deductions.single.resultGram, 4000);
      final old = await weighingRepo.listWeighingItems(r.receiptId);
      expect(old.single.brutoGram, 100000);
    });

    test('K3: anggota diganti, uang lama menjadi titipan anggota lama', () async {
      final r = await lockedReceipt();
      final result = await receiptRepo.correctReceipt(
        receiptId: r.receiptId,
        reason: 'Salah pilih anggota',
        newMemberId: r.member2Id,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      );
      expect(result.newReceipt.memberId, r.member2Id);
      expect(result.unpaidShortfallRupiah, 1330000);
      expect(
        await paymentRepo.getMemberDepositBalance(
          businessId: r.businessId,
          memberId: r.member1Id,
        ),
        1330000,
      );
    });

    test('berat yang tidak masuk akal tidak meninggalkan draf', () async {
      final r = await lockedReceipt();
      final items = await weighingRepo.listWeighingItems(r.receiptId);
      await expectLater(
        receiptRepo.correctReceipt(
          receiptId: r.receiptId,
          reason: 'Salah',
          newBrutoGramByItemId: {items.single.id: 0},
          actorAccountId: actorId,
          deviceCode: deviceCode,
        ),
        throwsArgumentError,
      );
      final notas = await db.getAll('SELECT status FROM nota');
      expect(notas.map((n) => n['status']), ['terkunci']);
    });
  });
}
