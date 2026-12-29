import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/debts/domain/debt_models.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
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
  late DebtRepository debtRepo;
  late PaymentRepository paymentRepo;

  const actorId = 'acc-collector';
  const deviceCode = 'K7QD';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_uc11_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'uc11.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
    idGen = SequenceIdGenerator();
    businessRepo = BusinessRepository(db: db, clock: clock, idGenerator: idGen);
    memberRepo = MemberRepository(db: db, clock: clock, idGenerator: idGen);
    weighingRepo = WeighingRepository(db: db, clock: clock, idGenerator: idGen);
    receiptRepo = ReceiptRepository(db: db, clock: clock, idGenerator: idGen);
    debtRepo = DebtRepository(db: db, clock: clock, idGenerator: idGen);
    paymentRepo = PaymentRepository(db: db, clock: clock, idGenerator: idGen);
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
      String qualityId,
      String memberId,
    })
  >
  seedBusinessAndMember() async {
    final biz = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );
    final locs = await businessRepo.listLocations(biz.id);
    final quals = await businessRepo.listQualities(biz.id);
    final member = await memberRepo.createMember(
      businessId: biz.id,
      name: 'Pak Darto',
      whatsappNumber: '081234567890',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    return (
      businessId: biz.id,
      locationId: locs.first.id,
      qualityId: quals.first.id,
      memberId: member.id,
    );
  }

  Future<String> createLockedReceipt({
    required String businessId,
    required String locationId,
    required String qualityId,
    required String memberId,
    required int brutoGram,
    required int pricePerKg,
    String sessionDateYmd = '2026-12-28',
    int? ownerShareRupiah,
  }) async {
    final session = await weighingRepo.openOrContinueSession(
      businessId: businessId,
      locationId: locationId,
      dateYmd: sessionDateYmd,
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
    final locked = await receiptRepo.lockReceipt(
      receiptId: draft.id,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    if (ownerShareRupiah != null && ownerShareRupiah > 0) {
      await db.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, nota_id, tanggal, nama_pengepul,
          netto_gram, kg_perkiraan, penyesuaian, nilai,
          bagian_pemilik, bagian_penggarap, label_sumber,
          pihak_sama, dihubungkan_susulan
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 0, ?, ?, ?, 'dari_pengepul', 0, 0)
        ''',
        [
          idGen.nextId(),
          clock.nowIsoUtc(),
          actorId,
          deviceCode,
          'lahan-1',
          'garapan-1',
          locked.id,
          sessionDateYmd,
          'Timbangan Karet',
          locked.totalNettoGram,
          locked.totalValueRupiah,
          ownerShareRupiah,
          (locked.totalValueRupiah ?? 0) - ownerShareRupiah,
        ],
      );
    }

    return locked.id;
  }

  test('UC-11-T2 & K1: receipt Rp1.330.000 + debt Rp300.000 -> full debt cut + Rp1.030.000 cash -> debt 0, paid', () async {
    final seed = await seedBusinessAndMember();
    await debtRepo.recordNewDebt(
      businessId: seed.businessId,
      memberId: seed.memberId,
      amountRupiah: 300000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final receiptId = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 95000,
      pricePerKg: 14000, // Rp1.330.000
    );

    final result = await paymentRepo.payReceipt(
      receiptId: receiptId,
      debtDeductionRupiah: 300000,
      cashOrTransferRupiah: 1030000,
      receiverOrNote: 'Diterima istri Pak Darto',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    expect(result.plan.sisaAkhirNota, 0);
    final summary = await paymentRepo.getReceiptPaymentSummary(receiptId);
    expect(summary!.status, ReceiptPaymentStatus.paid);
    expect(summary.remainingBillRupiah, 0);
    expect(summary.memberDebtBalanceRupiah, 0);
    expect(summary.paymentGroups.single.note, 'Diterima istri Pak Darto');
  });

  test('UC-11-T2 & K2: share-crop 50% receipt Rp1.330.000 with debt Rp1.000.000 caps debt cut at Rp665.000', () async {
    final seed = await seedBusinessAndMember();
    await debtRepo.recordNewDebt(
      businessId: seed.businessId,
      memberId: seed.memberId,
      amountRupiah: 1000000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final receiptId = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 95000,
      pricePerKg: 14000,
      ownerShareRupiah: 665000,
    );

    final summary = await paymentRepo.getReceiptPaymentSummary(receiptId);
    expect(summary!.maxDebtDeductionRupiah, 665000);

    await expectLater(
      paymentRepo.payReceipt(
        receiptId: receiptId,
        debtDeductionRupiah: 700000,
        cashOrTransferRupiah: 630000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      ),
      throwsA(isA<DebtDeductionLimitExceededException>()),
    );
  });

  test('UC-11-T2 & K3: overpayment Rp1.100.000 on Rp1.000.000 bill -> paid + Rp100.000 deposit, usable on next receipt', () async {
    final seed = await seedBusinessAndMember();
    final receipt1 = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 100000,
      pricePerKg: 10000, // Rp1.000.000
    );

    await paymentRepo.payReceipt(
      receiptId: receipt1,
      cashOrTransferRupiah: 1100000,
      overpaymentAction: OverpaymentAction.deposit,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final s1 = await paymentRepo.getReceiptPaymentSummary(receipt1);
    expect(s1!.status, ReceiptPaymentStatus.paid);
    expect(s1.remainingBillRupiah, 0);
    expect(s1.memberDepositBalanceRupiah, 100000);

    // Use that Rp100.000 deposit on a second receipt worth Rp500.000.
    final receipt2 = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 50000,
      pricePerKg: 10000,
      sessionDateYmd: '2026-12-29',
    );

    await paymentRepo.payReceipt(
      receiptId: receipt2,
      depositUsedRupiah: 100000,
      cashOrTransferRupiah: 400000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final s2 = await paymentRepo.getReceiptPaymentSummary(receipt2);
    expect(s2!.status, ReceiptPaymentStatus.paid);
    expect(s2.memberDepositBalanceRupiah, 0);
  });

  test('UC-11-T2: overpayment chosen as member debt increases debt balance and settles receipt', () async {
    final seed = await seedBusinessAndMember();
    final receiptId = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 100000,
      pricePerKg: 10000,
    );

    await paymentRepo.payReceipt(
      receiptId: receiptId,
      cashOrTransferRupiah: 1150000,
      overpaymentAction: OverpaymentAction.memberDebt,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final summary = await paymentRepo.getReceiptPaymentSummary(receiptId);
    expect(summary!.status, ReceiptPaymentStatus.paid);
    expect(summary.memberDebtBalanceRupiah, 150000);
  });

  test('UC-11-T2: cash rounding down and up within Rp1.000 settles receipt cleanly', () async {
    final seed = await seedBusinessAndMember();
    // Rp500.300 -> pay Rp500.000 + pembulatan_turun Rp300 -> lunas.
    final r1 = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 50030,
      pricePerKg: 10000, // Rp500.300
    );
    await paymentRepo.payReceipt(
      receiptId: r1,
      cashOrTransferRupiah: 500000,
      roundingDownRupiah: 300,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(
      (await paymentRepo.getReceiptPaymentSummary(r1))!.status,
      ReceiptPaymentStatus.paid,
    );

    // Rp499.700 -> pay Rp500.000 + pembulatan_naik Rp300 -> lunas.
    final r2 = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 49970,
      pricePerKg: 10000, // Rp499.700
      sessionDateYmd: '2026-12-29',
    );
    await paymentRepo.payReceipt(
      receiptId: r2,
      cashOrTransferRupiah: 500000,
      roundingUpRupiah: 300,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(
      (await paymentRepo.getReceiptPaymentSummary(r2))!.status,
      ReceiptPaymentStatus.paid,
    );
  });

  test('UC-11-T4: two offline devices paying same receipt triggers duplicate alert; supports both resolutions', () async {
    final seed = await seedBusinessAndMember();
    final r1 = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 100000,
      pricePerKg: 10000, // Rp1.000.000
    );

    // Simulate two different devices paying the same receipt offline.
    const ledger = CashLedger();
    await ledger.writeEntry(
      db,
      id: idGen.nextId(),
      createdAt: '2026-12-28T09:00:00Z',
      createdBy: actorId,
      deviceCode: 'HP01',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.cashPayment,
      amount: 1000000,
      source: LedgerSource.cash,
      businessId: seed.businessId,
      memberId: seed.memberId,
      rootReceiptId: r1,
      paymentGroupId: 'grp-hp1',
    );
    await ledger.writeEntry(
      db,
      id: idGen.nextId(),
      createdAt: '2026-12-28T09:05:00Z',
      createdBy: actorId,
      deviceCode: 'HP02',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.cashPayment,
      amount: 1000000,
      source: LedgerSource.cash,
      businessId: seed.businessId,
      memberId: seed.memberId,
      rootReceiptId: r1,
      paymentGroupId: 'grp-hp2',
    );

    final alerts = await paymentRepo.listDuplicatePaymentAlerts(seed.businessId);
    expect(alerts, hasLength(1));
    expect(alerts.first.overpaidRupiah, 1000000);
    expect(alerts.first.deviceCodes, ['HP01', 'HP02']);

    // Resolution 1: "memang dibayar dua kali" -> becomes titipan Rp1.000.000.
    await paymentRepo.resolveDuplicatePayment(
      businessId: seed.businessId,
      receiptId: r1,
      targetPaymentGroupId: 'grp-hp2',
      resolution: DuplicatePaymentResolution.bothPaidToDeposit,
      reason: 'Memang dibayar dua kali',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final afterDeposit = await paymentRepo.getReceiptPaymentSummary(r1);
    expect(afterDeposit!.status, ReceiptPaymentStatus.paid);
    expect(afterDeposit.remainingBillRupiah, 0);
    expect(afterDeposit.memberDepositBalanceRupiah, 1000000);
    expect(afterDeposit.duplicateAlert, isNull);

    // Resolution 2 on a second receipt: "tercatat dua kali" -> reversal only.
    final r2 = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 50000,
      pricePerKg: 10000, // Rp500.000
      sessionDateYmd: '2026-12-29',
    );
    await ledger.writeEntry(
      db,
      id: idGen.nextId(),
      createdAt: '2026-12-29T09:00:00Z',
      createdBy: actorId,
      deviceCode: 'HP01',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.cashPayment,
      amount: 500000,
      source: LedgerSource.cash,
      businessId: seed.businessId,
      memberId: seed.memberId,
      rootReceiptId: r2,
      paymentGroupId: 'grp-r2-1',
    );
    await ledger.writeEntry(
      db,
      id: idGen.nextId(),
      createdAt: '2026-12-29T09:05:00Z',
      createdBy: actorId,
      deviceCode: 'HP02',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.cashPayment,
      amount: 500000,
      source: LedgerSource.cash,
      businessId: seed.businessId,
      memberId: seed.memberId,
      rootReceiptId: r2,
      paymentGroupId: 'grp-r2-2',
    );

    await paymentRepo.resolveDuplicatePayment(
      businessId: seed.businessId,
      receiptId: r2,
      targetPaymentGroupId: 'grp-r2-2',
      resolution: DuplicatePaymentResolution.recordedTwiceReverse,
      reason: 'Tercatat dua kali',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final afterRev = await paymentRepo.getReceiptPaymentSummary(r2);
    expect(afterRev!.status, ReceiptPaymentStatus.paid);
    expect(afterRev.remainingBillRupiah, 0);
    // Deposit unchanged from first receipt.
    expect(afterRev.memberDepositBalanceRupiah, 1000000);
  });

  test('UC-11-T5 & K4: multi-receipt payment allocates oldest-first, shares kelompok_bayar_id, and enforces R6 per receipt', () async {
    final seed = await seedBusinessAndMember();
    // Receipt 1 (older): Rp500.000
    final r1 = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 50000,
      pricePerKg: 10000,
      sessionDateYmd: '2026-12-27',
    );
    // Receipt 2 (newer): Rp700.000
    final r2 = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 70000,
      pricePerKg: 10000,
      sessionDateYmd: '2026-12-28',
    );

    // Pay Rp1.000.000 across both (passed out of order to verify oldest-first sorting).
    final multi = await paymentRepo.payMultipleReceipts(
      businessId: seed.businessId,
      memberId: seed.memberId,
      receiptIds: [r2, r1],
      cashOrTransferRupiah: 1000000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final s1 = await paymentRepo.getReceiptPaymentSummary(r1);
    final s2 = await paymentRepo.getReceiptPaymentSummary(r2);
    expect(s1!.status, ReceiptPaymentStatus.paid);
    expect(s1.remainingBillRupiah, 0);
    expect(s2!.status, ReceiptPaymentStatus.partial);
    expect(s2.remainingBillRupiah, 200000);

    // Verify all rows share one `kelompok_bayar_id`.
    final groupRows = await db.getAll(
      'SELECT nota_akar_id FROM buku_kas WHERE kelompok_bayar_id = ?',
      [multi.paymentGroupId],
    );
    expect(groupRows, hasLength(2));

    // Also test multi-receipt with a share-crop receipt enforcing R6 per receipt.
    await debtRepo.recordNewDebt(
      businessId: seed.businessId,
      memberId: seed.memberId,
      amountRupiah: 800000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final r3 = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 100000,
      pricePerKg: 10000, // Rp1.000.000; 50% owner share = Rp500.000
      sessionDateYmd: '2026-12-29',
      ownerShareRupiah: 500000,
    );

    final multiWithShare = await paymentRepo.payMultipleReceipts(
      businessId: seed.businessId,
      memberId: seed.memberId,
      receiptIds: [r2, r3],
      cashOrTransferRupiah: 500000,
      autoApplyDebtDeduction: true,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    // r2 remaining Rp200.000 -> R6 = min(800k, 200k, 700k) = 200k debt cut.
    // r3 remaining Rp1.000.000, owner share Rp500.000 -> R6 = min(600k, 1M, 500k) = 500k debt cut + 500k cash!
    expect(multiWithShare.plan.items[0].debtDeductionRupiah, 200000);
    expect(multiWithShare.plan.items[1].debtDeductionRupiah, 500000);
    expect(multiWithShare.plan.items[1].cashAppliedRupiah, 500000);
    expect(
      await paymentRepo.getMemberDebtBalance(
        businessId: seed.businessId,
        memberId: seed.memberId,
      ),
      100000, // 800k - 200k - 500k
    );
  });

  test('UC-11-T6 & K5: cancelling single and multi-receipt payments reverses all rows together and blocks double cancellation', () async {
    final seed = await seedBusinessAndMember();
    await debtRepo.recordNewDebt(
      businessId: seed.businessId,
      memberId: seed.memberId,
      amountRupiah: 300000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final receiptId = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 95000,
      pricePerKg: 14000, // Rp1.330.000
    );

    final paid = await paymentRepo.payReceipt(
      receiptId: receiptId,
      debtDeductionRupiah: 300000,
      cashOrTransferRupiah: 1030000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    // Cancel payment (K5).
    final revCount = await paymentRepo.cancelPaymentGroup(
      businessId: seed.businessId,
      paymentGroupOrRowId: paid.paymentGroupId,
      reason: 'Transfer gagal',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(revCount, 2); // Both bayar_tunai and potong_utang reversed.

    final afterCancel = await paymentRepo.getReceiptPaymentSummary(receiptId);
    expect(afterCancel!.status, ReceiptPaymentStatus.unpaid);
    expect(afterCancel.remainingBillRupiah, 1330000);
    expect(afterCancel.memberDebtBalanceRupiah, 300000);
    // Old rows remain visible as cancelled.
    expect(afterCancel.paymentGroups, hasLength(1));
    expect(afterCancel.paymentGroups.first.isCancelled, isTrue);

    // Attempting to cancel twice is rejected.
    await expectLater(
      paymentRepo.cancelPaymentGroup(
        businessId: seed.businessId,
        paymentGroupOrRowId: paid.paymentGroupId,
        reason: 'Coba lagi',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      ),
      throwsA(isA<AlreadyReversedException>()),
    );

    // Also test cancelling a multi-receipt payment group restores both receipts.
    final r2 = await createLockedReceipt(
      businessId: seed.businessId,
      locationId: seed.locationId,
      qualityId: seed.qualityId,
      memberId: seed.memberId,
      brutoGram: 50000,
      pricePerKg: 10000,
      sessionDateYmd: '2026-12-29',
    );
    final multi = await paymentRepo.payMultipleReceipts(
      businessId: seed.businessId,
      memberId: seed.memberId,
      receiptIds: [receiptId, r2],
      cashOrTransferRupiah: 1830000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    await paymentRepo.cancelPaymentGroup(
      businessId: seed.businessId,
      paymentGroupOrRowId: multi.paymentGroupId,
      reason: 'Salah anggota',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(
      (await paymentRepo.getReceiptPaymentSummary(receiptId))!.remainingBillRupiah,
      1330000,
    );
    expect(
      (await paymentRepo.getReceiptPaymentSummary(r2))!.remainingBillRupiah,
      500000,
    );
  });
}
