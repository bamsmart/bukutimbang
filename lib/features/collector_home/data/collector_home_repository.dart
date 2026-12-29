import 'package:bukutimbang/core/db/database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Daily weighing summary computed directly from SQLite for the Collector Home
/// screen (`UC-04-T3`, `UC-14-T4`).
class CollectorDailySummary {
  final int todayNettoGram;
  final int todayValueRupiah;
  final int todayReceiptCount;
  final int unpaidReceiptCount;
  final int unpaidTotalRupiah;
  final int pendingPriceCount;
  final int pendingPriceNettoGram;

  const CollectorDailySummary({
    this.todayNettoGram = 0,
    this.todayValueRupiah = 0,
    this.todayReceiptCount = 0,
    this.unpaidReceiptCount = 0,
    this.unpaidTotalRupiah = 0,
    this.pendingPriceCount = 0,
    this.pendingPriceNettoGram = 0,
  });
}

class CollectorHomeRepository {
  final PowerSyncDatabase _db;

  const CollectorHomeRepository(this._db);

  /// Queries today's locked totals (`sesi_timbang.tanggal = dateIsoYmd`,
  /// `nota.status = 'terkunci'`), open price-pending receipts (`harga_menyusul`),
  /// and all currently unpaid locked receipts (`SUM(buku_kas.efek_panen) > 0`)
  /// directly from local SQLite (`UC-14-T4`).
  Future<CollectorDailySummary> loadDailySummary({
    required String businessId,
    required String dateIsoYmd,
  }) async {
    final todayRow = await _db.get(
      '''
      SELECT
        COALESCE(SUM(n.total_netto_gram), 0) AS total_gram,
        COALESCE(SUM(COALESCE(n.total_nilai, 0)), 0) AS total_value,
        COUNT(*) AS receipt_count
      FROM nota n
      JOIN sesi_timbang s ON s.id = n.sesi_id
      WHERE n.bisnis_id = ?
        AND s.tanggal = ?
        AND n.status = 'terkunci'
      ''',
      [businessId, dateIsoYmd],
    );

    final pendingRow = await _db.get(
      '''
      SELECT
        COUNT(*) AS pending_count,
        COALESCE(SUM(total_netto_gram), 0) AS pending_gram
      FROM nota
      WHERE bisnis_id = ?
        AND status = 'harga_menyusul'
      ''',
      [businessId],
    );

    final unpaidRow = await _db.get(
      '''
      SELECT
        COUNT(*) AS unpaid_count,
        COALESCE(SUM(k.sisa), 0) AS unpaid_total
      FROM (
        SELECT nota_akar_id, SUM(efek_panen) AS sisa
        FROM buku_kas
        WHERE bisnis_id = ?
          AND buku = 'pengepul_anggota'
          AND nota_akar_id IS NOT NULL
        GROUP BY nota_akar_id
        HAVING SUM(efek_panen) > 0
      ) k
      WHERE EXISTS (
        SELECT 1 FROM nota n
        WHERE n.nota_akar_id = k.nota_akar_id
          AND n.bisnis_id = ?
          AND n.status = 'terkunci'
      )
      ''',
      [businessId, businessId],
    );

    return CollectorDailySummary(
      todayNettoGram: (todayRow['total_gram'] as int?) ?? 0,
      todayValueRupiah: (todayRow['total_value'] as int?) ?? 0,
      todayReceiptCount: (todayRow['receipt_count'] as int?) ?? 0,
      unpaidReceiptCount: (unpaidRow['unpaid_count'] as int?) ?? 0,
      unpaidTotalRupiah: (unpaidRow['unpaid_total'] as int?) ?? 0,
      pendingPriceCount: (pendingRow['pending_count'] as int?) ?? 0,
      pendingPriceNettoGram: (pendingRow['pending_gram'] as int?) ?? 0,
    );
  }
}

final collectorHomeRepositoryProvider = Provider<CollectorHomeRepository>((ref) {
  return CollectorHomeRepository(ref.watch(databaseProvider));
});
