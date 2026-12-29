import 'package:bukutimbang/core/db/database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Daily weighing summary computed directly from SQLite for the Collector Home
/// screen (`UC-04-T3`).
class CollectorDailySummary {
  final int todayNettoGram;
  final int todayValueRupiah;
  final int todayReceiptCount;
  final int unpaidReceiptCount;
  final int unpaidTotalRupiah;

  const CollectorDailySummary({
    this.todayNettoGram = 0,
    this.todayValueRupiah = 0,
    this.todayReceiptCount = 0,
    this.unpaidReceiptCount = 0,
    this.unpaidTotalRupiah = 0,
  });
}

class CollectorHomeRepository {
  final PowerSyncDatabase _db;

  const CollectorHomeRepository(this._db);

  /// Queries today's totals (`sesi_timbang.tanggal = dateIsoYmd`) and all
  /// currently unpaid receipts (`SUM(buku_kas.efek_panen) > 0` per
  /// `nota_akar_id`) directly from local SQLite.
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
        AND n.status != 'dibatalkan'
      ''',
      [businessId, dateIsoYmd],
    );

    final unpaidRow = await _db.get(
      '''
      SELECT
        COUNT(*) AS unpaid_count,
        COALESCE(SUM(sisa), 0) AS unpaid_total
      FROM (
        SELECT nota_akar_id, SUM(efek_panen) AS sisa
        FROM buku_kas
        WHERE bisnis_id = ?
          AND buku = 'pengepul_anggota'
          AND nota_akar_id IS NOT NULL
        GROUP BY nota_akar_id
        HAVING SUM(efek_panen) > 0
      )
      ''',
      [businessId],
    );

    return CollectorDailySummary(
      todayNettoGram: (todayRow['total_gram'] as int?) ?? 0,
      todayValueRupiah: (todayRow['total_value'] as int?) ?? 0,
      todayReceiptCount: (todayRow['receipt_count'] as int?) ?? 0,
      unpaidReceiptCount: (unpaidRow['unpaid_count'] as int?) ?? 0,
      unpaidTotalRupiah: (unpaidRow['unpaid_total'] as int?) ?? 0,
    );
  }
}

final collectorHomeRepositoryProvider = Provider<CollectorHomeRepository>((ref) {
  return CollectorHomeRepository(ref.watch(databaseProvider));
});
