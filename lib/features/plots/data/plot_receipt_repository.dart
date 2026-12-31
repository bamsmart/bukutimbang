import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_qr.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Thrown when linking a receipt to a plot whose commodity mismatches the
/// collector's business commodity (`UC-16`, K2).
class PlotCommodityMismatchException implements Exception {
  final PlotCommodity businessCommodity;
  final PlotCommodity plotCommodity;

  const PlotCommodityMismatchException({
    required this.businessCommodity,
    required this.plotCommodity,
  });

  @override
  String toString() =>
      'Komoditas tidak cocok: bisnis ${businessCommodity.dbValue}, '
      'kebun ${plotCommodity.dbValue}';
}

/// Thrown when attempting to link a cancelled or draft receipt retroactively
/// (`UC-16-T7`).
class InvalidReceiptForPlotLinkException implements Exception {
  final String message;

  const InvalidReceiptForPlotLinkException(this.message);

  @override
  String toString() => message;
}

/// Persisted `nota_lahan` record returned by [PlotReceiptRepository].
class PlotReceiptRecord {
  final String id;
  final String plotId;
  final String tenancyId;
  final String? receiptId;
  final String? externalReceiptId;
  final String dateYmd;
  final String collectorName;
  final int? brutoGram;
  final int? deductionGram;
  final int nettoGram;
  final bool estimatedKg;
  final int? pricePerKg;
  final int adjustmentRupiah;
  final String? adjustmentNote;
  final int? valueRupiah;
  final int? ownerShareRupiah;
  final int? workerShareRupiah;
  final String sourceLabel;
  final bool sameParty;
  final bool linkedRetroactively;
  final String? duplicateOfId;
  final String? collectorPaidWorkerAt;
  final String? qualityReason;
  final String? photoPath;
  final String? rejectedByWorkerAt;
  final String? cancelledAt;
  final String createdAt;

  const PlotReceiptRecord({
    required this.id,
    required this.plotId,
    required this.tenancyId,
    this.receiptId,
    this.externalReceiptId,
    required this.dateYmd,
    required this.collectorName,
    this.brutoGram,
    this.deductionGram,
    required this.nettoGram,
    this.estimatedKg = false,
    this.pricePerKg,
    this.adjustmentRupiah = 0,
    this.adjustmentNote,
    this.valueRupiah,
    this.ownerShareRupiah,
    this.workerShareRupiah,
    required this.sourceLabel,
    this.sameParty = false,
    this.linkedRetroactively = false,
    this.duplicateOfId,
    this.collectorPaidWorkerAt,
    this.qualityReason,
    this.photoPath,
    this.rejectedByWorkerAt,
    this.cancelledAt,
    required this.createdAt,
  });

  bool get isActiveForTotals =>
      cancelledAt == null &&
      rejectedByWorkerAt == null &&
      duplicateOfId == null;
}

/// Outcome of retroactive linking (`UC-16-T7`).
class RetroactiveLinkResult {
  final List<PlotReceiptRecord> createdPlotReceipts;
  final int totalOwnerShareRupiah;
  final int existingDebtDeductedRupiah;
  final bool debtDeductionExceededWorkerShare;
  final int debtExcessRupiah;

  const RetroactiveLinkResult({
    required this.createdPlotReceipts,
    required this.totalOwnerShareRupiah,
    required this.existingDebtDeductedRupiah,
    required this.debtDeductionExceededWorkerShare,
    required this.debtExcessRupiah,
  });
}

/// Repository for `UC-16` (`nota_lahan` creation during receipt lock,
/// retroactive linking, manual code resolution, and worker rejection).
class PlotReceiptRepository {
  final PowerSyncDatabase _db;
  final IdGenerator _idGenerator;
  final Clock _clock;
  final CashLedger _cashLedger;

  const PlotReceiptRepository({
    required PowerSyncDatabase db,
    required IdGenerator idGenerator,
    required Clock clock,
    CashLedger cashLedger = const CashLedger(),
  }) : _db = db,
       _idGenerator = idGenerator,
       _clock = clock,
       _cashLedger = cashLedger;

  /// Writes `nota_lahan` and `buku_kas(bagian_pemilik)` rows inside an existing
  /// SQLite write transaction so UC-16 and UC-09 stay strictly atomic (`UC-16-T4`).
  static Future<List<PlotReceiptRecord>> writePlotLinksInTx(
    SqliteWriteContext tx, {
    required IdGenerator idGenerator,
    required CashLedger cashLedger,
    required String nowIsoUtc,
    required String actorAccountId,
    required String deviceCode,
    required String receiptId,
    required String businessCommodityRaw,
    required String collectorName,
    required String dateYmd,
    required int totalNettoGram,
    required int? totalValueRupiah,
    required int? totalBrutoGram,
    required int? totalDeductionGram,
    required int adjustmentRupiah,
    required String? adjustmentNote,
    required int? avgPricePerKg,
    required List<PlotAllocationInput> plotAllocations,
    required bool linkedRetroactively,
  }) async {
    if (plotAllocations.isEmpty) return const [];

    final businessCommodity = PlotCommodity.fromDbValue(businessCommodityRaw);
    for (final alloc in plotAllocations) {
      if (alloc.commodity != businessCommodity) {
        throw PlotCommodityMismatchException(
          businessCommodity: businessCommodity,
          plotCommodity: alloc.commodity,
        );
      }
    }

    final splitResults = allocateReceiptToPlots(
      totalNettoGram: totalNettoGram,
      totalValueRupiah: totalValueRupiah,
      totalBrutoGram: totalBrutoGram,
      totalDeductionGram: totalDeductionGram,
      adjustmentRupiah: adjustmentRupiah,
      allocations: plotAllocations,
    );

    final created = <PlotReceiptRecord>[];
    for (final item in splitResults) {
      final plotReceiptId = idGenerator.nextId();
      await tx.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, nota_id, nota_luar_id,
          tanggal, nama_pengepul, bruto_gram, potongan_gram, netto_gram,
          kg_perkiraan, harga_per_kg, penyesuaian, keterangan_penyesuaian,
          nilai, bagian_pemilik, bagian_penggarap,
          label_sumber, pihak_sama, dihubungkan_susulan,
          ganda_dari_id, uang_diterima_pada, alasan_mutu, foto_path,
          ditolak_penggarap_pada, dibatalkan_pada
        ) VALUES (
          ?, ?, ?, ?,
          ?, ?, ?, NULL,
          ?, ?, ?, ?, ?,
          ?, ?, ?, ?,
          ?, ?, ?,
          'dari_pengepul', ?, ?,
          NULL, NULL, NULL, NULL,
          NULL, NULL
        )
        ''',
        [
          plotReceiptId,
          nowIsoUtc,
          actorAccountId,
          deviceCode,
          item.plotId,
          item.tenancyId,
          receiptId,
          dateYmd,
          collectorName,
          item.brutoGram,
          item.deductionGram,
          item.nettoGram,
          item.estimatedKg ? 1 : 0,
          avgPricePerKg,
          item.adjustmentRupiah,
          item.adjustmentRupiah != 0 ? adjustmentNote : null,
          item.valueRupiah,
          item.ownerShareRupiah,
          item.workerShareRupiah,
          item.sameParty ? 1 : 0,
          linkedRetroactively ? 1 : 0,
        ],
      );

      if (item.ownerShareRupiah != null && item.ownerShareRupiah! > 0) {
        await cashLedger.writeEntry(
          tx,
          id: idGenerator.nextId(),
          createdAt: nowIsoUtc,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.workerOwner,
          type: LedgerEntryType.ownerShare,
          amount: item.ownerShareRupiah!,
          source: LedgerSource.nonCash,
          plotId: item.plotId,
          tenancyId: item.tenancyId,
          plotReceiptId: plotReceiptId,
          note: linkedRetroactively
              ? 'Dihubungkan susulan dari pengepul'
              : 'Dari pengepul',
        );
      }

      created.add(
        PlotReceiptRecord(
          id: plotReceiptId,
          plotId: item.plotId,
          tenancyId: item.tenancyId,
          receiptId: receiptId,
          dateYmd: dateYmd,
          collectorName: collectorName,
          brutoGram: item.brutoGram,
          deductionGram: item.deductionGram,
          nettoGram: item.nettoGram,
          estimatedKg: item.estimatedKg,
          pricePerKg: avgPricePerKg,
          adjustmentRupiah: item.adjustmentRupiah,
          adjustmentNote: item.adjustmentRupiah != 0 ? adjustmentNote : null,
          valueRupiah: item.valueRupiah,
          ownerShareRupiah: item.ownerShareRupiah,
          workerShareRupiah: item.workerShareRupiah,
          sourceLabel: 'dari_pengepul',
          sameParty: item.sameParty,
          linkedRetroactively: linkedRetroactively,
          createdAt: nowIsoUtc,
        ),
      );
    }

    return created;
  }

  /// Resolves the effective owner share basis points (`aturan_bagi` or
  /// `cara_upah = 'upah'`) for [tenancyId] on [dateYmd] (**R4**).
  static Future<int> resolveEffectiveOwnerShareBpInTx(
    SqliteWriteContext tx, {
    required String tenancyId,
    required String dateYmd,
  }) async {
    final tenancyRow = await tx.getOptional(
      'SELECT cara_upah FROM garapan WHERE id = ?',
      [tenancyId],
    );
    if (tenancyRow != null && tenancyRow['cara_upah'] == WageMode.wage.dbValue) {
      return shareFullOwnerBp;
    }

    final ruleRow = await tx.getOptional(
      '''
      SELECT bagian_pemilik_bp
      FROM aturan_bagi
      WHERE garapan_id = ?
        AND disetujui_pemilik_pada IS NOT NULL
        AND disetujui_penggarap_pada IS NOT NULL
        AND berlaku_dari <= ?
      ORDER BY berlaku_dari DESC, dibuat_pada DESC
      LIMIT 1
      ''',
      [tenancyId, dateYmd],
    );
    if (ruleRow != null) {
      return ruleRow['bagian_pemilik_bp'] as int;
    }

    final fallbackRow = await tx.getOptional(
      '''
      SELECT bagian_pemilik_bp
      FROM aturan_bagi
      WHERE garapan_id = ?
        AND disetujui_pemilik_pada IS NOT NULL
        AND disetujui_penggarap_pada IS NOT NULL
      ORDER BY berlaku_dari ASC, dibuat_pada ASC
      LIMIT 1
      ''',
      [tenancyId],
    );
    if (fallbackRow != null) {
      return fallbackRow['bagian_pemilik_bp'] as int;
    }

    final anyRow = await tx.getOptional(
      '''
      SELECT bagian_pemilik_bp
      FROM aturan_bagi
      WHERE garapan_id = ?
      ORDER BY berlaku_dari DESC, dibuat_pada DESC
      LIMIT 1
      ''',
      [tenancyId],
    );
    return (anyRow?['bagian_pemilik_bp'] as int?) ?? 0;
  }

  /// Atomically cancels all active `nota_lahan` linked to collector [receiptId]
  /// and reverses their unreversed `buku_kas(bagian_pemilik)` rows (`ENH-03`,
  /// `UC-13-T4`). Returns the cancelled records so callers can recreate links
  /// for a replacement receipt if needed.
  static Future<List<PlotReceiptRecord>> cancelPlotReceiptsForReceiptInTx(
    SqliteWriteContext tx, {
    required IdGenerator idGenerator,
    required CashLedger cashLedger,
    required String nowIsoUtc,
    required String actorAccountId,
    required String deviceCode,
    required String receiptId,
    required String reasonNote,
  }) async {
    final linkedRows = await tx.getAll(
      '''
      SELECT *
      FROM nota_lahan
      WHERE nota_id = ? AND dibatalkan_pada IS NULL
      ORDER BY dibuat_pada ASC
      ''',
      [receiptId],
    );
    if (linkedRows.isEmpty) return const [];

    final cancelled = <PlotReceiptRecord>[];
    for (final pr in linkedRows) {
      final plotReceiptId = pr['id'] as String;
      await tx.execute(
        'UPDATE nota_lahan SET dibatalkan_pada = ? WHERE id = ?',
        [nowIsoUtc, plotReceiptId],
      );
      final ownerShareRows = await tx.getAll(
        '''
        SELECT b.id FROM buku_kas b
        WHERE b.nota_lahan_id = ?
          AND b.buku = 'penggarap_pemilik'
          AND b.jenis = 'bagian_pemilik'
          AND NOT EXISTS (
            SELECT 1 FROM buku_kas rev
            WHERE rev.jenis = 'pembalik' AND rev.membalik_id = b.id
          )
        ''',
        [plotReceiptId],
      );
      for (final os in ownerShareRows) {
        await cashLedger.writeReversal(
          tx,
          id: idGenerator.nextId(),
          createdAt: nowIsoUtc,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          reversesId: os['id'] as String,
          note: reasonNote,
        );
      }
      cancelled.add(mapPlotReceiptRow(pr));
    }
    return cancelled;
  }

  /// Finalizes pending `nota_lahan` rows (`nilai IS NULL`) when a
  /// `harga_menyusul` collector receipt gets its prices filled (`ENH-03`,
  /// `UC-12`). Computes `nilai`, `bagian_pemilik`, `bagian_penggarap` via
  /// **R5** + **R4** and writes `buku_kas(bagian_pemilik)` in the same tx.
  static Future<void> finalizePendingPlotReceiptsForReceiptInTx(
    SqliteWriteContext tx, {
    required IdGenerator idGenerator,
    required CashLedger cashLedger,
    required String nowIsoUtc,
    required String actorAccountId,
    required String deviceCode,
    required String receiptId,
    required int totalValueRupiah,
    required int? avgPricePerKg,
  }) async {
    final pendingRows = await tx.getAll(
      '''
      SELECT *
      FROM nota_lahan
      WHERE nota_id = ?
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
        AND nilai IS NULL
      ORDER BY dibuat_pada ASC
      ''',
      [receiptId],
    );
    if (pendingRows.isEmpty) return;

    final weights = pendingRows.map((r) => r['netto_gram'] as int).toList();
    final splitValues = splitProportionalR5(
      totalAmount: totalValueRupiah,
      weights: weights,
    );

    for (var i = 0; i < pendingRows.length; i++) {
      final row = pendingRows[i];
      final plotReceiptId = row['id'] as String;
      final plotId = row['lahan_id'] as String;
      final tenancyId = row['garapan_id'] as String;
      final dateYmd = row['tanggal'] as String;
      final valueRupiah = splitValues[i];

      final ownerShareBp = await resolveEffectiveOwnerShareBpInTx(
        tx,
        tenancyId: tenancyId,
        dateYmd: dateYmd,
      );
      final share = calculateShareSplit(
        valueRupiah: valueRupiah,
        ownerShareBp: ownerShareBp,
      );

      await tx.execute(
        '''
        UPDATE nota_lahan
        SET harga_per_kg = ?,
            nilai = ?,
            bagian_pemilik = ?,
            bagian_penggarap = ?
        WHERE id = ?
        ''',
        [
          avgPricePerKg,
          valueRupiah,
          share.ownerShareRupiah,
          share.workerShareRupiah,
          plotReceiptId,
        ],
      );

      if (share.ownerShareRupiah > 0) {
        await cashLedger.writeEntry(
          tx,
          id: idGenerator.nextId(),
          createdAt: nowIsoUtc,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.workerOwner,
          type: LedgerEntryType.ownerShare,
          amount: share.ownerShareRupiah,
          source: LedgerSource.nonCash,
          plotId: plotId,
          tenancyId: tenancyId,
          plotReceiptId: plotReceiptId,
          note: 'Harga menyusul selesai',
        );
      }
    }
  }

  /// Recreates `nota_lahan` + `buku_kas(bagian_pemilik)` rows for a replacement
  /// receipt during correction (`ENH-03`, `UC-13-T4`), preserving proportional
  /// plot weights and using the effective `aturan_bagi` on [dateYmd].
  /// Never reopens a completed `penyelesaian`.
  static Future<List<PlotReceiptRecord>> recreatePlotLinksForCorrectionInTx(
    SqliteWriteContext tx, {
    required IdGenerator idGenerator,
    required CashLedger cashLedger,
    required String nowIsoUtc,
    required String actorAccountId,
    required String deviceCode,
    required String newReceiptId,
    required String businessCommodityRaw,
    required String collectorName,
    required String dateYmd,
    required int newTotalNettoGram,
    required int? newTotalValueRupiah,
    required int? newTotalBrutoGram,
    required int? newTotalDeductionGram,
    required int newAdjustmentRupiah,
    required String? newAdjustmentNote,
    required int? newAvgPricePerKg,
    required List<PlotReceiptRecord> previousLinks,
  }) async {
    final activePrevious = previousLinks
        .where((l) => l.rejectedByWorkerAt == null)
        .toList(growable: false);
    if (activePrevious.isEmpty) return const [];

    final proratedNettos = splitProportionalR5(
      totalAmount: newTotalNettoGram,
      weights: activePrevious.map((l) => l.nettoGram).toList(),
    );

    final inputs = <PlotAllocationInput>[];
    for (var i = 0; i < activePrevious.length; i++) {
      final prev = activePrevious[i];
      final plotRow = await tx.getOptional(
        'SELECT nama, komoditas FROM lahan WHERE id = ?',
        [prev.plotId],
      );
      final plotName = (plotRow?['nama'] as String?) ?? '';
      final plotCommodityRaw =
          (plotRow?['komoditas'] as String?) ?? businessCommodityRaw;
      final ownerShareBp = await resolveEffectiveOwnerShareBpInTx(
        tx,
        tenancyId: prev.tenancyId,
        dateYmd: dateYmd,
      );
      inputs.add(
        PlotAllocationInput(
          plotId: prev.plotId,
          tenancyId: prev.tenancyId,
          plotName: plotName,
          commodity: PlotCommodity.fromDbValue(plotCommodityRaw),
          ownerShareBp: ownerShareBp,
          nettoGram: proratedNettos[i],
          sameParty: prev.sameParty,
          estimatedKg: prev.estimatedKg,
        ),
      );
    }

    return writePlotLinksInTx(
      tx,
      idGenerator: idGenerator,
      cashLedger: cashLedger,
      nowIsoUtc: nowIsoUtc,
      actorAccountId: actorAccountId,
      deviceCode: deviceCode,
      receiptId: newReceiptId,
      businessCommodityRaw: businessCommodityRaw,
      collectorName: collectorName,
      dateYmd: dateYmd,
      totalNettoGram: newTotalNettoGram,
      totalValueRupiah: newTotalValueRupiah,
      totalBrutoGram: newTotalBrutoGram,
      totalDeductionGram: newTotalDeductionGram,
      adjustmentRupiah: newAdjustmentRupiah,
      adjustmentNote: newAdjustmentNote,
      avgPricePerKg: newAvgPricePerKg,
      plotAllocations: inputs,
      linkedRetroactively: activePrevious.every((l) => l.linkedRetroactively),
    );
  }

  /// Retroactively links an already-locked (`terkunci` or `harga_menyusul`)
  /// collector receipt to one or more plots (`UC-16-T7`, K4).
  ///
  /// - Rejects cancelled (`dibatalkan`) or draft (`draf`) receipts.
  /// - Never modifies `nota` (`kg`, `harga`, `total_nilai`) or prior payment
  ///   rows in `buku_kas`.
  /// - Calculates full `bagian_pemilik` and reports if prior `potong_utang`
  ///   already exceeded the worker's share so both collector and worker can be
  ///   notified.
  Future<RetroactiveLinkResult> linkLockedReceiptToPlots({
    required String receiptId,
    required List<PlotAllocationInput> plotAllocations,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (plotAllocations.isEmpty) {
      throw ArgumentError('Minimal satu kebun harus dipilih');
    }

    late RetroactiveLinkResult result;
    final cleanCode = deviceCode.trim().toUpperCase();
    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      final notaRow = await tx.getOptional(
        '''
        SELECT n.id, n.bisnis_id, n.sesi_id, n.anggota_id, n.status,
               n.total_netto_gram, n.penyesuaian, n.keterangan_penyesuaian,
               n.total_nilai, n.nota_akar_id,
               b.nama AS bisnis_nama, b.komoditas AS bisnis_komoditas,
               s.tanggal AS sesi_tanggal
        FROM nota n
        JOIN bisnis b ON b.id = n.bisnis_id
        JOIN sesi_timbang s ON s.id = n.sesi_id
        WHERE n.id = ?
        ''',
        [receiptId],
      );
      if (notaRow == null) {
        throw InvalidReceiptForPlotLinkException(
          'Nota tidak ditemukan: $receiptId',
        );
      }

      final status = notaRow['status'] as String;
      if (status == 'dibatalkan') {
        throw const InvalidReceiptForPlotLinkException(
          'Nota yang sudah dibatalkan tidak dapat dihubungkan ke kebun.',
        );
      }
      if (status == 'draf') {
        throw const InvalidReceiptForPlotLinkException(
          'Kunci nota terlebih dahulu atau pindai sebelum mengunci.',
        );
      }

      final existingLink = await tx.getOptional(
        '''
        SELECT id FROM nota_lahan
        WHERE nota_id = ? AND dibatalkan_pada IS NULL
        LIMIT 1
        ''',
        [receiptId],
      );
      if (existingLink != null) {
        throw const InvalidReceiptForPlotLinkException(
          'Nota ini sudah terhubung ke kebun.',
        );
      }

      final itemAgg = await tx.getOptional(
        '''
        SELECT
          COALESCE(SUM(bruto_gram), 0) AS total_bruto,
          COALESCE(SUM(potongan_gram), 0) AS total_potongan,
          COALESCE(SUM(netto_gram), 0) AS total_netto,
          SUM(nilai) AS total_item_nilai,
          COUNT(CASE WHEN nilai IS NULL THEN 1 END) AS missing_price_count
        FROM timbangan
        WHERE nota_id = ?
        ''',
        [receiptId],
      );

      final totalNetto = notaRow['total_netto_gram'] as int;
      final totalBruto = (itemAgg?['total_bruto'] as int?) ?? totalNetto;
      final totalPotongan = (itemAgg?['total_potongan'] as int?) ?? 0;
      final missingPrice = (itemAgg?['missing_price_count'] as int?) ?? 0;
      final totalItemValue = itemAgg?['total_item_nilai'] as int?;
      final int? avgPricePerKg =
          (missingPrice == 0 && totalItemValue != null && totalNetto > 0)
          ? roundHalfUp(totalItemValue * 1000, totalNetto)
          : null;

      final totalValue = notaRow['total_nilai'] as int?;
      final adjustment = (notaRow['penyesuaian'] as int?) ?? 0;
      final adjustmentNote = notaRow['keterangan_penyesuaian'] as String?;

      final created = await writePlotLinksInTx(
        tx,
        idGenerator: _idGenerator,
        cashLedger: _cashLedger,
        nowIsoUtc: now,
        actorAccountId: actorAccountId,
        deviceCode: cleanCode,
        receiptId: receiptId,
        businessCommodityRaw: notaRow['bisnis_komoditas'] as String,
        collectorName: notaRow['bisnis_nama'] as String,
        dateYmd: notaRow['sesi_tanggal'] as String,
        totalNettoGram: totalNetto,
        totalValueRupiah: totalValue,
        totalBrutoGram: totalBruto,
        totalDeductionGram: totalPotongan,
        adjustmentRupiah: adjustment,
        adjustmentNote: adjustmentNote,
        avgPricePerKg: avgPricePerKg,
        plotAllocations: plotAllocations,
        linkedRetroactively: true,
      );

      final totalOwnerShare = created.fold<int>(
        0,
        (sum, r) => sum + (r.ownerShareRupiah ?? 0),
      );

      // Check existing `potong_utang` on this receipt's root id (net of reversals).
      final rootReceiptId = (notaRow['nota_akar_id'] as String?) ?? receiptId;
      final debtAgg = await tx.getOptional(
        '''
        SELECT COALESCE(SUM(-efek_utang), 0) AS total_potong
        FROM buku_kas
        WHERE nota_akar_id = ?
          AND buku = 'pengepul_anggota'
          AND (jenis = 'potong_utang' OR (jenis = 'pembalik' AND efek_utang > 0))
        ''',
        [rootReceiptId],
      );
      final rawDeducted = (debtAgg?['total_potong'] as int?) ?? 0;
      final existingDebtDeducted = rawDeducted > 0 ? rawDeducted : 0;

      final workerShareCap = totalValue != null
          ? (totalValue - totalOwnerShare)
          : null;
      final exceeded =
          workerShareCap != null && existingDebtDeducted > workerShareCap;
      final excess = exceeded ? existingDebtDeducted - workerShareCap : 0;

      result = RetroactiveLinkResult(
        createdPlotReceipts: created,
        totalOwnerShareRupiah: totalOwnerShare,
        existingDebtDeductedRupiah: existingDebtDeducted,
        debtDeductionExceededWorkerShare: exceeded,
        debtExcessRupiah: excess,
      );
    });

    return result;
  }

  /// Resolves a manually typed 8–10 char plot code from local SQLite when
  /// available (`UC-16-T2` camera-unavailable fallback).
  Future<SignedPlotQrPayload?> resolveTypedPlotCode(String rawCode) async {
    final clean = rawCode.trim().toUpperCase();
    if (clean.isEmpty) return null;

    final row = await _db.getOptional(
      '''
      SELECT k.kode, k.lahan_id, k.garapan_id,
             l.nama AS nama_lahan, l.komoditas, l.pemilik_akun_id, l.status AS lahan_status,
             g.penggarap_akun_id, g.status AS garapan_status
      FROM kode_lahan k
      JOIN lahan l ON l.id = k.lahan_id
      JOIN garapan g ON g.id = k.garapan_id
      WHERE UPPER(k.kode) = ?
        AND k.aktif = 1
        AND k.dimatikan_pada IS NULL
      ORDER BY k.dibuat_pada DESC
      LIMIT 1
      ''',
      [clean],
    );
    if (row == null) return null;
    if ((row['lahan_status'] as String) != 'aktif' ||
        (row['garapan_status'] as String) != 'aktif') {
      return null;
    }

    final tenancyId = row['garapan_id'] as String;
    final today = _clock.localToday().toIso8601String().substring(0, 10);
    final ruleRow = await _db.getOptional(
      '''
      SELECT bagian_pemilik_bp
      FROM aturan_bagi
      WHERE garapan_id = ?
        AND disetujui_pemilik_pada IS NOT NULL
        AND disetujui_penggarap_pada IS NOT NULL
        AND berlaku_dari <= ?
      ORDER BY berlaku_dari DESC, dibuat_pada DESC
      LIMIT 1
      ''',
      [tenancyId, today],
    );
    if (ruleRow == null) return null;

    return SignedPlotQrPayload(
      code: (row['kode'] as String).toUpperCase(),
      plotId: row['lahan_id'] as String,
      tenancyId: tenancyId,
      plotName: row['nama_lahan'] as String,
      commodity: PlotCommodity.fromDbValue(row['komoditas'] as String),
      ownerShareBp: ruleRow['bagian_pemilik_bp'] as int,
      ownerAccountId: row['pemilik_akun_id'] as String?,
      workerAccountId: row['penggarap_akun_id'] as String?,
      issuedAtIso: _clock.nowIsoUtc(),
    );
  }

  /// Returns `true` if [memberId] has previously been linked to a share-crop
  /// plot on this collector device (`UC-16-T2` "Dari kebun mana?" trigger).
  Future<bool> memberHasLinkedPlotHistory(String memberId) async {
    final row = await _db.getOptional(
      '''
      SELECT 1 AS found
      FROM nota_lahan nl
      JOIN nota n ON n.id = nl.nota_id
      WHERE n.anggota_id = ?
        AND nl.dibatalkan_pada IS NULL
      LIMIT 1
      ''',
      [memberId],
    );
    return row != null;
  }

  /// Lists `nota_lahan` rows linked to collector [receiptId].
  Future<List<PlotReceiptRecord>> listLinksForReceipt(String receiptId) async {
    final rows = await _db.getAll(
      '''
      SELECT *
      FROM nota_lahan
      WHERE nota_id = ?
      ORDER BY dibuat_pada ASC
      ''',
      [receiptId],
    );
    return rows.map(mapPlotReceiptRow).toList();
  }

  /// Worker rejects a `nota_lahan` ("Bukan panen dari kebun ini", `UC-16-T5`).
  ///
  /// Marks `ditolak_penggarap_pada`, inserts a `pemeriksaan` entry explaining
  /// the rejection, and writes a `pembalik` in `buku_kas` for `bagian_pemilik`
  /// so the rejected receipt is excluded from totals & balances until resolved.
  Future<void> rejectPlotReceipt({
    required String plotReceiptId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Alasan penolakan wajib diisi');
    }

    final now = _clock.nowIsoUtc();
    final cleanCode = deviceCode.trim().toUpperCase();

    await _db.writeTransaction((tx) async {
      final row = await tx.getOptional(
        'SELECT * FROM nota_lahan WHERE id = ?',
        [plotReceiptId],
      );
      if (row == null) {
        throw StateError('Nota kebun tidak ditemukan: $plotReceiptId');
      }
      if (row['ditolak_penggarap_pada'] != null) {
        return;
      }

      await tx.execute(
        '''
        UPDATE nota_lahan
        SET ditolak_penggarap_pada = ?
        WHERE id = ?
        ''',
        [now, plotReceiptId],
      );

      await tx.execute(
        '''
        INSERT INTO pemeriksaan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, nota_lahan_id, kabar_panen_id,
          jenis, pesan, dijelaskan_pada, penjelasan,
          penjelasan_ditolak_pada, alasan_ditolak
        ) VALUES (
          ?, ?, ?, ?,
          ?, ?, ?, NULL,
          'ditolak_penggarap', ?, ?, ?,
          NULL, NULL
        )
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          cleanCode,
          row['lahan_id'] as String,
          row['garapan_id'] as String,
          plotReceiptId,
          'Penggarap menyatakan nota ini bukan panen dari kebun ini.',
          now,
          cleanReason,
        ],
      );

      // Reverse any unreversed `bagian_pemilik` ledger entry tied to this rejected receipt.
      final ledgerRows = await tx.getAll(
        '''
        SELECT b.id
        FROM buku_kas b
        WHERE b.nota_lahan_id = ?
          AND b.buku = 'penggarap_pemilik'
          AND b.jenis = 'bagian_pemilik'
          AND NOT EXISTS (
            SELECT 1 FROM buku_kas rev
            WHERE rev.jenis = 'pembalik' AND rev.membalik_id = b.id
          )
        ''',
        [plotReceiptId],
      );
      for (final lr in ledgerRows) {
        await _cashLedger.writeReversal(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: cleanCode,
          reversesId: lr['id'] as String,
          note: 'Ditolak penggarap: $cleanReason',
        );
      }
    });
  }

  /// Helper to map a SQLite row to [PlotReceiptRecord].
  static PlotReceiptRecord mapPlotReceiptRow(Map<String, dynamic> row) {
    return PlotReceiptRecord(
      id: row['id'] as String,
      plotId: row['lahan_id'] as String,
      tenancyId: row['garapan_id'] as String,
      receiptId: row['nota_id'] as String?,
      externalReceiptId: row['nota_luar_id'] as String?,
      dateYmd: row['tanggal'] as String,
      collectorName: row['nama_pengepul'] as String,
      brutoGram: row['bruto_gram'] as int?,
      deductionGram: row['potongan_gram'] as int?,
      nettoGram: row['netto_gram'] as int,
      estimatedKg: ((row['kg_perkiraan'] as int?) ?? 0) == 1,
      pricePerKg: row['harga_per_kg'] as int?,
      adjustmentRupiah: (row['penyesuaian'] as int?) ?? 0,
      adjustmentNote: row['keterangan_penyesuaian'] as String?,
      valueRupiah: row['nilai'] as int?,
      ownerShareRupiah: row['bagian_pemilik'] as int?,
      workerShareRupiah: row['bagian_penggarap'] as int?,
      sourceLabel: (row['label_sumber'] as String?) ?? 'dicatat_sendiri',
      sameParty: ((row['pihak_sama'] as int?) ?? 0) == 1,
      linkedRetroactively: ((row['dihubungkan_susulan'] as int?) ?? 0) == 1,
      duplicateOfId: row['ganda_dari_id'] as String?,
      collectorPaidWorkerAt: row['uang_diterima_pada'] as String?,
      qualityReason: row['alasan_mutu'] as String?,
      photoPath: row['foto_path'] as String?,
      rejectedByWorkerAt: row['ditolak_penggarap_pada'] as String?,
      cancelledAt: row['dibatalkan_pada'] as String?,
      createdAt: (row['dibuat_pada'] as String?) ?? '',
    );
  }
}

final plotReceiptRepositoryProvider = Provider<PlotReceiptRepository>((ref) {
  return PlotReceiptRepository(
    db: ref.watch(databaseProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
  );
});
