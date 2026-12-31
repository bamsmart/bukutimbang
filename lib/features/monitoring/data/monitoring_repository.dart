import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/monitoring/domain/yield_monitoring.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Stored `patokan_hasil` row (`UC-19-T2`, `T5`).
class YieldBenchmarkRecord {
  final String id;
  final String plotId;
  final String monthYm;
  final int fairGram;
  final FairYieldSource source;
  final LowYieldReason? lowYieldReason;
  final String? reasonPhotoPath;
  final bool? reasonAccepted;

  const YieldBenchmarkRecord({
    required this.id,
    required this.plotId,
    required this.monthYm,
    required this.fairGram,
    required this.source,
    this.lowYieldReason,
    this.reasonPhotoPath,
    this.reasonAccepted,
  });
}

/// Repository for UC-19 (`patokan_hasil`, monthly `nota_lahan` actuals,
/// unsold `panen` weights, fertilizer & worker-change chart markers, and
/// owner home aggregation).
class MonitoringRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final PlotRepository _plotRepository;

  const MonitoringRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
    required PlotRepository plotRepository,
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator,
       _plotRepository = plotRepository;

  /// Returns monthly sold netto grams and owner share rupiah for [plotId] in
  /// [monthYm] (`YYYY-MM`).
  ///
  /// Strictly excludes:
  /// - cancelled (`dibatalkan_pada IS NOT NULL`)
  /// - rejected by worker (`ditolak_penggarap_pada IS NOT NULL`)
  /// - same-plot duplicates (`ganda_dari_id IS NOT NULL`, UC-18 K10)
  /// - receipts from other plots (`lahan_id <> plotId`)
  Future<({int actualGram, int unverifiedGram, int ownerShareRupiah})>
  getMonthlyPlotActual({
    required String plotId,
    required String monthYm,
  }) async {
    final totalRow = await _db.get(
      '''
      SELECT
        COALESCE(SUM(netto_gram), 0) AS total_gram,
        COALESCE(SUM(COALESCE(bagian_pemilik, 0)), 0) AS total_share
      FROM nota_lahan
      WHERE lahan_id = ?
        AND substr(tanggal, 1, 7) = ?
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
        AND ganda_dari_id IS NULL
      ''',
      [plotId, monthYm],
    );

    // Kg that still have an open pemeriksaan or missing external photo
    final unverifiedRow = await _db.get(
      '''
      SELECT COALESCE(SUM(nl.netto_gram), 0) AS unverified_gram
      FROM nota_lahan nl
      WHERE nl.lahan_id = ?
        AND substr(nl.tanggal, 1, 7) = ?
        AND nl.dibatalkan_pada IS NULL
        AND nl.ditolak_penggarap_pada IS NULL
        AND nl.ganda_dari_id IS NULL
        AND (
          (nl.label_sumber <> 'dari_pengepul' AND (nl.foto_path IS NULL OR TRIM(nl.foto_path) = ''))
          OR EXISTS (
            SELECT 1 FROM pemeriksaan p
            WHERE p.nota_lahan_id = nl.id
              AND (p.dijelaskan_pada IS NULL OR p.penjelasan_ditolak_pada IS NOT NULL)
          )
        )
      ''',
      [plotId, monthYm],
    );

    return (
      actualGram: (totalRow['total_gram'] as int?) ?? 0,
      unverifiedGram: (unverifiedRow['unverified_gram'] as int?) ?? 0,
      ownerShareRupiah: (totalRow['total_share'] as int?) ?? 0,
    );
  }

  /// Returns monthly actual netto gram for a specific tenancy (`garapan_id`).
  Future<int> getMonthlyTenancyActualGram({
    required String plotId,
    required String tenancyId,
    required String monthYm,
  }) async {
    final row = await _db.get(
      '''
      SELECT COALESCE(SUM(netto_gram), 0) AS total_gram
      FROM nota_lahan
      WHERE lahan_id = ?
        AND garapan_id = ?
        AND substr(tanggal, 1, 7) = ?
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
        AND ganda_dari_id IS NULL
      ''',
      [plotId, tenancyId, monthYm],
    );
    return (row['total_gram'] as int?) ?? 0;
  }

  /// R15: Returns total unsold `berat_kebun_gram` and harvest count for [plotId]
  /// in [monthYm], accounting for partial sales and ignoring cancelled/rejected
  /// `nota_lahan` links.
  Future<({int unsoldGram, int unsoldCount})> getMonthlyUnsoldHarvests({
    required String plotId,
    required String monthYm,
  }) async {
    final row = await _db.get(
      '''
      SELECT
        COALESCE(SUM(rem), 0) AS total_gram,
        COUNT(*) AS cnt
      FROM (
        SELECT
          MAX(0, COALESCE(p.berat_kebun_gram, 0) - COALESCE((
            SELECT SUM(pn.gram)
            FROM panen_nota pn
            INNER JOIN nota_lahan nl ON nl.id = pn.nota_lahan_id
            WHERE pn.panen_id = p.id
              AND nl.dibatalkan_pada IS NULL
              AND nl.ditolak_penggarap_pada IS NULL
          ), 0)) AS rem
        FROM panen p
        WHERE p.lahan_id = ?
          AND substr(p.waktu, 1, 7) = ?
          AND p.keadaan IN ('di_kebun', 'ditahan')
      ) sub
      WHERE sub.rem > 0
      ''',
      [plotId, monthYm],
    );
    return (
      unsoldGram: (row['total_gram'] as int?) ?? 0,
      unsoldCount: (row['cnt'] as int?) ?? 0,
    );
  }

  /// Saves an owner-overridden monthly fair yield (`patokan_hasil.asal = 'diisi_pemilik'`).
  Future<YieldBenchmarkRecord> saveOwnerFairYieldOverride({
    required String plotId,
    required String monthYm,
    required int fairGram,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (fairGram <= 0) {
      throw ArgumentError('Fair yield must be positive');
    }
    final now = _clock.nowIsoUtc();
    final existing = await _db.getOptional(
      'SELECT * FROM patokan_hasil WHERE lahan_id = ? AND bulan = ?',
      [plotId, monthYm],
    );

    if (existing != null) {
      await _db.execute(
        '''
        UPDATE patokan_hasil
        SET wajar_gram = ?, asal = 'diisi_pemilik'
        WHERE id = ?
        ''',
        [fairGram, existing['id']],
      );
      return (await getBenchmarkForMonth(plotId: plotId, monthYm: monthYm))!;
    }

    final id = _idGenerator.nextId();
    await _db.execute(
      '''
      INSERT INTO patokan_hasil (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, bulan, wajar_gram, asal,
        alasan_rendah, foto_alasan_path, alasan_diterima
      ) VALUES (?, ?, ?, ?, ?, ?, ?, 'diisi_pemilik', NULL, NULL, NULL)
      ''',
      [id, now, actorAccountId, deviceCode, plotId, monthYm, fairGram],
    );
    return (await getBenchmarkForMonth(plotId: plotId, monthYm: monthYm))!;
  }

  /// Worker submits a low-yield reason (`UC-19-T5`).
  /// Enforces mandatory app-camera photo for `sakit`, `hama`, and `rusak`.
  Future<YieldBenchmarkRecord> submitLowYieldReason({
    required String plotId,
    required String monthYm,
    required int currentFairGram,
    required LowYieldReason reason,
    required String actorAccountId,
    required String deviceCode,
    String? cameraPhotoPath,
    bool isFromAppCamera = false,
  }) async {
    validateLowYieldReason(
      reason: reason,
      cameraPhotoPath: cameraPhotoPath,
      isFromAppCamera: isFromAppCamera,
    );

    final now = _clock.nowIsoUtc();
    final cleanPhoto =
        (cameraPhotoPath == null || cameraPhotoPath.trim().isEmpty)
        ? null
        : cameraPhotoPath.trim();

    final existing = await _db.getOptional(
      'SELECT * FROM patokan_hasil WHERE lahan_id = ? AND bulan = ?',
      [plotId, monthYm],
    );

    late final String rowId;
    await _db.writeTransaction((tx) async {
      if (existing != null) {
        rowId = existing['id'] as String;
        await tx.execute(
          '''
          UPDATE patokan_hasil
          SET alasan_rendah = ?, foto_alasan_path = ?, alasan_diterima = NULL
          WHERE id = ?
          ''',
          [reason.dbValue, cleanPhoto, rowId],
        );
      } else {
        rowId = _idGenerator.nextId();
        await tx.execute(
          '''
          INSERT INTO patokan_hasil (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, bulan, wajar_gram, asal,
            alasan_rendah, foto_alasan_path, alasan_diterima
          ) VALUES (?, ?, ?, ?, ?, ?, ?, 'awal', ?, ?, NULL)
          ''',
          [
            rowId,
            now,
            actorAccountId,
            deviceCode,
            plotId,
            monthYm,
            currentFairGram,
            reason.dbValue,
            cleanPhoto,
          ],
        );
      }

      if (cleanPhoto != null) {
        final photoQueueId = _idGenerator.nextId();
        await tx.execute(
          '''
          INSERT INTO antrean_foto (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
          ) VALUES (?, ?, ?, ?, 'patokan_hasil', ?, ?, ?, 0, NULL)
          ''',
          [
            photoQueueId,
            now,
            actorAccountId,
            deviceCode,
            rowId,
            cleanPhoto,
            'patokan_hasil/$photoQueueId.jpg',
          ],
        );
      }
    });

    return (await getBenchmarkForMonth(plotId: plotId, monthYm: monthYm))!;
  }

  /// Owner accepts or rejects a worker's low-yield reason (`UC-19-T5`).
  /// When accepted (`alasan_diterima = 1`), the red month becomes eligible for
  /// future R11 benchmark calculations.
  Future<YieldBenchmarkRecord> respondToLowYieldReason({
    required String plotId,
    required String monthYm,
    required bool accepted,
  }) async {
    await _db.execute(
      '''
      UPDATE patokan_hasil
      SET alasan_diterima = ?
      WHERE lahan_id = ? AND bulan = ?
      ''',
      [accepted ? 1 : 0, plotId, monthYm],
    );
    return (await getBenchmarkForMonth(plotId: plotId, monthYm: monthYm))!;
  }

  Future<YieldBenchmarkRecord?> getBenchmarkForMonth({
    required String plotId,
    required String monthYm,
  }) async {
    final row = await _db.getOptional(
      'SELECT * FROM patokan_hasil WHERE lahan_id = ? AND bulan = ?',
      [plotId, monthYm],
    );
    if (row == null) return null;
    final acc = row['alasan_diterima'] as int?;
    return YieldBenchmarkRecord(
      id: row['id'] as String,
      plotId: row['lahan_id'] as String,
      monthYm: row['bulan'] as String,
      fairGram: row['wajar_gram'] as int,
      source: FairYieldSource.fromDbValue(row['asal'] as String),
      lowYieldReason: row['alasan_rendah'] == null
          ? null
          : LowYieldReason.fromDbValue(row['alasan_rendah'] as String),
      reasonPhotoPath: row['foto_alasan_path'] as String?,
      reasonAccepted: acc == null ? null : acc == 1,
    );
  }

  /// Loads monthly chart series (up to [monthCount] months ending at [endMonthYm])
  /// including fertilizing (`kegiatan_kebun`) and worker-change (`garapan`) markers
  /// (`UC-19-T4`).
  Future<List<MonthlyYieldPoint>> loadMonthlySeries({
    required PlotDetail plotDetail,
    required String endMonthYm,
    int monthCount = 6,
    DateTime? asOfUtc,
  }) async {
    final now = (asOfUtc ?? DateTime.parse(_clock.nowIsoUtc())).toUtc();
    final parts = endMonthYm.split('-');
    var year = int.parse(parts[0]);
    var month = int.parse(parts[1]);

    final months = <String>[];
    for (var i = 0; i < monthCount; i++) {
      months.add('$year-${month.toString().padLeft(2, '0')}');
      month--;
      if (month == 0) {
        month = 12;
        year--;
      }
    }
    final chronological = months.reversed.toList();

    final fertRows = await _db.getAll(
      '''
      SELECT DISTINCT substr(COALESCE(selesai, rencana), 1, 7) AS ym
      FROM kegiatan_kebun
      WHERE lahan_id = ?
        AND (LOWER(pekerjaan) LIKE '%pupuk%' OR LOWER(pekerjaan) LIKE '%mupuk%')
      ''',
      [plotDetail.plot.id],
    );
    final fertMonths = fertRows.map((r) => r['ym'] as String?).whereType<String>().toSet();

    final workerChangeRows = await _db.getAll(
      '''
      SELECT DISTINCT substr(mulai, 1, 7) AS ym
      FROM garapan
      WHERE lahan_id = ?
      ''',
      [plotDetail.plot.id],
    );
    final workerChangeMonths =
        workerChangeRows.map((r) => r['ym'] as String?).whereType<String>().toSet();

    final points = <MonthlyYieldPoint>[];
    for (final ym in chronological) {
      final card = await evaluatePlotForMonth(
        plotDetail: plotDetail,
        monthYm: ym,
        asOfUtc: now,
      );
      points.add(
        MonthlyYieldPoint(
          monthYm: ym,
          actualGram: card.actualGram,
          fairGram: card.fairYield?.proratedGram,
          achievement: card.achievement,
          hasFertilizingMarker: fertMonths.contains(ym),
          hasWorkerChangeMarker: workerChangeMonths.contains(ym),
        ),
      );
    }
    return points;
  }

  /// Evaluates R11, R12, R15, and per-tenancy achievements for one plot in [monthYm].
  Future<PlotMonitoringCard> evaluatePlotForMonth({
    required PlotDetail plotDetail,
    required String monthYm,
    DateTime? asOfUtc,
  }) async {
    final now = (asOfUtc ?? DateTime.parse(_clock.nowIsoUtc())).toUtc();
    final plot = plotDetail.plot;
    final parts = monthYm.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final totalDays = daysInCalendarMonth(year, month);

    final actual = await getMonthlyPlotActual(plotId: plot.id, monthYm: monthYm);
    final unsold = await getMonthlyUnsoldHarvests(
      plotId: plot.id,
      monthYm: monthYm,
    );

    final benchmarkRow = await getBenchmarkForMonth(
      plotId: plot.id,
      monthYm: monthYm,
    );
    final ownerOverride =
        benchmarkRow?.source == FairYieldSource.ownerOverride
        ? benchmarkRow!.fairGram
        : null;

    // Fetch historical months (same month last year + previous 6 months)
    final lastYearYm = '${year - 1}-${month.toString().padLeft(2, '0')}';
    final sameMonthLastYear = await _buildHistoricalMonth(
      plotDetail: plotDetail,
      monthYm: lastYearYm,
      asOfUtc: now,
    );

    final recentHistory = <HistoricalYieldMonth>[];
    var rY = year;
    var rM = month;
    for (var i = 0; i < 6; i++) {
      rM--;
      if (rM == 0) {
        rM = 12;
        rY--;
      }
      final ym = '$rY-${rM.toString().padLeft(2, '0')}';
      final hm = await _buildHistoricalMonth(
        plotDetail: plotDetail,
        monthYm: ym,
        asOfUtc: now,
      );
      if (hm != null) recentHistory.add(hm);
    }

    final intervals = plotDetail.tenancies
        .map((td) => (startYmd: td.tenancy.startDateYmd, endYmd: td.tenancy.stopDateYmd))
        .toList();
    final activeDays = intervals.isEmpty
        ? (now.year == year && now.month == month ? now.day : totalDays)
        : countActiveDaysInMonth(
            year: year,
            month: month,
            asOfDateUtc: now,
            tenancyIntervals: intervals,
            restingUntilYmd:
                plot.status == PlotStatus.resting ? plot.restingUntilYmd : null,
          );

    final fair = plot.status == PlotStatus.resting
        ? null
        : calculateFairYield(
            alreadyProducing: plot.alreadyProducing,
            commodity: plot.commodity,
            areaM2: plot.areaM2,
            activeDays: activeDays,
            totalDaysInMonth: totalDays,
            ownerOverrideFullMonthGram: ownerOverride,
            sameMonthLastYear: sameMonthLastYear,
            recentMonthsNewestFirst: recentHistory,
          );

    final achievement = fair == null
        ? null
        : calculateAchievement(
            actualGram: actual.actualGram,
            fairGram: fair.proratedGram,
            unsoldHarvestGram: unsold.unsoldGram,
            unsoldHarvestCount: unsold.unsoldCount,
          );

    // Per-tenancy achievement when multiple tenancies exist (UC-19-T6)
    final perTenancy = <TenancyAchievementSummary>[];
    for (final td in plotDetail.tenancies) {
      final tActual = await getMonthlyTenancyActualGram(
        plotId: plot.id,
        tenancyId: td.tenancy.id,
        monthYm: monthYm,
      );
      final tArea = td.tenancy.areaM2;
      int? tFair;
      AchievementResult? tAch;
      if (fair != null && tArea != null && tArea > 0 && plot.areaM2 > 0) {
        tFair = roundHalfUp(fair.proratedGram * tArea, plot.areaM2);
        tAch = calculateAchievement(actualGram: tActual, fairGram: tFair);
      }
      perTenancy.add(
        TenancyAchievementSummary(
          tenancyId: td.tenancy.id,
          workerName: td.tenancy.workerName,
          workerAccountId: td.tenancy.workerAccountId,
          areaM2: tArea,
          actualGram: tActual,
          fairGram: tFair,
          achievement: tAch,
        ),
      );
    }

    // Plot average across non-zero recent months (for display alongside per-ha benchmark)
    final nonZeroHistory =
        recentHistory.where((m) => m.actualGram > 0).map((m) => m.actualGram).toList();
    final plotAvg = nonZeroHistory.isEmpty
        ? null
        : roundHalfUp(
            nonZeroHistory.fold(0, (a, b) => a + b),
            nonZeroHistory.length,
          );

    return PlotMonitoringCard(
      plotDetail: plotDetail,
      monthYm: monthYm,
      actualGram: actual.actualGram,
      unverifiedGram: actual.unverifiedGram,
      ownerShareRupiah: actual.ownerShareRupiah,
      unsoldGram: unsold.unsoldGram,
      unsoldHarvestCount: unsold.unsoldCount,
      fairYield: fair,
      achievement: achievement,
      perTenancy: perTenancy,
      plotAverageGram: plotAvg,
    );
  }

  /// Loads the complete Owner Home monitoring summary (`UC-19-T3`, K1–K6):
  /// - 1 total Rupiah across all plots
  /// - Separate rubber kg and oil palm kg (never summed!)
  /// - Sorted lowest achievement first, resting/not-producing at bottom
  /// - Cross-plot kg shift detection for same owner & same worker
  Future<OwnerHomeMonitoringSummary> loadOwnerHomeSummary({
    required String ownerAccountId,
    String? monthYm,
    DateTime? asOfUtc,
  }) async {
    final now = (asOfUtc ?? DateTime.parse(_clock.nowIsoUtc())).toUtc();
    final targetYm = monthYm ??
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
    final plots = await _plotRepository.listOwnerPlots(ownerAccountId);

    final cards = <PlotMonitoringCard>[];
    var totalRupiah = 0;
    var totalRubber = 0;
    var totalPalm = 0;
    var hasRubber = false;
    var hasPalm = false;

    for (final detail in plots) {
      final card = await evaluatePlotForMonth(
        plotDetail: detail,
        monthYm: targetYm,
        asOfUtc: now,
      );
      cards.add(card);
      totalRupiah += card.ownerShareRupiah;
      if (detail.plot.commodity == PlotCommodity.rubber) {
        hasRubber = true;
        totalRubber += card.actualGram;
      } else {
        hasPalm = true;
        totalPalm += card.actualGram;
      }
    }

    final sorted = applyCrossPlotShiftDetectionAndSort(cards);
    return OwnerHomeMonitoringSummary(
      plots: sorted,
      totalOwnerShareRupiah: totalRupiah,
      totalRubberGram: totalRubber,
      totalOilPalmGram: totalPalm,
      hasRubberPlots: hasRubber,
      hasOilPalmPlots: hasPalm,
    );
  }

  Future<HistoricalYieldMonth?> _buildHistoricalMonth({
    required PlotDetail plotDetail,
    required String monthYm,
    required DateTime asOfUtc,
  }) async {
    final actual = await getMonthlyPlotActual(
      plotId: plotDetail.plot.id,
      monthYm: monthYm,
    );
    if (actual.actualGram <= 0) return null;

    final parts = monthYm.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final totalDays = daysInCalendarMonth(year, month);
    final intervals = plotDetail.tenancies
        .map((td) => (startYmd: td.tenancy.startDateYmd, endYmd: td.tenancy.stopDateYmd))
        .toList();
    final activeDays = intervals.isEmpty
        ? totalDays
        : countActiveDaysInMonth(
            year: year,
            month: month,
            asOfDateUtc: asOfUtc,
            tenancyIntervals: intervals,
          );

    final benchmarkRow = await getBenchmarkForMonth(
      plotId: plotDetail.plot.id,
      monthYm: monthYm,
    );
    final baselineFair = benchmarkRow?.fairGram ??
        roundHalfUp(
          plotDetail.plot.areaM2 * fallbackGramPerHa(plotDetail.plot.commodity),
          10000,
        );
    final pct = baselineFair > 0
        ? roundHalfUp(actual.actualGram * 100, baselineFair)
        : null;

    return HistoricalYieldMonth(
      monthYm: monthYm,
      actualGram: actual.actualGram,
      achievementPercent: pct,
      lowYieldReasonAccepted: benchmarkRow?.reasonAccepted == true,
      activeDays: activeDays,
      totalDaysInMonth: totalDays,
    );
  }
}

final monitoringRepositoryProvider = Provider<MonitoringRepository>((ref) {
  return MonitoringRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    plotRepository: ref.watch(plotRepositoryProvider),
  );
});
