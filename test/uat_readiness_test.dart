import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/debts/domain/debt_models.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/kasbon/data/kasbon_repository.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/remittances/data/remittance_repository.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';

class _SeqIdGenerator implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'uat-${++_n}';
}

/// Bugs found while preparing the UAT (30 December 2026). Each test failed
/// before its fix.
void main() {
  late PowerSyncDatabase db;
  late Directory tempDir;
  final clock = FixedClock(DateTime.utc(2026, 12, 28, 3));
  late WeighingRepository weighing;
  late ReceiptRepository receipts;
  late PaymentRepository payments;
  late DebtRepository debts;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bt_uat_');
    db = await openLocalDatabase(path: '${tempDir.path}/uat.db');
    final ids = _SeqIdGenerator();
    weighing = WeighingRepository(db: db, clock: clock, idGenerator: ids);
    receipts = ReceiptRepository(db: db, clock: clock, idGenerator: ids);
    payments = PaymentRepository(db: db, clock: clock, idGenerator: ids);
    debts = DebtRepository(db: db, clock: clock, idGenerator: ids);

    for (final sql in [
      "INSERT INTO bisnis (id, nama, komoditas, pemilik_akun_id, pembulatan_gram, boleh_ubah_potongan) VALUES ('biz', 'UD Maju', 'karet', 'acc', 0, 1)",
      "INSERT INTO tempat (id, bisnis_id, nama, aktif) VALUES ('loc', 'biz', 'Pasar', 1)",
      "INSERT INTO kualitas (id, bisnis_id, nama, aktif) VALUES ('q1', 'biz', 'Bagus', 1)",
      "INSERT INTO kualitas (id, bisnis_id, nama, aktif) VALUES ('q2', 'biz', 'Biasa', 1)",
      "INSERT INTO anggota (id, bisnis_id, nama, keadaan_utang, aktif) VALUES ('mem', 'biz', 'Darto', 'normal', 1)",
      "INSERT INTO sesi_timbang (id, bisnis_id, tempat_id, tanggal, status, dibuat_pada) VALUES ('ses', 'biz', 'loc', '2026-12-28', 'buka', '2026-12-28T01:00:00Z')",
      "INSERT INTO lahan (id, nama, komoditas, pemilik_akun_id, status) VALUES ('plot', 'Kebun Utara', 'karet', 'owner', 'aktif')",
      "INSERT INTO garapan (id, lahan_id, penggarap_akun_id, nama_penggarap, status, cara_upah) VALUES ('gar', 'plot', 'worker', 'Darto', 'aktif', 'bagi_hasil')",
      "INSERT INTO aturan_bagi (id, garapan_id, lahan_id, bagian_pemilik_bp, berlaku_dari, disetujui_pemilik_pada, disetujui_penggarap_pada) VALUES ('ab', 'gar', 'plot', 5000, '2026-01-01', 'x', 'x')",
    ]) {
      await db.execute(sql);
    }
  });

  tearDown(() async {
    await db.close();
    await tempDir.delete(recursive: true);
  });

  Future<void> addItem(
    String receiptId,
    int gram, {
    int? price = 10000,
    String quality = 'q1',
  }) => weighing.addWeighingItem(
    businessId: 'biz',
    receiptId: receiptId,
    qualityId: quality,
    brutoGram: gram,
    deductions: const [],
    pricePerKg: price,
    actorAccountId: 'acc',
    deviceCode: 'AAAA',
  );

  Future<String> draft() async => (await weighing.createDraftReceipt(
    businessId: 'biz',
    sessionId: 'ses',
    memberId: 'mem',
    actorAccountId: 'acc',
    deviceCode: 'AAAA',
  )).id;

  /// Locked receipt worth Rp1.000.000 (100 kg × Rp10.000).
  Future<String> lockedReceipt() async {
    final id = await draft();
    await addItem(id, 100000);
    await receipts.lockReceipt(
      receiptId: id,
      actorAccountId: 'acc',
      deviceCode: 'AAAA',
    );
    return id;
  }

  Future<void> giveDeposit(int amount) => debts.recordInstallment(
    businessId: 'biz',
    memberId: 'mem',
    paymentAmountRupiah: amount,
    excessAction: InstallmentExcessAction.storeAsDeposit,
    actorAccountId: 'acc',
    deviceCode: 'AAAA',
  );

  Future<int> deposit() =>
      debts.getDepositBalance(businessId: 'biz', memberId: 'mem');

  Future<int> count(String sql) async =>
      (await db.get('SELECT COUNT(*) AS n FROM $sql'))['n'] as int;

  test(
    'membatalkan nota yang dibayar titipan mengembalikan titipannya',
    () async {
      await giveDeposit(300000);
      final id = await lockedReceipt();
      await payments.payReceipt(
        receiptId: id,
        depositUsedRupiah: 300000,
        cashOrTransferRupiah: 200000,
        cashSource: LedgerSource.transfer,
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      );
      expect(await deposit(), 0);

      await receipts.cancelReceiptOnly(
        receiptId: id,
        reason: 'Salah catat',
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      );

      // Rp300.000 titipan lama + Rp200.000 yang sudah dibayar.
      expect(await deposit(), 500000);
      // UC-13: titipan memakai sumber yang sama dengan pembayarannya.
      expect(
        await count("buku_kas WHERE jenis = 'titipan' AND sumber = 'transfer'"),
        1,
      );
    },
  );

  test('isi harga dua kali bersamaan hanya menulis satu nilai_panen', () async {
    final id = await draft();
    await addItem(id, 100000, price: null);
    await receipts.lockReceiptWithoutPrice(
      receiptId: id,
      actorAccountId: 'acc',
      deviceCode: 'AAAA',
    );
    Future<void> fill() => receipts.fillPendingPrices(
      businessId: 'biz',
      receiptIds: [id],
      pricePerKgByQualityId: const {'q1': 10000},
      actorAccountId: 'acc',
      deviceCode: 'AAAA',
    );
    await Future.wait([fill(), fill()]);
    expect(await count("buku_kas WHERE jenis = 'nilai_panen'"), 1);
  });

  test('koreksi harga satu kualitas tidak mengubah kualitas lain', () async {
    final id = await draft();
    await addItem(id, 50000, price: 14000);
    await addItem(id, 10000, price: 9000, quality: 'q2');
    await receipts.lockReceipt(
      receiptId: id,
      actorAccountId: 'acc',
      deviceCode: 'AAAA',
    );
    final result = await receipts.correctMultipleReceipts(
      businessId: 'biz',
      receiptIds: [id],
      reason: 'Harga salah',
      newPricePerKgByQualityId: const {'q1': 15000},
      actorAccountId: 'acc',
      deviceCode: 'AAAA',
    );
    expect(result.single.newTotalRupiah, 750000 + 90000);
  });

  test('kebun yang dipindai ikut tersimpan pada nota harga menyusul', () async {
    final id = await draft();
    await addItem(id, 100000, price: null);
    await receipts.lockReceiptWithoutPrice(
      receiptId: id,
      plotAllocations: const [
        PlotAllocationInput(
          plotId: 'plot',
          tenancyId: 'gar',
          plotName: 'Kebun Utara',
          commodity: PlotCommodity.rubber,
          ownerShareBp: 5000,
          nettoGram: 100000,
        ),
      ],
      actorAccountId: 'acc',
      deviceCode: 'AAAA',
    );
    expect(await count("buku_kas WHERE jenis = 'bagian_pemilik'"), 0);
    await receipts.fillPendingPrices(
      businessId: 'biz',
      receiptIds: [id],
      pricePerKgByQualityId: const {'q1': 10000},
      actorAccountId: 'acc',
      deviceCode: 'AAAA',
    );
    final link = await db.get('SELECT * FROM nota_lahan');
    expect(link['bagian_pemilik'], 500000);
    expect(link['dihubungkan_susulan'], 0);
  });

  test(
    'lebih bayar pada nota yang dibayar titipan bisa diselesaikan',
    () async {
      await giveDeposit(1000000);
      final id = await lockedReceipt();
      await payments.payReceipt(
        receiptId: id,
        depositUsedRupiah: 1000000,
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      );
      final fixed = await receipts.correctMultipleReceipts(
        businessId: 'biz',
        receiptIds: [id],
        reason: 'Harga salah',
        newPricePerKg: 8000,
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      );
      final newId = fixed.single.newReceipt.id;
      await payments.resolveOverpaidReceipt(
        businessId: 'biz',
        receiptId: newId,
        action: OverpaymentAction.deposit,
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      );
      expect(await deposit(), 200000);
      expect(
        (await payments.getReceiptPaymentSummary(newId))!.remainingBillRupiah,
        0,
      );
    },
  );

  test(
    'bayar ganda jadi titipan tidak menghilangkan kelebihan yang lama',
    () async {
      final id = await lockedReceipt();
      await payments.payReceipt(
        receiptId: id,
        cashOrTransferRupiah: 1200000,
        overpaymentAction: OverpaymentAction.deposit,
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      );
      final group =
          (await db.get(
                "SELECT kelompok_bayar_id AS g FROM buku_kas WHERE jenis = 'bayar_tunai'",
              ))['g']
              as String;
      // Pembayaran kedua dari HP lain yang belum tahu nota sudah lunas.
      await db.writeTransaction(
        (tx) => const CashLedger().writeEntry(
          tx,
          id: 'dup',
          createdAt: clock.nowIsoUtc(),
          createdBy: 'acc',
          deviceCode: 'BBBB',
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.cashPayment,
          amount: 1000000,
          source: LedgerSource.cash,
          businessId: 'biz',
          memberId: 'mem',
          rootReceiptId: id,
        ),
      );
      await payments.resolveDuplicatePayment(
        businessId: 'biz',
        receiptId: id,
        targetPaymentGroupId: group,
        resolution: DuplicatePaymentResolution.bothPaidToDeposit,
        reason: '',
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      );
      // Uang keluar Rp2.200.000, nota Rp1.000.000.
      expect(await deposit(), 1200000);
    },
  );

  test(
    'dua timbangan bersamaan mendapat urutan berbeda dan total benar',
    () async {
      final id = await draft();
      await Future.wait([addItem(id, 50000), addItem(id, 40000)]);
      final items = await weighing.listWeighingItems(id);
      expect(items.map((i) => i.sequence).toSet(), {1, 2});
      expect((await weighing.getReceiptById(id))!.totalNettoGram, 90000);
    },
  );

  group('batas potong utang (R6) berlaku per nota, bukan per pembayaran', () {
    /// Rp1.330.000 (95 kg × Rp14.000), half of it the plot owner's.
    Future<String> sharedPlotReceipt() async {
      final id = await draft();
      await addItem(id, 95000, price: 14000);
      await receipts.lockReceiptWithPlots(
        receiptId: id,
        plotAllocations: const [
          PlotAllocationInput(
            plotId: 'plot',
            tenancyId: 'gar',
            plotName: 'Kebun Utara',
            commodity: PlotCommodity.rubber,
            ownerShareBp: 5000,
            nettoGram: 95000,
          ),
        ],
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      );
      await debts.recordNewDebt(
        businessId: 'biz',
        memberId: 'mem',
        amountRupiah: 1000000,
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      );
      return id;
    }

    Future<String> cut(String id, int amount) async =>
        (await payments.payReceipt(
          receiptId: id,
          debtDeductionRupiah: amount,
          actorAccountId: 'acc',
          deviceCode: 'AAAA',
        )).paymentGroupId;

    Future<int> limit(String id) async =>
        (await payments.getReceiptPaymentSummary(id))!.maxDebtDeductionRupiah;

    test('dibayar beberapa kali, lalu pembayaran pertama dibatalkan', () async {
      final id = await sharedPlotReceipt();
      expect(await limit(id), 665000);
      final first = await cut(id, 400000);
      expect(await limit(id), 265000);
      await expectLater(
        cut(id, 265001),
        throwsA(isA<DebtDeductionLimitExceededException>()),
      );
      await payments.cancelPaymentGroup(
        businessId: 'biz',
        paymentGroupOrRowId: first,
        reason: 'Salah',
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      );
      expect(await limit(id), 665000);
      await cut(id, 665000);
      expect(await limit(id), 0);
    });

    test('bayar beberapa nota memakai sisa batas yang sama', () async {
      final id = await sharedPlotReceipt();
      await cut(id, 400000);
      Future<void> payMany({Map<String, int> cuts = const {}}) =>
          payments.payMultipleReceipts(
            businessId: 'biz',
            memberId: 'mem',
            receiptIds: [id],
            cashOrTransferRupiah: 0,
            debtDeductionPerReceipt: cuts,
            autoApplyDebtDeduction: true,
            actorAccountId: 'acc',
            deviceCode: 'AAAA',
          );
      await expectLater(
        payMany(cuts: {id: 265001}),
        throwsA(isA<DebtDeductionLimitExceededException>()),
      );
      await payMany();
      expect(
        await debts.getDebtBalance(businessId: 'biz', memberId: 'mem'),
        1000000 - 665000,
      );
    });
  });

  test('draf koreksi tidak bisa dikunci sebagai nota biasa', () async {
    final id = await lockedReceipt();
    final fix = await receipts.createCorrectionDraft(
      oldReceiptId: id,
      reason: 'Salah',
      actorAccountId: 'acc',
      deviceCode: 'AAAA',
    );
    await expectLater(
      receipts.lockReceipt(
        receiptId: fix.id,
        actorAccountId: 'acc',
        deviceCode: 'AAAA',
      ),
      throwsStateError,
    );
  });

  group('ketuk dua kali hanya menulis buku_kas sekali:', () {
    Future<void> twice(Future<void> Function() action) async {
      Future<void> quiet() async {
        try {
          await action();
        } on Object catch (_) {
          // Ketukan kedua boleh ditolak; yang diuji adalah isi buku_kas.
        }
      }

      await Future.wait([quiet(), quiet()]);
    }

    test('pemilik menerima setoran', () async {
      await db.execute(
        "INSERT INTO setoran (id, dibuat_pada, lahan_id, garapan_id, pengirim, jumlah, untuk_pinjaman, cara, status) VALUES ('st', '2026-12-28', 'plot', 'gar', 'penggarap', 500000, 0, 'tunai', 'dikirim')",
      );
      final repo = RemittanceRepository(
        db: db,
        clock: clock,
        idGenerator: _SeqIdGenerator(),
      );
      await twice(
        () => repo.confirmRemittanceReceived(
          remittanceId: 'st',
          actorAccountId: 'owner',
          deviceCode: 'AAAA',
        ),
      );
      expect(await count("buku_kas WHERE jenis = 'setoran_diterima'"), 1);
    });

    test(
      'penggarap menerima uang kasbon, lalu pemilik menganggap lunas',
      () async {
        await db.execute(
          "INSERT INTO kasbon (id, dibuat_pada, pihak, lahan_id, garapan_id, diajukan_oleh, saldo_awal, jumlah_diminta, jumlah_disetujui, status) VALUES ('kb', '2026-12-28', 'pemilik_lahan', 'plot', 'gar', 'peminjam', 0, 400000, 400000, 'diserahkan')",
        );
        final repo = KasbonRepository(
          db: db,
          clock: clock,
          idGenerator: _SeqIdGenerator(),
        );
        await twice(
          () => repo.confirmReceived(
            kasbonId: 'kb',
            actorAccountId: 'worker',
            deviceCode: 'AAAA',
          ),
        );
        expect(await repo.getPlotKasbonBalance('gar'), 400000);
        await twice(
          () => repo.forgiveKasbon(
            tenancyId: 'gar',
            amountRupiah: 400000,
            reason: 'Bonus',
            actorAccountId: 'owner',
            deviceCode: 'AAAA',
          ),
        );
        expect(await repo.getPlotKasbonBalance('gar'), 0);
      },
    );

    test('pemilik menyetujui biaya', () async {
      await db.execute(
        "INSERT INTO biaya_kebun (id, dibuat_pada, dibuat_oleh, lahan_id, garapan_id, jenis, jumlah, porsi_pemilik_bp, dibayar_oleh, tanggal_bayar, golongan) VALUES ('by', '2026-12-28', 'worker', 'plot', 'gar', 'Pupuk', 200000, 10000, 'penggarap', '2026-12-28', 'operasional')",
      );
      final repo = ExpenseRepository(
        db: db,
        clock: clock,
        idGenerator: _SeqIdGenerator(),
      );
      await twice(
        () => repo.approveExpense(
          expenseId: 'by',
          actorAccountId: 'owner',
          deviceCode: 'AAAA',
        ),
      );
      expect(await count("buku_kas WHERE jenis = 'penggantian'"), 1);
    });
  });
}
