import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/factory_sales/domain/profit_calculator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Repository for factory sales (`penjualan`, `penjualan_sesi`, `biaya_usaha`)
/// and session stock tracking (`UC-27-T3`).
///
/// Works completely offline on local SQLite; all multi-table writes happen in
/// a single atomic transaction.
class FactorySalesRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final HitungLaba _calculator;

  const FactorySalesRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
    HitungLaba calculator = const HitungLaba(),
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator,
       _calculator = calculator;

  /// Loads every session that has finalized/price-pending stock together with
  /// its remaining unsold grams.
  Future<List<SessionStockSummary>> listSessionStocks(String businessId) {
    return _listSessionStocksIn( _db, businessId);
  }

  Future<List<SessionStockSummary>> _listSessionStocksIn(
    SqliteReadContext db,
    String businessId,
  ) async {
    final rows = await db.getAll(
      '''
      SELECT
        s.id AS sesi_id,
        s.tanggal AS tanggal,
        COALESCE(t.nama, '') AS nama_tempat,
        COALESCE(SUM(n.total_netto_gram), 0) AS total_netto_gram,
        COALESCE(SUM(COALESCE(n.total_nilai, 0)), 0) AS total_nilai,
        MAX(CASE WHEN n.status = 'harga_menyusul' THEN 1 ELSE 0 END) AS ada_harga_menyusul,
        COALESCE((
          SELECT SUM(ps.gram_dijual)
          FROM penjualan_sesi ps
          WHERE ps.sesi_id = s.id AND ps.bisnis_id = s.bisnis_id
        ), 0) AS gram_terjual
      FROM sesi_timbang s
      LEFT JOIN tempat t ON t.id = s.tempat_id
      JOIN nota n ON n.sesi_id = s.id
        AND n.bisnis_id = s.bisnis_id
        AND n.status IN ('terkunci', 'harga_menyusul')
      WHERE s.bisnis_id = ?
      GROUP BY s.id, s.tanggal, t.nama
      HAVING COALESCE(SUM(n.total_netto_gram), 0) > 0
      ORDER BY s.tanggal DESC, s.id DESC
      ''',
      [businessId],
    );

    return [
      for (final row in rows)
        SessionStockSummary(
          sessionId: row['sesi_id'] as String,
          dateYmd: row['tanggal'] as String,
          locationName: (row['nama_tempat'] as String?) ?? '',
          boughtNettoGram: (row['total_netto_gram'] as num).toInt(),
          boughtTotalValueRupiah: (row['total_nilai'] as num).toInt(),
          soldGram: (row['gram_terjual'] as num).toInt(),
          hasPendingPriceReceipt: ((row['ada_harga_menyusul'] as num?) ?? 0) > 0,
        ),
    ];
  }

  /// Records a factory sale, session stock allocations (`penjualan_sesi`), and
  /// attached business expenses (`biaya_usaha`) in a single atomic transaction.
  Future<FactorySaleRecord> recordSale({
    required String businessId,
    required String factoryName,
    required String dateYmd,
    required int factoryAcceptedGram,
    required int salePricePerKg,
    required List<SessionSalePick> sessionPicks,
    List<NewBusinessExpenseInput> expenses = const [],
    String? note,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanFactory = factoryName.trim();
    if (cleanFactory.isEmpty) {
      throw ArgumentError.value(factoryName, 'factoryName', 'Factory required');
    }
    if (sessionPicks.isEmpty) {
      throw ArgumentError.value(
        sessionPicks,
        'sessionPicks',
        'Select at least one session',
      );
    }

    final saleId = _idGenerator.nextId();
    final nowIso = _clock.nowIsoUtc();
    final cleanNote =
        note != null && note.trim().isNotEmpty ? note.trim() : null;
    final createdExpenses = <BusinessExpenseEntry>[];
    late final ProfitResult profit;
    late final List<SessionSaleAllocation> allocations;

    await _db.writeTransaction((tx) async {
      final stocks = await _listSessionStocksIn(tx, businessId);
      final stockById = {for (final s in stocks) s.sessionId: s};

      // Reject duplicate session picks and verify stock inside the transaction
      // so concurrent/duplicate picks can never oversell a session.
      final seenSessions = <String>{};
      allocations = <SessionSaleAllocation>[];
      for (final pick in sessionPicks) {
        if (!seenSessions.add(pick.sessionId)) {
          throw ArgumentError.value(
            pick.sessionId,
            'sessionPicks',
            'Duplicate sessionId in sessionPicks: ${pick.sessionId}',
          );
        }
        final stock = stockById[pick.sessionId];
        if (stock == null) {
          throw StateError('Session ${pick.sessionId} has no available stock');
        }
        if (pick.gramToSell <= 0 || pick.gramToSell > stock.remainingGram) {
          throw RangeError(
            'gramToSell (${pick.gramToSell}) exceeds remaining stock (${stock.remainingGram}) for session ${pick.sessionId}',
          );
        }
        allocations.add(
          SessionSaleAllocation(
            sessionId: stock.sessionId,
            soldGram: pick.gramToSell,
            sessionTotalNettoGram: stock.boughtNettoGram,
            sessionTotalBuyValueRupiah: stock.boughtTotalValueRupiah,
            hasPendingPriceReceipt: stock.hasPendingPriceReceipt,
          ),
        );
      }

      profit = _calculator.calculate(
        factoryAcceptedGram: factoryAcceptedGram,
        salePricePerKg: salePricePerKg,
        allocations: allocations,
        expensesRupiah: [for (final e in expenses) e.amountRupiah],
      );

      await tx.execute(
        '''
        INSERT INTO penjualan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, pabrik, tanggal,
          diterima_pabrik_gram, harga_jual_per_kg, nilai_jual, catatan
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          saleId,
          nowIso,
          actorAccountId,
          deviceCode,
          businessId,
          cleanFactory,
          dateYmd.trim(),
          factoryAcceptedGram,
          salePricePerKg,
          profit.saleValueRupiah,
          cleanNote,
        ],
      );

      for (final pick in sessionPicks) {
        final linkId = _idGenerator.nextId();
        await tx.execute(
          '''
          INSERT INTO penjualan_sesi (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, penjualan_id, sesi_id, gram_dijual
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            linkId,
            nowIso,
            actorAccountId,
            deviceCode,
            businessId,
            saleId,
            pick.sessionId,
            pick.gramToSell,
          ],
        );
      }

      for (final exp in expenses) {
        if (exp.amountRupiah <= 0) continue;
        final expId = _idGenerator.nextId();
        final expNote = exp.note != null && exp.note!.trim().isNotEmpty
            ? exp.note!.trim()
            : null;
        await tx.execute(
          '''
          INSERT INTO biaya_usaha (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, penjualan_id, jenis, jumlah, tanggal, catatan
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            expId,
            nowIso,
            actorAccountId,
            deviceCode,
            businessId,
            saleId,
            exp.type.trim().isEmpty ? 'lainnya' : exp.type.trim(),
            exp.amountRupiah,
            dateYmd.trim(),
            expNote,
          ],
        );
        createdExpenses.add(
          BusinessExpenseEntry(
            id: expId,
            type: exp.type,
            amountRupiah: exp.amountRupiah,
            dateYmd: dateYmd.trim(),
            note: expNote,
          ),
        );
      }
    });

    return FactorySaleRecord(
      id: saleId,
      businessId: businessId,
      factoryName: cleanFactory,
      dateYmd: dateYmd.trim(),
      factoryAcceptedGram: factoryAcceptedGram,
      salePricePerKg: salePricePerKg,
      saleValueRupiah: profit.saleValueRupiah,
      note: cleanNote,
      allocations: allocations,
      expenses: createdExpenses,
      profit: profit,
    );
  }

  /// Lists all factory sales for [businessId] with live profit calculations
  /// using the latest receipt totals in each linked session.
  Future<List<FactorySaleRecord>> listSalesWithProfit(String businessId) async {
    final stocks = await listSessionStocks(businessId);
    final stockById = {for (final s in stocks) s.sessionId: s};

    final saleRows = await _db.getAll(
      '''
      SELECT id, bisnis_id, pabrik, tanggal,
             diterima_pabrik_gram, harga_jual_per_kg, nilai_jual, catatan
      FROM penjualan
      WHERE bisnis_id = ?
      ORDER BY tanggal DESC, dibuat_pada DESC
      ''',
      [businessId],
    );

    final results = <FactorySaleRecord>[];
    for (final row in saleRows) {
      final saleId = row['id'] as String;
      final linkRows = await _db.getAll(
        '''
        SELECT sesi_id, gram_dijual
        FROM penjualan_sesi
        WHERE penjualan_id = ? AND bisnis_id = ?
        ''',
        [saleId, businessId],
      );

      final expRows = await _db.getAll(
        '''
        SELECT id, jenis, jumlah, tanggal, catatan
        FROM biaya_usaha
        WHERE penjualan_id = ? AND bisnis_id = ?
        ORDER BY dibuat_pada ASC
        ''',
        [saleId, businessId],
      );

      final expenses = [
        for (final e in expRows)
          BusinessExpenseEntry(
            id: e['id'] as String,
            type: e['jenis'] as String,
            amountRupiah: (e['jumlah'] as num).toInt(),
            dateYmd: e['tanggal'] as String,
            note: e['catatan'] as String?,
          ),
      ];

      final allocations = <SessionSaleAllocation>[];
      for (final link in linkRows) {
        final sesiId = link['sesi_id'] as String;
        final soldGram = (link['gram_dijual'] as num).toInt();
        final stock = stockById[sesiId];
        allocations.add(
          SessionSaleAllocation(
            sessionId: sesiId,
            soldGram: soldGram,
            sessionTotalNettoGram: stock?.boughtNettoGram ?? soldGram,
            sessionTotalBuyValueRupiah: stock?.boughtTotalValueRupiah ?? 0,
            hasPendingPriceReceipt: stock?.hasPendingPriceReceipt ?? false,
          ),
        );
      }

      final acceptedGram = (row['diterima_pabrik_gram'] as num).toInt();
      final pricePerKg = (row['harga_jual_per_kg'] as num).toInt();
      final saleValue = (row['nilai_jual'] as num).toInt();

      final profit = allocations.isEmpty
          ? ProfitResult(
              boughtGram: 0,
              factoryAcceptedGram: acceptedGram,
              shrinkageGram: -acceptedGram,
              salePricePerKg: pricePerKg,
              saleValueRupiah: saleValue,
              weightedBuyCostRupiah: 0,
              weightedBuyPricePerKg: 0,
              totalExpensesRupiah: expenses.fold(
                0,
                (acc, e) => acc + e.amountRupiah,
              ),
              profitRupiah: saleValue -
                  expenses.fold(0, (acc, e) => acc + e.amountRupiah),
              isProvisional: false,
            )
          : _calculator.calculate(
              factoryAcceptedGram: acceptedGram,
              salePricePerKg: pricePerKg,
              allocations: allocations,
              expensesRupiah: [for (final e in expenses) e.amountRupiah],
            );

      results.add(
        FactorySaleRecord(
          id: saleId,
          businessId: businessId,
          factoryName: row['pabrik'] as String,
          dateYmd: row['tanggal'] as String,
          factoryAcceptedGram: acceptedGram,
          salePricePerKg: pricePerKg,
          saleValueRupiah: roundHalfUp(acceptedGram * pricePerKg, 1000),
          note: row['catatan'] as String?,
          allocations: allocations,
          expenses: expenses,
          profit: profit,
        ),
      );
    }

    return results;
  }
}

final factorySalesRepositoryProvider = Provider<FactorySalesRepository>((ref) {
  return FactorySalesRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
