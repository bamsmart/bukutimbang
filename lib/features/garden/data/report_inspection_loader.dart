import 'package:bukutimbang/features/garden/domain/auto_checks.dart';
import 'package:bukutimbang/features/garden/domain/proof_status.dart';
import 'package:bukutimbang/features/garden/ui/inspect_report_screen.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/remittances/data/remittance_check_query.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:powersync/powersync.dart';

/// Loads everything the report page needs for one `nota_lahan` (`UC-18-T2`):
/// stored questions, automatic checks, confirmed money, and the latest
/// remittance. Returns null when the report is not on this phone.
Future<InspectReportArgs?> loadInspectReportArgs(
  PowerSyncDatabase db, {
  required String plotReceiptId,
  required String accountId,
  required DateTime nowUtc,
}) async {
  final row = await db.getOptional(
    '''
    SELECT nl.*, l.nama AS lahan_nama, l.pemilik_akun_id, l.komoditas,
           l.lat AS lahan_lat, l.lng AS lahan_lng,
           l.lat_kumpul, l.lng_kumpul, l.batas_hari_setor,
           g.cara_upah, x.kelompok_nota_id, x.netto_nota_gram, x.total_di_nota,
           x.foto_sha256, x.nomor_wa_pengepul
    FROM nota_lahan nl
    JOIN lahan l ON l.id = nl.lahan_id
    LEFT JOIN garapan g ON g.id = nl.garapan_id
    LEFT JOIN nota_luar x ON x.id = nl.nota_luar_id
    WHERE nl.id = ?
    ''',
    [plotReceiptId],
  );
  if (row == null) return null;

  final isOwner = row['pemilik_akun_id'] == accountId;
  final source = row['label_sumber'] as String;
  final photoPath = row['foto_path'] as String?;
  final ownerShare = row['bagian_pemilik'] as int?;

  final confirmedRow = await db.get(
    '''
    SELECT COALESCE(SUM(sn.jumlah), 0) AS total
    FROM setoran_nota sn
    JOIN setoran s ON s.id = sn.setoran_id
    WHERE sn.nota_lahan_id = ? AND s.status = 'diterima'
    ''',
    [plotReceiptId],
  );
  final confirmed = confirmedRow['total'] as int;

  final questions = await db.getAll(
    '''
    SELECT id, jenis, pesan, dijelaskan_pada, penjelasan_ditolak_pada
    FROM pemeriksaan
    WHERE nota_lahan_id = ?
    ORDER BY dibuat_pada ASC
    ''',
    [plotReceiptId],
  );
  final flags = [
    for (final q in questions)
      InspectionFlagInput(
        type: q['jenis'] as String,
        explainedAt: q['dijelaskan_pada'] as String?,
        explanationRejectedAt: q['penjelasan_ditolak_pada'] as String?,
      ),
  ];
  final openIndex = flags.indexWhere((f) => f.isOpen);

  final automatic = await _automaticFindings(db, row, isOwner: isOwner);
  final askedTypes = {for (final f in flags) f.type};

  final latest = await db.getOptional(
    '''
    SELECT s.id
    FROM setoran_nota sn
    JOIN setoran s ON s.id = sn.setoran_id
    WHERE sn.nota_lahan_id = ? AND s.status <> 'dibatalkan'
    ORDER BY CASE s.status WHEN 'diterima' THEN 1 ELSE 0 END, s.dibuat_pada DESC
    LIMIT 1
    ''',
    [plotReceiptId],
  );
  final remittance = latest == null
      ? null
      : (await loadRemittanceCheck(db, latest['id'] as String))?.remittance;

  final proof = calculateProofStatus(
    sourceLabel: source,
    photoPath: photoPath,
    isPhotoUploadedToServer: photoPath == null || !photoPath.startsWith('/'),
    photoAgeDays: nowUtc
        .difference(DateTime.parse(row['dibuat_pada'] as String))
        .inDays,
    checks: flags,
    valueRupiah: row['nilai'] as int?,
    ownerShareRupiah: ownerShare,
    confirmedRemittedForReceiptRupiah: confirmed,
    isWageOnly: row['cara_upah'] == 'upah',
  );

  return InspectReportArgs(
    plotReceiptId: plotReceiptId,
    plotName: row['lahan_nama'] as String,
    isOwner: isOwner,
    proofStatus: proof,
    photoPath: photoPath,
    findings: [
      for (final (i, q) in questions.indexed)
        if (flags[i].isOpen)
          AutoCheckFinding(
            type: q['jenis'] as String,
            severity: AutoCheckSeverity.needsCheck,
            message: q['pesan'] as String,
          ),
      for (final finding in automatic)
        if (!askedTypes.contains(finding.type)) finding,
    ],
    pendingRemittance: remittance,
    openInspectionId: openIndex < 0
        ? null
        : questions[openIndex]['id'] as String,
    hasWorkerEnteredCollectorPhone:
        (row['nomor_wa_pengepul'] as String?)?.trim().isNotEmpty ?? false,
    isMarkedDuplicate: row['ganda_dari_id'] != null,
    deadline: evaluateRemittanceDeadline(
      hasValue: row['nilai'] != null,
      remainingOwnerShareRupiah: (ownerShare ?? 0) - confirmed,
      saleDateYmd: row['tanggal'] as String,
      todayUtc: nowUtc,
      maxRemitDays:
          (row['batas_hari_setor'] as int?) ?? kDefaultRemitLimitDays,
      moneyReceivedByWorkerYmd: row['uang_diterima_pada'] as String?,
    ),
  );
}

Future<List<AutoCheckFinding>> _automaticFindings(
  PowerSyncDatabase db,
  Map<String, Object?> row, {
  required bool isOwner,
}) async {
  final id = row['id'] as String;
  final plotId = row['lahan_id'] as String;
  const historySelect = '''
    SELECT nl.*, x.kelompok_nota_id, x.netto_nota_gram, x.foto_sha256
    FROM nota_lahan nl
    LEFT JOIN nota_luar x ON x.id = nl.nota_luar_id
  ''';
  HistoricalReceiptCheckItem item(Map<String, Object?> r) =>
      HistoricalReceiptCheckItem(
        plotReceiptId: r['id'] as String,
        plotId: r['lahan_id'] as String,
        receiptGroupId: r['kelompok_nota_id'] as String?,
        dateYmd: r['tanggal'] as String,
        collectorName: r['nama_pengepul'] as String,
        receiptTotalNettoGram:
            (r['netto_nota_gram'] as int?) ?? r['netto_gram'] as int,
        deductionGram: r['potongan_gram'] as int?,
        pricePerKg: r['harga_per_kg'] as int?,
        photoSha256: r['foto_sha256'] as String?,
        sourceLabel: r['label_sumber'] as String,
        createdAt: r['dibuat_pada'] as String,
      );

  final recent = await db.getAll(
    '''
    $historySelect
    WHERE nl.lahan_id = ? AND nl.id <> ? AND nl.dibatalkan_pada IS NULL
      AND (nl.tanggal < ? OR (nl.tanggal = ? AND nl.dibuat_pada < ?))
    ORDER BY nl.tanggal DESC, nl.dibuat_pada DESC
    LIMIT $kRecentReceiptsForMedian
    ''',
    [plotId, id, row['tanggal'], row['tanggal'], row['dibuat_pada']],
  );
  final sameWorker = await db.getAll(
    '''
    $historySelect
    WHERE nl.dibuat_oleh = ? AND nl.id <> ? AND nl.dibatalkan_pada IS NULL
      AND (nl.tanggal = ? OR (x.foto_sha256 IS NOT NULL AND x.foto_sha256 = ?))
    ''',
    [row['dibuat_oleh'], id, row['tanggal'], row['foto_sha256']],
  );
  final harvests = await db.getAll(
    '''
    SELECT p.*, pn.gram AS gram_terjual
    FROM panen_nota pn
    JOIN panen p ON p.id = pn.panen_id
    WHERE pn.nota_lahan_id = ?
    ORDER BY p.waktu DESC
    ''',
    [id],
  );
  final reference = isOwner
      ? await db.getOptional(
          '''
          SELECT harga_per_kg FROM acuan_harga
          WHERE lahan_id = ? ORDER BY tanggal DESC, dibuat_pada DESC LIMIT 1
          ''',
          [plotId],
        )
      : null;

  final last = harvests.firstOrNull;
  // Weights compare only when every harvest in this sale was weighed whole.
  final allWeighed =
      harvests.isNotEmpty &&
      harvests.every((h) => h['berat_kebun_gram'] == h['gram_terjual']);
  final saleDate = DateTime.parse('${row['tanggal']}T00:00:00Z');

  return runAutomaticChecks(
    AutoCheckInput(
      plotReceiptId: id,
      plotId: plotId,
      commodity: PlotCommodity.fromDbValue(row['komoditas'] as String),
      sourceLabel: row['label_sumber'] as String,
      receiptGroupId: row['kelompok_nota_id'] as String?,
      dateYmd: row['tanggal'] as String,
      collectorName: row['nama_pengepul'] as String,
      receiptTotalNettoGram:
          (row['netto_nota_gram'] as int?) ?? row['netto_gram'] as int,
      brutoGram: row['bruto_gram'] as int?,
      deductionGram: row['potongan_gram'] as int?,
      pricePerKg: row['harga_per_kg'] as int?,
      adjustmentRupiah: (row['penyesuaian'] as int?) ?? 0,
      totalOnReceiptRupiah: row['total_di_nota'] as int?,
      photoPath: row['foto_path'] as String?,
      photoSha256: row['foto_sha256'] as String?,
      linkedHarvestFieldWeightGram: allWeighed
          ? harvests.fold<int>(0, (s, h) => s + (h['gram_terjual'] as int))
          : null,
      daysBetweenHarvestAndSale: last == null
          ? null
          : saleDate
                .difference(
                  DateTime.parse(
                    '${(last['waktu'] as String).substring(0, 10)}T00:00:00Z',
                  ),
                )
                .inDays,
      harvestLat: (last?['lat'] as num?)?.toDouble(),
      harvestLng: (last?['lng'] as num?)?.toDouble(),
      isMockLocation: harvests.any((h) => h['lokasi_tiruan'] == 1),
      plotLat: (row['lahan_lat'] as num?)?.toDouble(),
      plotLng: (row['lahan_lng'] as num?)?.toDouble(),
      collectionLat: (row['lat_kumpul'] as num?)?.toDouble(),
      collectionLng: (row['lng_kumpul'] as num?)?.toDouble(),
      recentPlotReceipts: recent.map(item).toList(growable: false),
      workerReceiptsForDuplicateCheck: sameWorker
          .map(item)
          .toList(growable: false),
      ownerPriceReferencePerKg: reference?['harga_per_kg'] as int?,
    ),
  );
}
