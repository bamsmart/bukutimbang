import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/factory_sales/data/factory_sales_repository.dart';
import 'package:bukutimbang/features/factory_sales/domain/profit_calculator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FixedClock implements Clock {
  final DateTime utc;
  const _FixedClock(this.utc);

  @override
  DateTime nowUtc() => utc;

  @override
  String nowIsoUtc() => utc.toIso8601String();
}

class _SeqIdGenerator implements IdGenerator {
  int _n = 0;

  @override
  String nextId() {
    _n++;
    return '00000000-0000-4000-8001-${_n.toString().padLeft(12, '0')}';
  }
}

void main() {
  group('UC-27-T2: HitungLaba (pure integer profit calculations)', () {
    const calc = HitungLaba();

    test('K1: buy 1000 kg for Rp14.000.000, accepted 970 kg @ Rp15.500, expense Rp300.000 -> shrinkage 30 kg, profit Rp735.000', () {
      final result = calc.calculate(
        factoryAcceptedGram: 970000,
        salePricePerKg: 15500,
        allocations: const [
          SessionSaleAllocation(
            sessionId: 's1',
            soldGram: 1000000,
            sessionTotalNettoGram: 1000000,
            sessionTotalBuyValueRupiah: 14000000,
          ),
        ],
        expensesRupiah: const [300000],
      );

      expect(result.boughtGram, 1000000);
      expect(result.factoryAcceptedGram, 970000);
      expect(result.shrinkageGram, 30000); // 30 kg
      expect(result.saleValueRupiah, 15035000);
      expect(result.weightedBuyCostRupiah, 14000000);
      expect(result.totalExpensesRupiah, 300000);
      expect(result.profitRupiah, 735000);
      expect(result.isLoss, isFalse);
      expect(result.isProvisional, isFalse);
    });

    test('handles loss (negative profit) accurately', () {
      final result = calc.calculate(
        factoryAcceptedGram: 900000,
        salePricePerKg: 14000,
        allocations: const [
          SessionSaleAllocation(
            sessionId: 's1',
            soldGram: 1000000,
            sessionTotalNettoGram: 1000000,
            sessionTotalBuyValueRupiah: 14000000,
          ),
        ],
        expensesRupiah: const [250000],
      );

      // 900 * 14.000 = 12.600.000 - 14.000.000 - 250.000 = -1.650.000
      expect(result.shrinkageGram, 100000);
      expect(result.profitRupiah, -1650000);
      expect(result.isLoss, isTrue);
    });

    test('handles staged partial multi-session sale & provisional pending-price flag', () {
      // Session A: 600 kg @ Rp14.000/kg (Rp8.400.000), selling 300 kg -> Rp4.200.000
      // Session B: 400 kg @ Rp15.000/kg (Rp6.000.000), selling 200 kg -> Rp3.000.000
      final result = calc.calculate(
        factoryAcceptedGram: 490000,
        salePricePerKg: 16000,
        allocations: const [
          SessionSaleAllocation(
            sessionId: 'sA',
            soldGram: 300000,
            sessionTotalNettoGram: 600000,
            sessionTotalBuyValueRupiah: 8400000,
          ),
          SessionSaleAllocation(
            sessionId: 'sB',
            soldGram: 200000,
            sessionTotalNettoGram: 400000,
            sessionTotalBuyValueRupiah: 6000000,
            hasPendingPriceReceipt: true,
          ),
        ],
        expensesRupiah: const [100000, 50000],
      );

      // Sale value: 490 * 16.000 = 7.840.000
      // Buy cost: 4.200.000 + 3.000.000 = 7.200.000 (weighted avg = 14.400/kg)
      // Expenses: 150.000
      // Profit: 7.840.000 - 7.200.000 - 150.000 = 490.000
      expect(result.boughtGram, 500000);
      expect(result.shrinkageGram, 10000);
      expect(result.weightedBuyCostRupiah, 7200000);
      expect(result.weightedBuyPricePerKg, 14400);
      expect(result.profitRupiah, 490000);
      expect(result.isProvisional, isTrue);
    });
  });

  group('UC-27-T3: FactorySalesRepository partial session stock & persistence', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late FactorySalesRepository repo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bukutimbang_uc27_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'uc27.db'));
      repo = FactorySalesRepository(
        db: db,
        clock: _FixedClock(DateTime.utc(2026, 12, 29, 9)),
        idGenerator: _SeqIdGenerator(),
      );

      await db.execute(
        '''
        INSERT INTO tempat (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nama, aktif)
        VALUES ('t1', '2026-12-01T00:00:00Z', 'owner-1', 'OWN1', 'biz-1', 'Gudang Utama', 1)
        ''',
      );
      await db.execute(
        '''
        INSERT INTO sesi_timbang (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, tempat_id, tanggal, status)
        VALUES ('s1', '2026-12-20T00:00:00Z', 'owner-1', 'OWN1', 'biz-1', 't1', '2026-12-20', 'tutup')
        ''',
      );
      await db.execute(
        '''
        INSERT INTO nota (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, sesi_id, anggota_id, nomor, status,
          total_netto_gram, penyesuaian, total_nilai, nota_akar_id
        ) VALUES (
          'n1', '2026-12-20T08:00:00Z', 'owner-1', 'OWN1',
          'biz-1', 's1', 'a1', 'OWN1-0001', 'terkunci',
          1000000, 0, 14000000, 'n1'
        )
        ''',
      );
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('remaining stock decreases accurately after partial sale and rejects overselling', () async {
      var stocks = await repo.listSessionStocks('biz-1');
      expect(stocks.single.remainingGram, 1000000);

      // Sell 600 kg out of 1.000 kg first.
      final firstSale = await repo.recordSale(
        businessId: 'biz-1',
        factoryName: 'PT Karet Nusantara',
        dateYmd: '2026-12-22',
        factoryAcceptedGram: 585000,
        salePricePerKg: 15500,
        sessionPicks: const [
          SessionSalePick(sessionId: 's1', gramToSell: 600000),
        ],
        expenses: const [
          NewBusinessExpenseInput(type: 'angkut', amountRupiah: 200000),
        ],
        actorAccountId: 'owner-1',
        deviceCode: 'OWN1',
      );
      expect(firstSale.profit.shrinkageGram, 15000);
      expect(firstSale.profit.weightedBuyCostRupiah, 8400000);

      stocks = await repo.listSessionStocks('biz-1');
      expect(stocks.single.soldGram, 600000);
      expect(stocks.single.remainingGram, 400000);

      // Trying to sell 500 kg when only 400 kg remains throws RangeError.
      await expectLater(
        () => repo.recordSale(
          businessId: 'biz-1',
          factoryName: 'PT Karet Nusantara',
          dateYmd: '2026-12-23',
          factoryAcceptedGram: 490000,
          salePricePerKg: 15500,
          sessionPicks: const [
            SessionSalePick(sessionId: 's1', gramToSell: 500000),
          ],
          actorAccountId: 'owner-1',
          deviceCode: 'OWN1',
        ),
        throwsRangeError,
      );

      // Selling remaining 400 kg succeeds and leaves 0 kg stock.
      await repo.recordSale(
        businessId: 'biz-1',
        factoryName: 'PT Karet Nusantara',
        dateYmd: '2026-12-23',
        factoryAcceptedGram: 385000,
        salePricePerKg: 15500,
        sessionPicks: const [
          SessionSalePick(sessionId: 's1', gramToSell: 400000),
        ],
        expenses: const [
          NewBusinessExpenseInput(type: 'angkut', amountRupiah: 100000),
        ],
        actorAccountId: 'owner-1',
        deviceCode: 'OWN1',
      );

      stocks = await repo.listSessionStocks('biz-1');
      expect(stocks.single.remainingGram, 0);

      final allSales = await repo.listSalesWithProfit('biz-1');
      expect(allSales.length, 2);
      final totalProfit = allSales.fold<int>(
        0,
        (acc, s) => acc + s.profit.profitRupiah,
      );
      // Total accepted = 585 + 385 = 970 kg @ 15.500 = 15.035.000
      // Total buy = 14.000.000, total expense = 300.000 -> total profit = 735.000!
      expect(totalProfit, 735000);
    });
  });
}
