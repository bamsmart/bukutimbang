import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/features/collector_reports/domain/report_models.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Local SQLite queries for collector recaps, unpaid list, and monthly chart
/// series (`UC-14-T1`, `T2`, `T3`).
class CollectorReportRepository {
  final PowerSyncDatabase _db;

  const CollectorReportRepository(this._db);

  Future<List<CollectorSessionOption>> listSessions(String businessId) async {
    final rows = await _db.getAll(
      '''
      SELECT s.id, s.tanggal, COALESCE(t.nama, '') AS tempat_nama
      FROM sesi_timbang s
      LEFT JOIN tempat t ON t.id = s.tempat_id
      WHERE s.bisnis_id = ?
      ORDER BY s.tanggal DESC, s.dibuat_pada DESC
      ''',
      [businessId],
    );
    return rows
        .map(
          (r) => CollectorSessionOption(
            id: r['id'] as String,
            dateYmd: r['tanggal'] as String,
            locationName: (r['tempat_nama'] as String?) ?? '',
          ),
        )
        .toList(growable: false);
  }

  /// Loads recap totals, member breakdowns, and receipt items for a session,
  /// a single `YYYY-MM` month, or an inclusive `startYmd..endYmd` date range.
  ///
  /// Rules enforced:
  /// - Only `terkunci` receipts count toward rupiah/kg totals (`K1`).
  /// - `harga_menyusul` receipts are NEVER counted as `Rp0`; their count and
  ///   kg are returned separately in [CollectorRecapSummary.pendingPriceCount]
  ///   and [CollectorRecapSummary.pendingPriceNettoGram].
  /// - `dibatalkan` receipts are excluded from totals, and only included in
  ///   [CollectorRecapSummary.receipts] when [includeCancelled] is `true`.
  /// - Average price per kg is strictly `SUM(timbangan.nilai) / SUM(timbangan.netto_gram)`
  ///   of locked receipts (before `nota.penyesuaian`).
  Future<CollectorRecapSummary> loadRecap({
    required String businessId,
    String? sessionId,
    String? yearMonth,
    String? startYmd,
    String? endYmd,
    bool includeCancelled = false,
  }) async {
    final whereParts = <String>['n.bisnis_id = ?'];
    final args = <Object?>[businessId];

    if (sessionId != null && sessionId.isNotEmpty) {
      whereParts.add('n.sesi_id = ?');
      args.add(sessionId);
    } else if (yearMonth != null && yearMonth.isNotEmpty) {
      whereParts.add("substr(s.tanggal, 1, 7) = ?");
      args.add(yearMonth);
    } else if (startYmd != null &&
        startYmd.isNotEmpty &&
        endYmd != null &&
        endYmd.isNotEmpty) {
      whereParts.add('s.tanggal >= ? AND s.tanggal <= ?');
      args.addAll([startYmd, endYmd]);
    }

    final statusFilter = includeCancelled
        ? "n.status IN ('terkunci', 'harga_menyusul', 'dibatalkan')"
        : "n.status IN ('terkunci', 'harga_menyusul')";
    whereParts.add(statusFilter);

    final receiptRows = await _db.getAll(
      '''
      SELECT n.id, n.nota_akar_id, n.nomor, n.anggota_id, n.status,
             n.total_netto_gram, n.total_nilai, n.mengoreksi_nota_id,
             s.tanggal AS sesi_tanggal,
             a.nama AS anggota_nama
      FROM nota n
      JOIN sesi_timbang s ON s.id = n.sesi_id
      JOIN anggota a ON a.id = n.anggota_id
      WHERE ${whereParts.join(' AND ')}
      ORDER BY s.tanggal DESC, COALESCE(n.dikunci_pada, n.dibuat_pada) DESC, n.id DESC
      ''',
      args,
    );

    // Fetch ledger remaining (`SUM(efek_panen)`) grouped by `nota_akar_id`.
    final ledgerRows = await _db.getAll(
      '''
      SELECT nota_akar_id, COALESCE(SUM(efek_panen), 0) AS sisa
      FROM buku_kas
      WHERE bisnis_id = ?
        AND buku = 'pengepul_anggota'
        AND nota_akar_id IS NOT NULL
      GROUP BY nota_akar_id
      ''',
      [businessId],
    );
    final remainingByRoot = <String, int>{
      for (final r in ledgerRows)
        r['nota_akar_id'] as String: (r['sisa'] as int?) ?? 0,
    };

    var lockedCount = 0;
    var totalNetto = 0;
    var totalValue = 0;
    var totalPaid = 0;
    var totalUnpaid = 0;
    var pendingPriceCount = 0;
    var pendingPriceNetto = 0;
    var isUpdated = false;

    final lockedReceiptIds = <String>[];
    final allItems = <ReceiptRecapItem>[];
    final memberItems = <String, List<ReceiptRecapItem>>{};
    final memberNames = <String, String>{};

    for (final row in receiptRows) {
      final id = row['id'] as String;
      final rootId = (row['nota_akar_id'] as String?)?.isNotEmpty == true
          ? row['nota_akar_id'] as String
          : id;
      final number = (row['nomor'] as String?) ?? '';
      final memberId = row['anggota_id'] as String;
      final memberName = row['anggota_nama'] as String;
      final dateYmd = row['sesi_tanggal'] as String;
      final status = ReceiptStatus.fromDbValue(row['status'] as String);
      final nettoGram = (row['total_netto_gram'] as int?) ?? 0;
      final totalNilai = row['total_nilai'] as int?;
      final correctsId = row['mengoreksi_nota_id'] as String?;

      if (correctsId != null && correctsId.isNotEmpty) {
        isUpdated = true;
      }

      var paid = 0;
      var unpaid = 0;
      if (status == ReceiptStatus.locked && totalNilai != null) {
        final sisa = remainingByRoot[rootId] ?? totalNilai;
        unpaid = sisa > 0 ? sisa : 0;
        paid = totalNilai - sisa;
        if (paid < 0) paid = 0;

        lockedCount++;
        lockedReceiptIds.add(id);
        totalNetto += nettoGram;
        totalValue += totalNilai;
        totalPaid += paid;
        totalUnpaid += unpaid;
      } else if (status == ReceiptStatus.pricePending) {
        pendingPriceCount++;
        pendingPriceNetto += nettoGram;
        final sisa = remainingByRoot[rootId] ?? 0;
        paid = sisa < 0 ? -sisa : 0;
      }

      final item = ReceiptRecapItem(
        receiptId: id,
        rootReceiptId: rootId,
        number: number,
        memberId: memberId,
        memberName: memberName,
        sessionDateYmd: dateYmd,
        status: status,
        nettoGram: nettoGram,
        totalValueRupiah: status == ReceiptStatus.pricePending ? null : totalNilai,
        paidRupiah: paid,
        unpaidRupiah: unpaid,
      );
      allItems.add(item);

      if (status == ReceiptStatus.locked) {
        memberNames[memberId] = memberName;
        memberItems.putIfAbsent(memberId, () => <ReceiptRecapItem>[]).add(item);
      }
    }

    int? averagePricePerKg;
    if (lockedReceiptIds.isNotEmpty) {
      final placeholders = List.filled(lockedReceiptIds.length, '?').join(', ');
      final avgRow = await _db.get(
        '''
        SELECT
          COALESCE(SUM(nilai), 0) AS sum_nilai,
          COALESCE(SUM(netto_gram), 0) AS sum_netto
        FROM timbangan
        WHERE nota_id IN ($placeholders)
          AND nilai IS NOT NULL
        ''',
        lockedReceiptIds,
      );
      averagePricePerKg = calculateWeightedAveragePricePerKg(
        sumTimbanganValuesRupiah: (avgRow['sum_nilai'] as int?) ?? 0,
        sumTimbanganNettoGram: (avgRow['sum_netto'] as int?) ?? 0,
      );

      if (!isUpdated) {
        final historyRow = await _db.get(
          '''
          SELECT COUNT(*) AS cnt
          FROM riwayat_perubahan
          WHERE tabel = 'nota' AND baris_id IN ($placeholders)
          ''',
          lockedReceiptIds,
        );
        isUpdated = ((historyRow['cnt'] as int?) ?? 0) > 0;
      }
    }

    final members = <MemberRecapRow>[];
    for (final entry in memberItems.entries) {
      final items = entry.value;
      members.add(
        MemberRecapRow(
          memberId: entry.key,
          memberName: memberNames[entry.key]!,
          receiptCount: items.length,
          totalNettoGram: items.fold(0, (s, e) => s + e.nettoGram),
          totalValueRupiah:
              items.fold(0, (s, e) => s + (e.totalValueRupiah ?? 0)),
          totalPaidRupiah: items.fold(0, (s, e) => s + e.paidRupiah),
          totalUnpaidRupiah: items.fold(0, (s, e) => s + e.unpaidRupiah),
          receipts: items,
        ),
      );
    }
    members.sort((a, b) => b.totalValueRupiah.compareTo(a.totalValueRupiah));

    return CollectorRecapSummary(
      lockedReceiptCount: lockedCount,
      totalNettoGram: totalNetto,
      totalValueRupiah: totalValue,
      totalPaidRupiah: totalPaid,
      totalUnpaidRupiah: totalUnpaid,
      pendingPriceCount: pendingPriceCount,
      pendingPriceNettoGram: pendingPriceNetto,
      averagePricePerKg: averagePricePerKg,
      isUpdated: isUpdated,
      members: members,
      receipts: allItems,
    );
  }

  /// Lists all unpaid locked receipts sorted strictly oldest-first (`UC-14-T2`, K2).
  Future<List<UnpaidReceiptItem>> listUnpaidReceipts(String businessId) async {
    final rows = await _db.getAll(
      '''
      SELECT n.id, n.nota_akar_id, n.nomor, n.anggota_id,
             a.nama AS anggota_nama,
             s.tanggal AS sesi_tanggal,
             COALESCE(n.dikunci_pada, n.dibuat_pada) AS urut_pada,
             n.total_netto_gram,
             COALESCE(n.total_nilai, 0) AS total_nilai,
             k.sisa AS sisa_tagihan
      FROM nota n
      JOIN sesi_timbang s ON s.id = n.sesi_id
      JOIN anggota a ON a.id = n.anggota_id
      JOIN (
        SELECT nota_akar_id, SUM(efek_panen) AS sisa
        FROM buku_kas
        WHERE bisnis_id = ?
          AND buku = 'pengepul_anggota'
          AND nota_akar_id IS NOT NULL
        GROUP BY nota_akar_id
        HAVING SUM(efek_panen) > 0
      ) k ON k.nota_akar_id = n.nota_akar_id
      WHERE n.bisnis_id = ?
        AND n.status = 'terkunci'
      ORDER BY s.tanggal ASC, urut_pada ASC, n.id ASC
      ''',
      [businessId, businessId],
    );

    return rows.map((r) {
      final totalValue = (r['total_nilai'] as int?) ?? 0;
      final unpaid = (r['sisa_tagihan'] as int?) ?? 0;
      final paid = totalValue - unpaid;
      return UnpaidReceiptItem(
        receiptId: r['id'] as String,
        rootReceiptId: r['nota_akar_id'] as String,
        number: (r['nomor'] as String?) ?? '',
        memberId: r['anggota_id'] as String,
        memberName: r['anggota_nama'] as String,
        sessionDateYmd: r['sesi_tanggal'] as String,
        lockedAt: (r['urut_pada'] as String?) ?? '',
        nettoGram: (r['total_netto_gram'] as int?) ?? 0,
        totalValueRupiah: totalValue,
        paidRupiah: paid < 0 ? 0 : paid,
        unpaidRupiah: unpaid,
      );
    }).toList(growable: false);
  }

  /// Loads monthly kg and weighted average price (from `timbangan.nilai`,
  /// before `nota.penyesuaian`) for the given [yearMonths] list (`UC-14-T3`, K3).
  ///
  /// Empty months keep `nettoGram == null` and `averagePricePerKg == null`.
  Future<List<MonthlyChartPoint>> loadMonthlySeries({
    required String businessId,
    required List<String> yearMonths,
  }) async {
    if (yearMonths.isEmpty) return const [];

    final placeholders = List.filled(yearMonths.length, '?').join(', ');
    final rows = await _db.getAll(
      '''
      SELECT
        substr(s.tanggal, 1, 7) AS bulan,
        COALESCE(SUM(t.netto_gram), 0) AS sum_netto,
        COALESCE(SUM(t.nilai), 0) AS sum_nilai
      FROM nota n
      JOIN sesi_timbang s ON s.id = n.sesi_id
      JOIN timbangan t ON t.nota_id = n.id
      WHERE n.bisnis_id = ?
        AND n.status = 'terkunci'
        AND t.nilai IS NOT NULL
        AND substr(s.tanggal, 1, 7) IN ($placeholders)
      GROUP BY substr(s.tanggal, 1, 7)
      ''',
      [businessId, ...yearMonths],
    );

    final byMonth = <String, Map<String, dynamic>>{
      for (final r in rows) r['bulan'] as String: r,
    };

    return yearMonths.map((ym) {
      final row = byMonth[ym];
      if (row == null) {
        return MonthlyChartPoint(yearMonth: ym);
      }
      final sumNetto = (row['sum_netto'] as int?) ?? 0;
      final sumNilai = (row['sum_nilai'] as int?) ?? 0;
      if (sumNetto <= 0) {
        return MonthlyChartPoint(yearMonth: ym);
      }
      return MonthlyChartPoint(
        yearMonth: ym,
        nettoGram: sumNetto,
        averagePricePerKg: calculateWeightedAveragePricePerKg(
          sumTimbanganValuesRupiah: sumNilai,
          sumTimbanganNettoGram: sumNetto,
        ),
      );
    }).toList(growable: false);
  }
}

final collectorReportRepositoryProvider = Provider<CollectorReportRepository>(
  (ref) => CollectorReportRepository(ref.watch(databaseProvider)),
);
