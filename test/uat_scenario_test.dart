import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_reports/data/collector_report_repository.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/deductions/data/deduction_repository.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:bukutimbang/features/prices/data/price_repository.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// One minute passes on every read, so receipts have a real order.
class _TickingClock implements Clock {
  DateTime _now = DateTime.utc(2026, 12, 28, 3);
  @override
  DateTime nowUtc() => _now = _now.add(const Duration(minutes: 1));

  @override
  String nowIsoUtc() => nowUtc().toIso8601String();
}

/// The UAT document's numbers, in order, on one real local database.
void main() {
  test('skenario UAT pengepul a sampai i', () async {
    const acc = 'acc';
    const code = 'K7QD';
    const today = '2026-12-28';
    final dir = await Directory.systemTemp.createTemp('bt_scenario_');
    final db = await openLocalDatabase(path: '${dir.path}/s.db');
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
    final clock = _TickingClock();
    const ids = UuidIdGenerator();
    final weighing = WeighingRepository(db: db, clock: clock, idGenerator: ids);
    final receipts = ReceiptRepository(db: db, clock: clock, idGenerator: ids);
    final payments = PaymentRepository(db: db, clock: clock, idGenerator: ids);
    final debts = DebtRepository(db: db, clock: clock, idGenerator: ids);
    final members = MemberRepository(db: db, clock: clock, idGenerator: ids);
    final rules = DeductionRepository(db: db, clock: clock, idGenerator: ids);
    final reports = CollectorReportRepository(db);

    final biz =
        (await BusinessRepository(
              db: db,
              clock: clock,
              idGenerator: ids,
            ).createBusinessWithDefaults(
              ownerAccountId: acc,
              deviceCode: code,
              businessName: 'UD Uji',
              commodity: Commodity.rubber,
              firstLocationName: 'Pasar',
            ))
            .id;
    final loc = (await db.get('SELECT id FROM tempat'))['id'] as String;
    final quality = (await db.get('SELECT id FROM kualitas'))['id'] as String;

    Future<String> member(String name) async => (await members.createMember(
      businessId: biz,
      name: name,
      actorAccountId: acc,
      deviceCode: code,
    )).id;
    final darto = await member('Darto');
    final budi = await member('Budi');
    final sari = await member('Sari');

    final price = await PriceRepository(db: db, clock: clock, idGenerator: ids)
        .savePricePlans(
          businessId: biz,
          locationId: null,
          validFrom: today,
          validUntil: today,
          qualityPrices: [
            QualityPriceInput(qualityId: quality, pricePerKg: 14000),
          ],
          actorAccountId: acc,
          deviceCode: code,
        );
    expect(price.single.pricePerKg, 14000);
    for (final (memberId, bp) in [(null, 500), (budi, 300)]) {
      await rules.saveRule(
        businessId: biz,
        memberId: memberId,
        name: 'Air',
        method: DeductionMethod.percent,
        value: bp,
        validFrom: today,
        actorAccountId: acc,
        deviceCode: code,
      );
    }
    final session = await weighing.openOrContinueSession(
      businessId: biz,
      locationId: loc,
      dateYmd: today,
      actorAccountId: acc,
      deviceCode: code,
    );

    /// Weighs and locks one receipt with the deduction rules in force.
    Future<String> weigh(
      String memberId,
      List<int> grams, {
      bool priced = true,
    }) async {
      final id = (await weighing.createDraftReceipt(
        businessId: biz,
        sessionId: session.id,
        memberId: memberId,
        actorAccountId: acc,
        deviceCode: code,
      )).id;
      final deductions = await rules.resolveRulesForWeighing(
        businessId: biz,
        dateYmd: today,
        locationId: loc,
        qualityId: quality,
        memberId: memberId,
      );
      for (final gram in grams) {
        await weighing.addWeighingItem(
          businessId: biz,
          receiptId: id,
          qualityId: quality,
          brutoGram: gram,
          deductions: deductions.map(DeductionInput.fromRule).toList(),
          pricePerKg: priced ? 14000 : null,
          actorAccountId: acc,
          deviceCode: code,
        );
      }
      await (priced ? receipts.lockReceipt : receipts.lockReceiptWithoutPrice)(
        receiptId: id,
        actorAccountId: acc,
        deviceCode: code,
      );
      return id;
    }

    Future<ReceiptPaymentSummary> bill(String id) async =>
        (await payments.getReceiptPaymentSummary(id))!;
    Future<int> debt(String m) =>
        debts.getDebtBalance(businessId: biz, memberId: m);
    Future<int> deposit(String m) =>
        debts.getDepositBalance(businessId: biz, memberId: m);

    // a. Weigh and lock.
    final d1 = await weigh(darto, [52400, 47600]);
    expect((await bill(d1)).totalNettoGram, 95000, reason: 'a netto');
    expect((await bill(d1)).totalValueRupiah, 1330000, reason: 'a nilai');

    // b. Debt and instalment.
    await debts.recordNewDebt(
      businessId: biz,
      memberId: darto,
      amountRupiah: 500000,
      actorAccountId: acc,
      deviceCode: code,
    );
    await debts.recordInstallment(
      businessId: biz,
      memberId: darto,
      paymentAmountRupiah: 200000,
      actorAccountId: acc,
      deviceCode: code,
    );
    expect(await debt(darto), 300000, reason: 'b utang');

    // c. Pay with a debt deduction, then cancel that payment.
    final paid = await payments.payReceipt(
      receiptId: d1,
      debtDeductionRupiah: 300000,
      cashOrTransferRupiah: 1030000,
      actorAccountId: acc,
      deviceCode: code,
    );
    expect((await bill(d1)).status, ReceiptPaymentStatus.paid, reason: 'c');
    expect(await debt(darto), 0, reason: 'c utang');
    await payments.cancelPaymentGroup(
      businessId: biz,
      paymentGroupOrRowId: paid.paymentGroupId,
      reason: 'Salah catat',
      actorAccountId: acc,
      deviceCode: code,
    );
    expect((await bill(d1)).status, ReceiptPaymentStatus.unpaid, reason: 'c');
    expect(await debt(darto), 300000, reason: 'c utang kembali');

    // d. Overpay in cash; the excess becomes a deposit.
    await payments.payReceipt(
      receiptId: d1,
      cashOrTransferRupiah: 1430000,
      overpaymentAction: OverpaymentAction.deposit,
      actorAccountId: acc,
      deviceCode: code,
    );
    expect((await bill(d1)).status, ReceiptPaymentStatus.paid, reason: 'd');
    expect(await deposit(darto), 100000, reason: 'd titipan');

    // e. Correct the price after payment.
    final fixed = (await receipts.correctMultipleReceipts(
      businessId: biz,
      receiptIds: [d1],
      reason: 'Harga salah',
      newPricePerKgByQualityId: {quality: 13000},
      actorAccountId: acc,
      deviceCode: code,
    )).single;
    expect(fixed.newTotalRupiah, 1235000, reason: 'e nilai');
    expect(fixed.overpaidRupiah, 95000, reason: 'e lebih bayar');
    await payments.resolveOverpaidReceipt(
      businessId: biz,
      receiptId: fixed.newReceipt.id,
      action: OverpaymentAction.deposit,
      actorAccountId: acc,
      deviceCode: code,
    );
    expect(await deposit(darto), 195000, reason: 'e titipan');

    // f. One payment over two receipts, oldest first.
    final b1 = await weigh(budi, [100000]);
    final b2 = await weigh(budi, [50000]);
    expect((await bill(b1)).totalValueRupiah, 1358000, reason: 'f 1');
    expect((await bill(b2)).totalValueRupiah, 679000, reason: 'f 2');
    await payments.payMultipleReceipts(
      businessId: biz,
      memberId: budi,
      receiptIds: [b2, b1],
      cashOrTransferRupiah: 1500000,
      actorAccountId: acc,
      deviceCode: code,
    );
    expect((await bill(b1)).remainingBillRupiah, 0, reason: 'f sisa 1');
    expect((await bill(b2)).remainingBillRupiah, 537000, reason: 'f sisa 2');

    // g. Price filled in later, after an advance.
    final s1 = await weigh(sari, [52400, 47600], priced: false);
    await receipts.recordAdvancePayment(
      receiptId: s1,
      amountRupiah: 500000,
      actorAccountId: acc,
      deviceCode: code,
    );
    await receipts.fillPendingPrices(
      businessId: biz,
      receiptIds: [s1],
      pricePerKgByQualityId: {quality: 14000},
      actorAccountId: acc,
      deviceCode: code,
    );
    expect((await bill(s1)).totalValueRupiah, 1330000, reason: 'g nilai');
    expect((await bill(s1)).remainingBillRupiah, 830000, reason: 'g sisa');

    // h. Today's recap counts the corrected receipt once.
    final recap = await reports.loadRecap(
      businessId: biz,
      startYmd: today,
      endYmd: today,
    );
    expect(recap.totalNettoGram, 335500, reason: 'h netto');
    expect(recap.totalValueRupiah, 4602000, reason: 'h nilai');
    expect(
      {
        for (final u in await reports.listUnpaidReceipts(biz))
          u.memberName: u.unpaidRupiah,
      },
      {'Budi': 537000, 'Sari': 830000},
      reason: 'h belum dibayar',
    );

    // i. Pay from the deposit, then cancel the receipt.
    final d2 = await weigh(darto, [20000]);
    expect((await bill(d2)).totalNettoGram, 19000, reason: 'i netto');
    expect((await bill(d2)).totalValueRupiah, 266000, reason: 'i nilai');
    await payments.payReceipt(
      receiptId: d2,
      depositUsedRupiah: 195000,
      cashOrTransferRupiah: 71000,
      cashSource: LedgerSource.cash,
      actorAccountId: acc,
      deviceCode: code,
    );
    expect((await bill(d2)).status, ReceiptPaymentStatus.paid, reason: 'i');
    expect(await deposit(darto), 0, reason: 'i titipan terpakai');
    await receipts.cancelReceiptOnly(
      receiptId: d2,
      reason: 'Salah timbang',
      actorAccountId: acc,
      deviceCode: code,
    );
    expect(await deposit(darto), 266000, reason: 'i titipan kembali');
  });
}
