import 'dart:math';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/plots/data/plot_receipt_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/receipts/domain/correction.dart';
import 'package:bukutimbang/features/receipts/domain/price_pending.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_link.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Repository for UC-09, UC-12, UC-13, and UC-16 atomic plot linking:
/// - `nota` locking, `harga_menyusul`, advance payments, bulk price filling
/// - `tautan_nota` share links & `tanggapan_nota` feedback/dispute replies
/// - single & bulk receipt corrections, cancellations, and offline conflict detection
/// - atomic `nota_lahan` + `bagian_pemilik` creation on lock (`UC-16-T4`)
class ReceiptRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final CashLedger _cashLedger;

  const ReceiptRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
    CashLedger cashLedger = const CashLedger(),
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator,
       _cashLedger = cashLedger;

  /// Atomically locks a draft receipt (`UC-09-T1`) without plot links.
  Future<Receipt> lockReceipt({
    required String receiptId,
    required String actorAccountId,
    required String deviceCode,
    Future<void> Function()? onBeforeCommitForTest,
  }) {
    return lockReceiptWithPlots(
      receiptId: receiptId,
      actorAccountId: actorAccountId,
      deviceCode: deviceCode,
      plotAllocations: const [],
      onBeforeCommitForTest: onBeforeCommitForTest,
    );
  }

  /// Atomically locks a draft receipt AND writes linked `nota_lahan` +
  /// `buku_kas(bagian_pemilik)` rows in the exact same SQLite transaction
  /// (`UC-09-T1` + `UC-16-T4`).
  Future<Receipt> lockReceiptWithPlots({
    required String receiptId,
    required String actorAccountId,
    required String deviceCode,
    List<PlotAllocationInput> plotAllocations = const [],
    Future<void> Function()? onBeforeCommitForTest,
  }) async {
    late Receipt result;

    await _db.writeTransaction((tx) async {
      final row = await _selectReceiptRow(tx, receiptId);
      if (row == null) {
        throw StateError('Nota tidak ditemukan: $receiptId');
      }
      final existing = _mapReceipt(row);

      if (existing.status == ReceiptStatus.locked) {
        result = existing;
        return;
      }
      if (existing.status == ReceiptStatus.cancelled) {
        throw ReceiptLockedException(receiptId);
      }
      _rejectCorrectionDraft(existing);

      final itemRows = await tx.getAll(
        '''
        SELECT bruto_gram, potongan_gram, netto_gram, nilai
        FROM timbangan
        WHERE nota_id = ?
        ORDER BY urutan ASC
        ''',
        [receiptId],
      );
      if (itemRows.isEmpty) {
        throw StateError('Nota tidak dapat dikunci tanpa timbangan');
      }

      final totals = calculateReceiptTotals(
        itemNettoGrams: itemRows.map((r) => r['netto_gram'] as int).toList(),
        itemValuesRupiah: itemRows.map((r) => r['nilai'] as int?).toList(),
        adjustmentRupiah: existing.adjustmentRupiah,
        adjustmentNote: existing.adjustmentNote,
      );

      final nextStatus = totals.totalRupiah != null
          ? ReceiptStatus.locked
          : ReceiptStatus.pricePending;

      if (!isValidReceiptStatusTransition(existing.status, nextStatus)) {
        throw ReceiptLockedException(receiptId);
      }

      final cleanCode = deviceCode.trim().toUpperCase();
      final assignedNumber = existing.number.trim().isNotEmpty
          ? existing.number.trim()
          : await _nextDeviceReceiptNumber(tx, cleanCode);
      final rootReceiptId = existing.rootReceiptId.trim().isNotEmpty
          ? existing.rootReceiptId
          : existing.id;
      final now = _clock.nowIsoUtc();
      final lockedAt = nextStatus == ReceiptStatus.locked ? now : null;

      await tx.execute(
        '''
        UPDATE nota
        SET nomor = ?,
            status = ?,
            total_netto_gram = ?,
            total_nilai = ?,
            nota_akar_id = ?,
            dikunci_pada = ?
        WHERE id = ?
        ''',
        [
          assignedNumber,
          nextStatus.dbValue,
          totals.totalNettoGram,
          totals.totalRupiah,
          rootReceiptId,
          lockedAt,
          receiptId,
        ],
      );

      if (nextStatus == ReceiptStatus.locked &&
          totals.totalRupiah != null &&
          totals.totalRupiah! > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: cleanCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.harvestValue,
          amount: totals.totalRupiah!,
          source: LedgerSource.nonCash,
          businessId: existing.businessId,
          memberId: existing.memberId,
          rootReceiptId: rootReceiptId,
          note: assignedNumber,
        );
      }

      await _writePlotLinksOnLock(
        tx,
        existing: existing,
        itemRows: itemRows,
        totalNettoGram: totals.totalNettoGram,
        totalValueRupiah: totals.totalRupiah,
        plotAllocations: plotAllocations,
        actorAccountId: actorAccountId,
        deviceCode: cleanCode,
        nowIso: now,
      );

      if (onBeforeCommitForTest != null) {
        await onBeforeCommitForTest();
      }

      result = Receipt(
        id: existing.id,
        businessId: existing.businessId,
        sessionId: existing.sessionId,
        memberId: existing.memberId,
        number: assignedNumber,
        status: nextStatus,
        totalNettoGram: totals.totalNettoGram,
        adjustmentRupiah: existing.adjustmentRupiah,
        adjustmentNote: existing.adjustmentNote,
        totalValueRupiah: totals.totalRupiah,
        rootReceiptId: rootReceiptId,
        correctsReceiptId: existing.correctsReceiptId,
        correctionReason: existing.correctionReason,
        delivererName: existing.delivererName,
        lockedAt: lockedAt,
        createdAt: existing.createdAt,
        deviceCode: existing.deviceCode,
      );
    });

    return result;
  }

  /// Writes the plots scanned before locking as `nota_lahan`. With
  /// [totalValueRupiah] null (`harga_menyusul`) the shares are filled in later
  /// by [fillPendingPrices].
  Future<void> _writePlotLinksOnLock(
    SqliteWriteContext tx, {
    required Receipt existing,
    required List<Map<String, dynamic>> itemRows,
    required int totalNettoGram,
    required int? totalValueRupiah,
    required List<PlotAllocationInput> plotAllocations,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) async {
    if (plotAllocations.isEmpty) return;
    final metaRow = await tx.getOptional(
      '''
      SELECT b.nama AS bisnis_nama, b.komoditas AS bisnis_komoditas,
             s.tanggal AS sesi_tanggal
      FROM bisnis b
      JOIN sesi_timbang s ON s.id = ?
      WHERE b.id = ?
      ''',
      [existing.sessionId, existing.businessId],
    );
    if (metaRow == null) {
      throw StateError('Bisnis atau sesi timbang tidak ditemukan');
    }
    final totalBruto = itemRows.fold<int>(
      0,
      (sum, r) => sum + ((r['bruto_gram'] as int?) ?? 0),
    );
    final totalDeduction = itemRows.fold<int>(
      0,
      (sum, r) => sum + ((r['potongan_gram'] as int?) ?? 0),
    );
    final totalItemValue = itemRows.every((r) => r['nilai'] != null)
        ? itemRows.fold<int>(0, (sum, r) => sum + (r['nilai'] as int))
        : null;
    final int? avgPricePerKg =
        (totalItemValue != null && totalNettoGram > 0)
        ? roundHalfUp(totalItemValue * 1000, totalNettoGram)
        : null;

    await PlotReceiptRepository.writePlotLinksInTx(
      tx,
      idGenerator: _idGenerator,
      cashLedger: _cashLedger,
      nowIsoUtc: nowIso,
      actorAccountId: actorAccountId,
      deviceCode: deviceCode,
      receiptId: existing.id,
      businessCommodityRaw: metaRow['bisnis_komoditas'] as String,
      collectorName: metaRow['bisnis_nama'] as String,
      dateYmd: metaRow['sesi_tanggal'] as String,
      totalNettoGram: totalNettoGram,
      totalValueRupiah: totalValueRupiah,
      totalBrutoGram: totalBruto,
      totalDeductionGram: totalDeduction,
      adjustmentRupiah: existing.adjustmentRupiah,
      adjustmentNote: existing.adjustmentNote,
      avgPricePerKg: avgPricePerKg,
      plotAllocations: plotAllocations,
      linkedRetroactively: false,
    );
  }

  /// Creates a 30-day receipt share link storing ONLY the SHA-256 hash (`UC-09-T4`).
  Future<CreatedReceiptLink> createShareLink({
    required String businessId,
    required String receiptId,
    required String actorAccountId,
    required String deviceCode,
    String baseWebUrl = defaultReceiptWebBaseUrl,
    Random? random,
  }) async {
    final nowUtc = _clock.nowUtc();
    final nowIso = nowUtc.toIso8601String();
    final expiresIso = nowUtc
        .add(receiptLinkValidityDuration)
        .toIso8601String();
    final rawToken = generateReceiptToken(random: random);
    final tokenHash = hashReceiptToken(rawToken);
    final linkId = _idGenerator.nextId();

    await _db.execute(
      '''
      INSERT INTO tautan_nota (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        bisnis_id, nota_id, token_hash, kedaluwarsa_pada, dimatikan_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULL)
      ''',
      [
        linkId,
        nowIso,
        actorAccountId,
        deviceCode.trim().toUpperCase(),
        businessId,
        receiptId,
        tokenHash,
        expiresIso,
      ],
    );

    return CreatedReceiptLink(
      record: ReceiptLinkRecord(
        id: linkId,
        businessId: businessId,
        receiptId: receiptId,
        tokenHash: tokenHash,
        expiresAt: expiresIso,
        createdAt: nowIso,
      ),
      rawToken: rawToken,
      shareUrl: buildReceiptShareUrl(
        rawToken: rawToken,
        baseWebUrl: baseWebUrl,
      ),
    );
  }

  /// Records a member response (`cocok` or `disanggah`) in `tanggapan_nota`.
  Future<ReceiptFeedback> recordFeedback({
    required String businessId,
    required String receiptId,
    required ReceiptFeedbackType type,
    String? message,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final cleanMsg = message?.trim();

    await _db.execute(
      '''
      INSERT INTO tanggapan_nota (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        bisnis_id, nota_id, tanggapan, pesan, balasan, dibalas_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULL, NULL)
      ''',
      [
        id,
        now,
        actorAccountId,
        deviceCode.trim().toUpperCase(),
        businessId,
        receiptId,
        type.dbValue,
        cleanMsg != null && cleanMsg.isNotEmpty ? cleanMsg : null,
      ],
    );

    return ReceiptFeedback(
      id: id,
      businessId: businessId,
      receiptId: receiptId,
      type: type,
      message: cleanMsg != null && cleanMsg.isNotEmpty ? cleanMsg : null,
      createdAt: now,
    );
  }

  /// Records a collector reply to a disputed receipt without altering numbers (`UC-09-T8`).
  Future<ReceiptFeedback> replyToDispute({
    required String feedbackId,
    required String replyText,
  }) async {
    final cleanReply = replyText.trim();
    if (cleanReply.isEmpty) {
      throw ArgumentError('Balasan tidak boleh kosong');
    }
    final now = _clock.nowIsoUtc();
    await _db.execute(
      '''
      UPDATE tanggapan_nota
      SET balasan = ?, dibalas_pada = ?
      WHERE id = ?
      ''',
      [cleanReply, now, feedbackId],
    );
    final row = await _db.get(
      'SELECT * FROM tanggapan_nota WHERE id = ?',
      [feedbackId],
    );
    return _mapFeedback(row);
  }

  /// Loads full receipt detail including weighing lines, deductions, feedback,
  /// latest link, and replacement pointer across consecutive corrections.
  Future<ReceiptDetail?> getReceiptDetail(String receiptId) async {
    final row = await _db.getOptional(
      '''
      SELECT n.*,
             b.nama AS bisnis_nama,
             t.nama AS tempat_nama,
             s.tanggal AS sesi_tanggal,
             a.nama AS anggota_nama,
             a.nomor_wa AS anggota_wa
      FROM nota n
      JOIN bisnis b ON b.id = n.bisnis_id
      JOIN sesi_timbang s ON s.id = n.sesi_id
      JOIN tempat t ON t.id = s.tempat_id
      JOIN anggota a ON a.id = n.anggota_id
      WHERE n.id = ?
      ''',
      [receiptId],
    );
    if (row == null) return null;

    final receipt = _mapReceipt(row);
    final itemRows = await _db.getAll(
      '''
      SELECT tm.*, k.nama AS kualitas_nama
      FROM timbangan tm
      LEFT JOIN kualitas k ON k.id = tm.kualitas_id
      WHERE tm.nota_id = ?
      ORDER BY tm.urutan ASC
      ''',
      [receiptId],
    );

    final lines = <ReceiptWeighingLine>[];
    for (final ir in itemRows) {
      final itemId = ir['id'] as String;
      final dedRows = await _db.getAll(
        'SELECT * FROM potongan_timbangan WHERE timbangan_id = ? ORDER BY dibuat_pada ASC',
        [itemId],
      );
      final deductions = dedRows
          .map(
            (dr) => CalculatedDeductionItem(
              name: dr['nama'] as String,
              method: DeductionMethod.fromDbValue(dr['cara'] as String),
              value: dr['nilai'] as int,
              resultGram: dr['hasil_gram'] as int,
              overrideReason: dr['alasan_diubah'] as String?,
            ),
          )
          .toList();
      lines.add(
        ReceiptWeighingLine(
          item: WeighingItem(
            id: itemId,
            businessId: ir['bisnis_id'] as String,
            receiptId: receiptId,
            sequence: ir['urutan'] as int,
            qualityId: ir['kualitas_id'] as String,
            brutoGram: ir['bruto_gram'] as int,
            taraGram: (ir['tara_gram'] as int?) ?? 0,
            sackCount: (ir['jumlah_karung'] as int?) ?? 0,
            deductionGram: (ir['potongan_gram'] as int?) ?? 0,
            nettoGram: ir['netto_gram'] as int,
            pricePerKg: ir['harga_per_kg'] as int?,
            priceReason: ir['alasan_harga'] as String?,
            valueRupiah: ir['nilai'] as int?,
            photoPath: ir['foto_path'] as String?,
            deductions: deductions,
          ),
          qualityName: (ir['kualitas_nama'] as String?) ?? '',
        ),
      );
    }

    final fbRow = await _db.getOptional(
      '''
      SELECT * FROM tanggapan_nota
      WHERE nota_id = ?
      ORDER BY dibuat_pada DESC
      LIMIT 1
      ''',
      [receiptId],
    );
    final linkRow = await _db.getOptional(
      '''
      SELECT * FROM tautan_nota
      WHERE nota_id = ?
      ORDER BY dibuat_pada DESC
      LIMIT 1
      ''',
      [receiptId],
    );

    // Resolve replacement chain (`UC-09-T8`, K4).
    final chainRows = await _db.getAll(
      '''
      SELECT * FROM nota
      WHERE bisnis_id = ?
        AND mengoreksi_nota_id IS NOT NULL
        AND status != 'draf'
      ''',
      [receipt.businessId],
    );
    final replacementsByOldId = <String, Receipt>{};
    for (final cr in chainRows) {
      final mapped = _mapReceipt(cr);
      if (mapped.correctsReceiptId != null) {
        replacementsByOldId[mapped.correctsReceiptId!] = mapped;
      }
    }
    final latest = resolveLatestReplacementReceipt(
      original: receipt,
      replacementsByOldId: replacementsByOldId,
    );
    final replacedBy = latest.id != receipt.id ? latest : null;

    return ReceiptDetail(
      receipt: receipt,
      businessName: (row['bisnis_nama'] as String?) ?? '',
      locationName: (row['tempat_nama'] as String?) ?? '',
      sessionDateYmd: (row['sesi_tanggal'] as String?) ?? '',
      memberName: (row['anggota_nama'] as String?) ?? '',
      memberWhatsapp: row['anggota_wa'] as String?,
      lines: lines,
      latestFeedback: fbRow != null ? _mapFeedback(fbRow) : null,
      latestLink: linkRow != null ? _mapLink(linkRow) : null,
      replacedByReceipt: replacedBy,
    );
  }

  /// Lists recent non-draft receipts with their latest feedback status (`UC-09-T7`).
  Future<List<ReceiptFeedbackSummary>> listRecentReceiptsWithFeedback({
    required String businessId,
    int limit = 10,
  }) async {
    final rows = await _db.getAll(
      '''
      SELECT n.id, n.nomor, n.status, n.total_netto_gram, n.total_nilai,
             s.tanggal AS sesi_tanggal, a.nama AS anggota_nama
      FROM nota n
      JOIN sesi_timbang s ON s.id = n.sesi_id
      JOIN anggota a ON a.id = n.anggota_id
      WHERE n.bisnis_id = ?
        AND n.status != 'draf'
      ORDER BY COALESCE(n.dikunci_pada, n.dibuat_pada) DESC
      LIMIT ?
      ''',
      [businessId, limit],
    );

    final out = <ReceiptFeedbackSummary>[];
    for (final r in rows) {
      final receiptId = r['id'] as String;
      final fbRow = await _db.getOptional(
        '''
        SELECT * FROM tanggapan_nota
        WHERE nota_id = ?
        ORDER BY dibuat_pada DESC
        LIMIT 1
        ''',
        [receiptId],
      );
      out.add(
        ReceiptFeedbackSummary(
          receiptId: receiptId,
          number: (r['nomor'] as String?) ?? '',
          memberName: (r['anggota_nama'] as String?) ?? '',
          sessionDateYmd: (r['sesi_tanggal'] as String?) ?? '',
          totalNettoGram: (r['total_netto_gram'] as int?) ?? 0,
          totalValueRupiah: r['total_nilai'] as int?,
          status: ReceiptStatus.fromDbValue(r['status'] as String),
          latestFeedback: fbRow != null ? _mapFeedback(fbRow) : null,
        ),
      );
    }
    return out;
  }

  /// Explicitly locks a draft receipt into `harga_menyusul` (`UC-12-T1`).
  Future<Receipt> lockReceiptWithoutPrice({
    required String receiptId,
    List<PlotAllocationInput> plotAllocations = const [],
    required String actorAccountId,
    required String deviceCode,
  }) async {
    late Receipt result;

    await _db.writeTransaction((tx) async {
      final row = await _selectReceiptRow(tx, receiptId);
      if (row == null) {
        throw StateError('Nota tidak ditemukan: $receiptId');
      }
      final existing = _mapReceipt(row);
      if (existing.status == ReceiptStatus.pricePending) {
        result = existing;
        return;
      }
      if (!isValidReceiptStatusTransition(
        existing.status,
        ReceiptStatus.pricePending,
      )) {
        throw ReceiptLockedException(receiptId);
      }
      _rejectCorrectionDraft(existing);

      final itemRows = await tx.getAll(
        '''
        SELECT bruto_gram, potongan_gram, netto_gram, NULL AS nilai
        FROM timbangan
        WHERE nota_id = ?
        ''',
        [receiptId],
      );
      if (itemRows.isEmpty) {
        throw StateError('Nota tidak dapat dikunci tanpa timbangan');
      }

      await tx.execute(
        'UPDATE timbangan SET harga_per_kg = NULL, nilai = NULL WHERE nota_id = ?',
        [receiptId],
      );

      final totalNetto = itemRows.fold<int>(
        0,
        (sum, r) => sum + (r['netto_gram'] as int),
      );
      final cleanCode = deviceCode.trim().toUpperCase();
      final assignedNumber = existing.number.trim().isNotEmpty
          ? existing.number.trim()
          : await _nextDeviceReceiptNumber(tx, cleanCode);
      final rootReceiptId = existing.rootReceiptId.trim().isNotEmpty
          ? existing.rootReceiptId
          : existing.id;

      await tx.execute(
        '''
        UPDATE nota
        SET nomor = ?,
            status = 'harga_menyusul',
            total_netto_gram = ?,
            total_nilai = NULL,
            nota_akar_id = ?,
            dikunci_pada = NULL
        WHERE id = ?
        ''',
        [assignedNumber, totalNetto, rootReceiptId, receiptId],
      );

      await _writePlotLinksOnLock(
        tx,
        existing: existing,
        itemRows: itemRows,
        totalNettoGram: totalNetto,
        totalValueRupiah: null,
        plotAllocations: plotAllocations,
        actorAccountId: actorAccountId,
        deviceCode: cleanCode,
        nowIso: _clock.nowIsoUtc(),
      );

      result = Receipt(
        id: existing.id,
        businessId: existing.businessId,
        sessionId: existing.sessionId,
        memberId: existing.memberId,
        number: assignedNumber,
        status: ReceiptStatus.pricePending,
        totalNettoGram: totalNetto,
        adjustmentRupiah: existing.adjustmentRupiah,
        adjustmentNote: existing.adjustmentNote,
        totalValueRupiah: null,
        rootReceiptId: rootReceiptId,
        correctsReceiptId: existing.correctsReceiptId,
        correctionReason: existing.correctionReason,
        delivererName: existing.delivererName,
        lockedAt: null,
        createdAt: existing.createdAt,
        deviceCode: existing.deviceCode,
      );
    });

    return result;
  }

  /// Records an advance payment (`uang_muka`) on a `harga_menyusul` receipt (`UC-12-T1`).
  Future<void> recordAdvancePayment({
    required String receiptId,
    required int amountRupiah,
    String? note,
    LedgerSource source = LedgerSource.cash,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (amountRupiah <= 0) {
      throw ArgumentError.value(amountRupiah, 'amountRupiah', 'Harus > 0');
    }
    final now = _clock.nowIsoUtc();
    final cleanCode = deviceCode.trim().toUpperCase();

    await _db.writeTransaction((tx) async {
      final row = await _selectReceiptRow(tx, receiptId);
      if (row == null) throw StateError('Nota tidak ditemukan: $receiptId');
      final receipt = _mapReceipt(row);
      if (receipt.status != ReceiptStatus.pricePending) {
        throw StateError('Uang muka hanya untuk nota harga menyusul');
      }
      final rootId = receipt.rootReceiptId.isNotEmpty
          ? receipt.rootReceiptId
          : receipt.id;

      await _cashLedger.writeEntry(
        tx,
        id: _idGenerator.nextId(),
        createdAt: now,
        createdBy: actorAccountId,
        deviceCode: cleanCode,
        book: LedgerBook.collectorMember,
        type: LedgerEntryType.advancePayment,
        amount: amountRupiah,
        source: source,
        businessId: receipt.businessId,
        memberId: receipt.memberId,
        rootReceiptId: rootId,
        note: note,
      );
    });
  }

  /// Lists all `harga_menyusul` receipts for a business (`UC-12-T2`).
  Future<List<PendingPriceReceiptSummary>> listPricePendingReceipts(
    String businessId,
  ) => _listPricePendingReceipts(_db, businessId);

  Future<List<PendingPriceReceiptSummary>> _listPricePendingReceipts(
    SqliteReadContext db,
    String businessId,
  ) async {
    final rows = await db.getAll(
      '''
      SELECT n.id, n.nota_akar_id, n.nomor, n.anggota_id, n.total_netto_gram,
             n.penyesuaian, n.keterangan_penyesuaian,
             s.tanggal AS sesi_tanggal, a.nama AS anggota_nama
      FROM nota n
      JOIN sesi_timbang s ON s.id = n.sesi_id
      JOIN anggota a ON a.id = n.anggota_id
      WHERE n.bisnis_id = ?
        AND n.status = 'harga_menyusul'
      ORDER BY s.tanggal ASC, n.dibuat_pada ASC
      ''',
      [businessId],
    );

    final out = <PendingPriceReceiptSummary>[];
    for (final r in rows) {
      final receiptId = r['id'] as String;
      final rootId = (r['nota_akar_id'] as String?)?.isNotEmpty == true
          ? r['nota_akar_id'] as String
          : receiptId;
      final itemRows = await db.getAll(
        '''
        SELECT tm.id, tm.kualitas_id, tm.netto_gram, tm.harga_per_kg,
               COALESCE(k.nama, '') AS kualitas_nama
        FROM timbangan tm
        LEFT JOIN kualitas k ON k.id = tm.kualitas_id
        WHERE tm.nota_id = ?
        ORDER BY tm.urutan ASC
        ''',
        [receiptId],
      );
      final advRow = await db.getOptional(
        '''
        SELECT COALESCE(SUM(-efek_panen), 0) AS total_adv
        FROM buku_kas
        WHERE nota_akar_id = ?
          AND buku = 'pengepul_anggota'
          AND jenis IN ('uang_muka', 'bayar_tunai', 'potong_utang', 'bayar_pemilik', 'pembalik')
        ''',
        [rootId],
      );
      final advPaid = ((advRow?['total_adv'] as int?) ?? 0);

      out.add(
        PendingPriceReceiptSummary(
          receiptId: receiptId,
          rootReceiptId: rootId,
          number: (r['nomor'] as String?) ?? '',
          memberId: r['anggota_id'] as String,
          memberName: (r['anggota_nama'] as String?) ?? '',
          sessionDateYmd: (r['sesi_tanggal'] as String?) ?? '',
          totalNettoGram: (r['total_netto_gram'] as int?) ?? 0,
          adjustmentRupiah: (r['penyesuaian'] as int?) ?? 0,
          adjustmentNote: r['keterangan_penyesuaian'] as String?,
          advancePaidRupiah: advPaid > 0 ? advPaid : 0,
          items: itemRows
              .map(
                (ir) => PendingWeighingSnapshot(
                  itemId: ir['id'] as String,
                  qualityId: ir['kualitas_id'] as String,
                  qualityName: (ir['kualitas_nama'] as String?) ?? '',
                  nettoGram: ir['netto_gram'] as int,
                  existingPricePerKg: ir['harga_per_kg'] as int?,
                ),
              )
              .toList(),
        ),
      );
    }
    return out;
  }

  /// Bulk fills prices for one or more `harga_menyusul` receipts atomically (`UC-12-T2`).
  Future<List<PriceFillOutcome>> fillPendingPrices({
    required String businessId,
    required List<String> receiptIds,
    required Map<String, int> pricePerKgByQualityId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final now = _clock.nowIsoUtc();
    final cleanCode = deviceCode.trim().toUpperCase();
    final outcomes = <PriceFillOutcome>[];

    await _db.writeTransaction((tx) async {
      // Read inside the transaction: a second tap must see the first one's
      // result, otherwise `nilai_panen` is written twice.
      final pendingAll = await _listPricePendingReceipts(tx, businessId);
      final byId = {for (final p in pendingAll) p.receiptId: p};
      for (final receiptId in receiptIds) {
        final summary = byId[receiptId];
        if (summary == null) continue;

        final outcome = evaluatePriceFillForReceipt(
          receipt: summary,
          pricePerKgByQualityId: pricePerKgByQualityId,
        );
        outcomes.add(outcome);

        // Update prices on items that now have a supplied price.
        for (final item in summary.items) {
          final supplied = pricePerKgByQualityId[item.qualityId];
          if (supplied != null) {
            final value = roundHalfUp(item.nettoGram * supplied, 1000);
            await tx.execute(
              'UPDATE timbangan SET harga_per_kg = ?, nilai = ? WHERE id = ?',
              [supplied, value, item.itemId],
            );
          }
        }

        if (outcome.becomesLocked && outcome.totalValueRupiah != null) {
          await tx.execute(
            '''
            UPDATE nota
            SET status = 'terkunci',
                total_nilai = ?,
                dikunci_pada = ?
            WHERE id = ?
            ''',
            [outcome.totalValueRupiah, now, receiptId],
          );

          if (outcome.totalValueRupiah! > 0) {
            await _cashLedger.writeEntry(
              tx,
              id: _idGenerator.nextId(),
              createdAt: now,
              createdBy: actorAccountId,
              deviceCode: cleanCode,
              book: LedgerBook.collectorMember,
              type: LedgerEntryType.harvestValue,
              amount: outcome.totalValueRupiah!,
              source: LedgerSource.nonCash,
              businessId: businessId,
              memberId: summary.memberId,
              rootReceiptId: summary.rootReceiptId,
              note: summary.number,
            );
          }

          // Finalize any linked `nota_lahan` rows and write `bagian_pemilik`
          // in the same atomic transaction (`ENH-03`, `UC-12`).
          final itemAgg = await tx.getOptional(
            '''
            SELECT COALESCE(SUM(netto_gram), 0) AS total_netto,
                   SUM(nilai) AS total_item_nilai
            FROM timbangan
            WHERE nota_id = ?
            ''',
            [receiptId],
          );
          final aggNetto = (itemAgg?['total_netto'] as int?) ?? 0;
          final aggItemVal = itemAgg?['total_item_nilai'] as int?;
          final int? avgPricePerKg = (aggItemVal != null && aggNetto > 0)
              ? roundHalfUp(aggItemVal * 1000, aggNetto)
              : null;
          await PlotReceiptRepository.finalizePendingPlotReceiptsForReceiptInTx(
            tx,
            idGenerator: _idGenerator,
            cashLedger: _cashLedger,
            nowIsoUtc: now,
            actorAccountId: actorAccountId,
            deviceCode: cleanCode,
            receiptId: receiptId,
            totalValueRupiah: outcome.totalValueRupiah!,
            avgPricePerKg: avgPricePerKg,
          );
        }
      }
    });

    return outcomes;
  }

  /// Creates a draft correction receipt copying weighings from [oldReceiptId]
  /// WITHOUT cancelling the old receipt yet (`UC-13-T1`).
  Future<Receipt> createCorrectionDraft({
    required String oldReceiptId,
    required String reason,
    String? newMemberId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    late Receipt created;
    await _db.writeTransaction((tx) async {
      created = await _createCorrectionDraftInTx(
        tx,
        oldReceiptId: oldReceiptId,
        cleanReason: validateCorrectionReason(reason),
        newMemberId: newMemberId,
        actorAccountId: actorAccountId,
        cleanCode: deviceCode.trim().toUpperCase(),
        now: _clock.nowIsoUtc(),
      );
    });
    return created;
  }

  Future<Receipt> _createCorrectionDraftInTx(
    SqliteWriteContext tx, {
    required String oldReceiptId,
    required String cleanReason,
    required String? newMemberId,
    required String actorAccountId,
    required String cleanCode,
    required String now,
  }) async {
    final newReceiptId = _idGenerator.nextId();
    final oldRow = await _selectReceiptRow(tx, oldReceiptId);
    if (oldRow == null) {
      throw StateError('Nota asal tidak ditemukan: $oldReceiptId');
    }
    final oldReceipt = _mapReceipt(oldRow);
    if (oldReceipt.status != ReceiptStatus.locked &&
        oldReceipt.status != ReceiptStatus.pricePending) {
      throw ReceiptLockedException(oldReceiptId);
    }

    final targetMemberId = newMemberId ?? oldReceipt.memberId;
    final rootId = resolveCorrectionRootReceiptId(
      oldReceipt: oldReceipt,
      newReceiptId: newReceiptId,
      newMemberId: targetMemberId,
    );

    await tx.execute(
      '''
      INSERT INTO nota (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        bisnis_id, sesi_id, anggota_id, nomor, status,
        total_netto_gram, penyesuaian, keterangan_penyesuaian, total_nilai,
        nota_akar_id, mengoreksi_nota_id, alasan_koreksi, pengantar, dikunci_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, '', 'draf', ?, ?, ?, ?, ?, ?, ?, ?, NULL)
      ''',
      [
        newReceiptId,
        now,
        actorAccountId,
        cleanCode,
        oldReceipt.businessId,
        oldReceipt.sessionId,
        targetMemberId,
        oldReceipt.totalNettoGram,
        oldReceipt.adjustmentRupiah,
        oldReceipt.adjustmentNote,
        oldReceipt.totalValueRupiah,
        rootId,
        oldReceiptId,
        cleanReason,
        oldReceipt.delivererName,
      ],
    );

    final itemRows = await tx.getAll(
      'SELECT * FROM timbangan WHERE nota_id = ? ORDER BY urutan ASC',
      [oldReceiptId],
    );
    for (final ir in itemRows) {
      final oldItemId = ir['id'] as String;
      final newItemId = _idGenerator.nextId();
      await tx.execute(
        '''
        INSERT INTO timbangan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, nota_id, urutan, kualitas_id,
          bruto_gram, tara_gram, jumlah_karung, potongan_gram, netto_gram,
          harga_per_kg, alasan_harga, nilai, foto_path
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          newItemId,
          now,
          actorAccountId,
          cleanCode,
          ir['bisnis_id'],
          newReceiptId,
          ir['urutan'],
          ir['kualitas_id'],
          ir['bruto_gram'],
          ir['tara_gram'],
          ir['jumlah_karung'],
          ir['potongan_gram'],
          ir['netto_gram'],
          ir['harga_per_kg'],
          ir['alasan_harga'],
          ir['nilai'],
          ir['foto_path'],
        ],
      );

      final dedRows = await tx.getAll(
        'SELECT * FROM potongan_timbangan WHERE timbangan_id = ?',
        [oldItemId],
      );
      for (final dr in dedRows) {
        await tx.execute(
          '''
          INSERT INTO potongan_timbangan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, timbangan_id, nama, cara, nilai, hasil_gram, alasan_diubah
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            cleanCode,
            dr['bisnis_id'],
            newItemId,
            dr['nama'],
            dr['cara'],
            dr['nilai'],
            dr['hasil_gram'],
            dr['alasan_diubah'],
          ],
        );
      }
    }

    return Receipt(
      id: newReceiptId,
      businessId: oldReceipt.businessId,
      sessionId: oldReceipt.sessionId,
      memberId: targetMemberId,
      number: '',
      status: ReceiptStatus.draft,
      totalNettoGram: oldReceipt.totalNettoGram,
      adjustmentRupiah: oldReceipt.adjustmentRupiah,
      adjustmentNote: oldReceipt.adjustmentNote,
      totalValueRupiah: oldReceipt.totalValueRupiah,
      rootReceiptId: rootId,
      correctsReceiptId: oldReceiptId,
      correctionReason: cleanReason,
      delivererName: oldReceipt.delivererName,
      createdAt: now,
      deviceCode: cleanCode,
    );
  }

  /// Corrects one receipt's member, gross weights and prices in a single
  /// transaction: draft, recalculation and lock succeed or fail together
  /// (`UC-13` main flow, K1 and K3).
  ///
  /// Weights are keyed by `timbangan.id` of the old receipt, prices by
  /// `kualitas_id`. Percentage deductions follow the new gross weight.
  Future<CorrectionComparison> correctReceipt({
    required String receiptId,
    required String reason,
    String? newMemberId,
    Map<String, int> newBrutoGramByItemId = const {},
    Map<String, int> newPricePerKgByQualityId = const {},
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanReason = validateCorrectionReason(reason);
    if (newPricePerKgByQualityId.values.any((price) => price <= 0)) {
      throw ArgumentError('Harga baru harus lebih dari 0');
    }
    final now = _clock.nowIsoUtc();
    final cleanCode = deviceCode.trim().toUpperCase();
    late CorrectionComparison result;

    await _db.writeTransaction((tx) async {
      final draft = await _createCorrectionDraftInTx(
        tx,
        oldReceiptId: receiptId,
        cleanReason: cleanReason,
        newMemberId: newMemberId,
        actorAccountId: actorAccountId,
        cleanCode: cleanCode,
        now: now,
      );
      final business = await tx.get(
        'SELECT pembulatan_gram FROM bisnis WHERE id = ?',
        [draft.businessId],
      );
      final newBrutoBySequence = <int, int>{};
      for (final row in await tx.getAll(
        'SELECT id, urutan FROM timbangan WHERE nota_id = ?',
        [receiptId],
      )) {
        final bruto = newBrutoGramByItemId[row['id']];
        if (bruto != null) newBrutoBySequence[row['urutan'] as int] = bruto;
      }

      for (final item in await tx.getAll(
        'SELECT * FROM timbangan WHERE nota_id = ? ORDER BY urutan ASC',
        [draft.id],
      )) {
        final itemId = item['id'] as String;
        final bruto = newBrutoBySequence[item['urutan']];
        final newPrice = newPricePerKgByQualityId[item['kualitas_id']];
        final price = newPrice ?? item['harga_per_kg'] as int?;
        var netto = item['netto_gram'] as int;

        if (bruto != null && bruto != item['bruto_gram']) {
          final deductionRows = await tx.getAll(
            'SELECT * FROM potongan_timbangan WHERE timbangan_id = ?',
            [itemId],
          );
          final calc = calculateWeighing(
            brutoGram: bruto,
            taraGram: (item['tara_gram'] as int?) ?? 0,
            sackCount: (item['jumlah_karung'] as int?) ?? 0,
            deductions: [
              for (final d in deductionRows)
                DeductionInput(
                  name: d['nama'] as String,
                  method: DeductionMethod.fromDbValue(d['cara'] as String),
                  value: d['nilai'] as int,
                  overrideReason: d['alasan_diubah'] as String?,
                ),
            ],
            roundingGram: (business['pembulatan_gram'] as int?) ?? 0,
            pricePerKg: price,
          );
          netto = calc.nettoGram;
          // The server has no UPDATE policy on this table, so the draft's lines
          // are replaced instead of changed.
          await tx.execute(
            'DELETE FROM potongan_timbangan WHERE timbangan_id = ?',
            [itemId],
          );
          for (final (i, d) in calc.deduction.items.indexed) {
            final old = deductionRows[i];
            await tx.execute(
              '''
              INSERT INTO potongan_timbangan (
                id, dibuat_pada, dibuat_oleh, kode_hp,
                bisnis_id, timbangan_id, nama, cara, nilai, hasil_gram,
                alasan_diubah
              ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
              ''',
              [
                _idGenerator.nextId(),
                now,
                actorAccountId,
                cleanCode,
                draft.businessId,
                itemId,
                old['nama'],
                old['cara'],
                old['nilai'],
                d.resultGram,
                old['alasan_diubah'],
              ],
            );
          }
          await tx.execute(
            'UPDATE timbangan SET bruto_gram = ?, potongan_gram = ?, '
            'netto_gram = ? WHERE id = ?',
            [bruto, calc.deductionGram, netto, itemId],
          );
        }
        await tx.execute(
          'UPDATE timbangan SET harga_per_kg = ?, nilai = ? WHERE id = ?',
          [
            price,
            price == null ? null : roundHalfUp(netto * price, 1000),
            itemId,
          ],
        );
      }

      result = await _lockCorrectionInTx(
        tx,
        draftReceiptId: draft.id,
        actorAccountId: actorAccountId,
        deviceCode: cleanCode,
        nowIso: now,
      );
    });
    return result;
  }

  /// Atomically locks a correction draft and cancels the original receipt (`UC-13-T1`, `T6`).
  Future<CorrectionComparison> lockCorrectionReceipt({
    required String draftReceiptId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    late CorrectionComparison result;
    final now = _clock.nowIsoUtc();
    final cleanCode = deviceCode.trim().toUpperCase();

    await _db.writeTransaction((tx) async {
      result = await _lockCorrectionInTx(
        tx,
        draftReceiptId: draftReceiptId,
        actorAccountId: actorAccountId,
        deviceCode: cleanCode,
        nowIso: now,
      );
    });
    return result;
  }

  Future<CorrectionComparison> _lockCorrectionInTx(
    SqliteWriteContext tx, {
    required String draftReceiptId,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) async {
    final draftRow = await _selectReceiptRow(tx, draftReceiptId);
    if (draftRow == null) {
      throw StateError('Draf koreksi tidak ditemukan: $draftReceiptId');
    }
    final draft = _mapReceipt(draftRow);
    final oldReceiptId = draft.correctsReceiptId;
    if (oldReceiptId == null || oldReceiptId.isEmpty) {
      throw StateError('Nota bukan draf koreksi');
    }

    // Guard K5: at most ONE active/locked correction per original receipt.
    final dupRow = await tx.getOptional(
      '''
      SELECT id FROM nota
      WHERE mengoreksi_nota_id = ?
        AND id != ?
        AND status != 'draf'
      LIMIT 1
      ''',
      [oldReceiptId, draftReceiptId],
    );
    if (dupRow != null) {
      throw DuplicateCorrectionException(oldReceiptId);
    }

    final oldRow = await _selectReceiptRow(tx, oldReceiptId);
    if (oldRow == null) {
      throw StateError('Nota asal tidak ditemukan: $oldReceiptId');
    }
    final oldReceipt = _mapReceipt(oldRow);
    if (oldReceipt.status == ReceiptStatus.cancelled) {
      throw DuplicateCorrectionException(oldReceiptId);
    }

    final itemRows = await tx.getAll(
      'SELECT bruto_gram, potongan_gram, netto_gram, nilai FROM timbangan WHERE nota_id = ? ORDER BY urutan ASC',
      [draftReceiptId],
    );
    final totals = calculateReceiptTotals(
      itemNettoGrams: itemRows.map((r) => r['netto_gram'] as int).toList(),
      itemValuesRupiah: itemRows.map((r) => r['nilai'] as int?).toList(),
      adjustmentRupiah: draft.adjustmentRupiah,
      adjustmentNote: draft.adjustmentNote,
    );
    if (totals.totalRupiah == null) {
      throw StateError('Koreksi wajib memiliki harga');
    }

    final newNumber = await _nextDeviceReceiptNumber(tx, deviceCode);
    final sameMember = draft.memberId == oldReceipt.memberId;
    final newRootId = resolveCorrectionRootReceiptId(
      oldReceipt: oldReceipt,
      newReceiptId: draftReceiptId,
      newMemberId: draft.memberId,
    );

    // 1. Cancel old receipt.
    await tx.execute(
      "UPDATE nota SET status = 'dibatalkan' WHERE id = ?",
      [oldReceiptId],
    );

    // 2. Reverse old `nilai_panen` rows on old root (only the latest unreversed one).
    final oldHarvestRows = await tx.getAll(
      '''
      SELECT b.id
      FROM buku_kas b
      WHERE b.nota_akar_id = ?
        AND b.jenis = 'nilai_panen'
        AND NOT EXISTS (
          SELECT 1 FROM buku_kas rev
          WHERE rev.jenis = 'pembalik' AND rev.membalik_id = b.id
        )
      ''',
      [oldReceipt.rootReceiptId],
    );
    for (final hr in oldHarvestRows) {
      await _cashLedger.writeReversal(
        tx,
        id: _idGenerator.nextId(),
        createdAt: nowIso,
        createdBy: actorAccountId,
        deviceCode: deviceCode,
        reversesId: hr['id'] as String,
        note: 'Koreksi ${draft.correctionReason ?? ''}'.trim(),
      );
    }

    // 3. If member changed (K3): reverse old member's debt deductions and move
    //    their cash/transfer payments into their `titipan`.
    if (!sameMember) {
      await _convertOldMemberPaymentsOnCancellation(
        tx,
        oldReceipt: oldReceipt,
        reason: draft.correctionReason ?? 'Salah pilih anggota',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: nowIso,
      );
    }

    // 4. Lock new receipt and write new `nilai_panen`.
    await tx.execute(
      '''
      UPDATE nota
      SET nomor = ?,
          status = 'terkunci',
          total_netto_gram = ?,
          total_nilai = ?,
          nota_akar_id = ?,
          dikunci_pada = ?
      WHERE id = ?
      ''',
      [
        newNumber,
        totals.totalNettoGram,
        totals.totalRupiah,
        newRootId,
        nowIso,
        draftReceiptId,
      ],
    );

    if (totals.totalRupiah! > 0) {
      await _cashLedger.writeEntry(
        tx,
        id: _idGenerator.nextId(),
        createdAt: nowIso,
        createdBy: actorAccountId,
        deviceCode: deviceCode,
        book: LedgerBook.collectorMember,
        type: LedgerEntryType.harvestValue,
        amount: totals.totalRupiah!,
        source: LedgerSource.nonCash,
        businessId: draft.businessId,
        memberId: draft.memberId,
        rootReceiptId: newRootId,
        note: newNumber,
      );
    }

    // 5. Cancel linked `nota_lahan` + reverse `bagian_pemilik` for the old
    //    receipt, and recreate `nota_lahan` for the replacement receipt when
    //    the member is unchanged (`ENH-03`, `UC-13-T4`).
    final cancelledPlotLinks =
        await PlotReceiptRepository.cancelPlotReceiptsForReceiptInTx(
          tx,
          idGenerator: _idGenerator,
          cashLedger: _cashLedger,
          nowIsoUtc: nowIso,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          receiptId: oldReceiptId,
          reasonNote: 'Koreksi nota: ${draft.correctionReason ?? ''}'.trim(),
        );
    if (cancelledPlotLinks.isNotEmpty && sameMember) {
      final metaRow = await tx.getOptional(
        '''
        SELECT b.nama AS bisnis_nama,
               b.komoditas AS bisnis_komoditas,
               s.tanggal AS sesi_tanggal
        FROM bisnis b
        JOIN sesi_timbang s ON s.id = ?
        WHERE b.id = ?
        ''',
        [draft.sessionId, draft.businessId],
      );
      if (metaRow != null) {
        final totalBruto = itemRows.fold<int>(
          0,
          (sum, r) => sum + ((r['bruto_gram'] as int?) ?? 0),
        );
        final totalDeduction = itemRows.fold<int>(
          0,
          (sum, r) => sum + ((r['potongan_gram'] as int?) ?? 0),
        );
        final totalItemValue = itemRows.fold<int>(
          0,
          (sum, r) => sum + ((r['nilai'] as int?) ?? 0),
        );
        final int? avgPricePerKg = totals.totalNettoGram > 0
            ? roundHalfUp(totalItemValue * 1000, totals.totalNettoGram)
            : null;
        await PlotReceiptRepository.recreatePlotLinksForCorrectionInTx(
          tx,
          idGenerator: _idGenerator,
          cashLedger: _cashLedger,
          nowIsoUtc: nowIso,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          newReceiptId: draftReceiptId,
          businessCommodityRaw: metaRow['bisnis_komoditas'] as String,
          collectorName: metaRow['bisnis_nama'] as String,
          dateYmd: metaRow['sesi_tanggal'] as String,
          newTotalNettoGram: totals.totalNettoGram,
          newTotalValueRupiah: totals.totalRupiah,
          newTotalBrutoGram: totalBruto,
          newTotalDeductionGram: totalDeduction,
          newAdjustmentRupiah: draft.adjustmentRupiah,
          newAdjustmentNote: draft.adjustmentNote,
          newAvgPricePerKg: avgPricePerKg,
          previousLinks: cancelledPlotLinks,
        );
      }
    }

    final remRow = await tx.getOptional(
      '''
      SELECT COALESCE(SUM(efek_panen), 0) AS sisa
      FROM buku_kas
      WHERE nota_akar_id = ? AND buku = 'pengepul_anggota'
      ''',
      [newRootId],
    );
    final remaining = (remRow?['sisa'] as int?) ?? 0;

    final updatedOld = Receipt(
      id: oldReceipt.id,
      businessId: oldReceipt.businessId,
      sessionId: oldReceipt.sessionId,
      memberId: oldReceipt.memberId,
      number: oldReceipt.number,
      status: ReceiptStatus.cancelled,
      totalNettoGram: oldReceipt.totalNettoGram,
      adjustmentRupiah: oldReceipt.adjustmentRupiah,
      adjustmentNote: oldReceipt.adjustmentNote,
      totalValueRupiah: oldReceipt.totalValueRupiah,
      rootReceiptId: oldReceipt.rootReceiptId,
      correctsReceiptId: oldReceipt.correctsReceiptId,
      correctionReason: oldReceipt.correctionReason,
      delivererName: oldReceipt.delivererName,
      lockedAt: oldReceipt.lockedAt,
      createdAt: oldReceipt.createdAt,
      deviceCode: oldReceipt.deviceCode,
    );
    final lockedNew = Receipt(
      id: draft.id,
      businessId: draft.businessId,
      sessionId: draft.sessionId,
      memberId: draft.memberId,
      number: newNumber,
      status: ReceiptStatus.locked,
      totalNettoGram: totals.totalNettoGram,
      adjustmentRupiah: draft.adjustmentRupiah,
      adjustmentNote: draft.adjustmentNote,
      totalValueRupiah: totals.totalRupiah,
      rootReceiptId: newRootId,
      correctsReceiptId: oldReceiptId,
      correctionReason: draft.correctionReason,
      delivererName: draft.delivererName,
      lockedAt: nowIso,
      createdAt: draft.createdAt,
      deviceCode: draft.deviceCode,
    );

    return CorrectionComparison(
      oldReceipt: updatedOld,
      newReceipt: lockedNew,
      oldTotalRupiah: oldReceipt.totalValueRupiah ?? 0,
      newTotalRupiah: totals.totalRupiah!,
      remainingBillAfterRupiah: remaining,
    );
  }

  /// Cancels a locked receipt without creating a replacement (`UC-13-T1`).
  Future<void> cancelReceiptOnly({
    required String receiptId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanReason = validateCorrectionReason(reason);
    final now = _clock.nowIsoUtc();
    final cleanCode = deviceCode.trim().toUpperCase();

    await _db.writeTransaction((tx) async {
      final row = await _selectReceiptRow(tx, receiptId);
      if (row == null) throw StateError('Nota tidak ditemukan: $receiptId');
      final oldReceipt = _mapReceipt(row);
      if (oldReceipt.status == ReceiptStatus.cancelled) return;
      if (!isValidReceiptStatusTransition(
        oldReceipt.status,
        ReceiptStatus.cancelled,
      )) {
        throw ReceiptLockedException(receiptId);
      }

      await tx.execute(
        "UPDATE nota SET status = 'dibatalkan', alasan_koreksi = ? WHERE id = ?",
        [cleanReason, receiptId],
      );

      final oldHarvestRows = await tx.getAll(
        '''
        SELECT b.id
        FROM buku_kas b
        WHERE b.nota_akar_id = ?
          AND b.jenis = 'nilai_panen'
          AND NOT EXISTS (
            SELECT 1 FROM buku_kas rev
            WHERE rev.jenis = 'pembalik' AND rev.membalik_id = b.id
          )
        ''',
        [oldReceipt.rootReceiptId],
      );
      for (final hr in oldHarvestRows) {
        await _cashLedger.writeReversal(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: cleanCode,
          reversesId: hr['id'] as String,
          note: 'Batal: $cleanReason',
        );
      }

      await _convertOldMemberPaymentsOnCancellation(
        tx,
        oldReceipt: oldReceipt,
        reason: cleanReason,
        actorAccountId: actorAccountId,
        deviceCode: cleanCode,
        nowIso: now,
      );

      // Cancel any linked plot receipts (`nota_lahan`) and reverse their
      // active `bagian_pemilik` ledger entries atomically (`ENH-03`).
      await PlotReceiptRepository.cancelPlotReceiptsForReceiptInTx(
        tx,
        idGenerator: _idGenerator,
        cashLedger: _cashLedger,
        nowIsoUtc: now,
        actorAccountId: actorAccountId,
        deviceCode: cleanCode,
        receiptId: receiptId,
        reasonNote: 'Batal nota pengepul: $cleanReason',
      );
    });
  }

  Future<void> _convertOldMemberPaymentsOnCancellation(
    SqliteWriteContext tx, {
    required Receipt oldReceipt,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) async {
    final activePayRows = await tx.getAll(
      '''
      SELECT b.id, b.jenis, b.jumlah, b.sumber
      FROM buku_kas b
      WHERE b.nota_akar_id = ?
        AND b.buku = 'pengepul_anggota'
        AND b.jenis IN (
          'bayar_tunai', 'uang_muka', 'potong_utang', 'bayar_pemilik',
          'pembulatan_turun', 'pembulatan_naik'
        )
        AND NOT EXISTS (
          SELECT 1 FROM buku_kas rev
          WHERE rev.jenis = 'pembalik' AND rev.membalik_id = b.id
        )
      ''',
      [oldReceipt.rootReceiptId],
    );

    final toDepositBySource = <LedgerSource, int>{};
    for (final pr in activePayRows) {
      final jenis = pr['jenis'] as String;
      final jumlah = pr['jumlah'] as int;
      final sumber = (pr['sumber'] as String?) ?? '';
      await _cashLedger.writeReversal(
        tx,
        id: _idGenerator.nextId(),
        createdAt: nowIso,
        createdBy: actorAccountId,
        deviceCode: deviceCode,
        reversesId: pr['id'] as String,
        note: 'Batal: $reason',
      );
      if (sumber == LedgerSource.deposit.dbValue) {
        await _cashLedger.reversePairedDepositUse(
          tx,
          id: _idGenerator.nextId(),
          createdAt: nowIso,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          paymentRowId: pr['id'] as String,
          note: 'Batal: $reason',
        );
      } else if (jenis == 'bayar_tunai' || jenis == 'uang_muka') {
        toDepositBySource.update(
          LedgerSource.values.firstWhere(
            (s) => s.dbValue == sumber,
            orElse: () => LedgerSource.cash,
          ),
          (sum) => sum + jumlah,
          ifAbsent: () => jumlah,
        );
      }
    }

    for (final entry in toDepositBySource.entries) {
      await _cashLedger.writeEntry(
        tx,
        id: _idGenerator.nextId(),
        createdAt: nowIso,
        createdBy: actorAccountId,
        deviceCode: deviceCode,
        book: LedgerBook.collectorMember,
        type: LedgerEntryType.deposit,
        amount: entry.value,
        source: entry.key,
        businessId: oldReceipt.businessId,
        memberId: oldReceipt.memberId,
        note: 'Titipan dari pembatalan ${oldReceipt.number}: $reason',
      );
    }
  }

  /// Bulk corrects multiple receipts atomically in one transaction (`UC-13-T5`, K4).
  Future<List<CorrectionComparison>> correctMultipleReceipts({
    required String businessId,
    required List<String> receiptIds,
    required String reason,
    int? newPricePerKg,
    Map<String, int> newPricePerKgByQualityId = const {},
    int? weightDeltaGram,
    required String actorAccountId,
    required String deviceCode,
    Future<void> Function(int index)? onBeforeEachForTest,
  }) async {
    final cleanReason = validateCorrectionReason(reason);
    if (receiptIds.isEmpty) {
      throw ArgumentError('Minimal satu nota harus dipilih');
    }
    if (newPricePerKg == null &&
        newPricePerKgByQualityId.isEmpty &&
        weightDeltaGram == null) {
      throw ArgumentError('Isi harga baru atau selisih berat');
    }
    if ((newPricePerKg != null && newPricePerKg <= 0) ||
        newPricePerKgByQualityId.values.any((price) => price <= 0)) {
      throw ArgumentError.value(
        newPricePerKg ?? newPricePerKgByQualityId,
        'newPricePerKg',
        'Harga baru harus lebih dari 0',
      );
    }
    final now = _clock.nowIsoUtc();
    final cleanCode = deviceCode.trim().toUpperCase();
    final results = <CorrectionComparison>[];

    await _db.writeTransaction((tx) async {
      for (var i = 0; i < receiptIds.length; i++) {
        if (onBeforeEachForTest != null) {
          await onBeforeEachForTest(i);
        }
        final oldId = receiptIds[i];
        final oldRow = await _selectReceiptRow(tx, oldId);
        if (oldRow == null) throw StateError('Nota tidak ditemukan: $oldId');
        final oldReceipt = _mapReceipt(oldRow);

        final newReceiptId = _idGenerator.nextId();
        final newRootId = resolveCorrectionRootReceiptId(
          oldReceipt: oldReceipt,
          newReceiptId: newReceiptId,
          newMemberId: oldReceipt.memberId,
        );

        await tx.execute(
          '''
          INSERT INTO nota (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, sesi_id, anggota_id, nomor, status,
            total_netto_gram, penyesuaian, keterangan_penyesuaian, total_nilai,
            nota_akar_id, mengoreksi_nota_id, alasan_koreksi, pengantar, dikunci_pada
          ) VALUES (?, ?, ?, ?, ?, ?, ?, '', 'draf', ?, ?, ?, ?, ?, ?, ?, ?, NULL)
          ''',
          [
            newReceiptId,
            now,
            actorAccountId,
            cleanCode,
            oldReceipt.businessId,
            oldReceipt.sessionId,
            oldReceipt.memberId,
            oldReceipt.totalNettoGram,
            oldReceipt.adjustmentRupiah,
            oldReceipt.adjustmentNote,
            oldReceipt.totalValueRupiah,
            newRootId,
            oldId,
            cleanReason,
            oldReceipt.delivererName,
          ],
        );

        final itemRows = await tx.getAll(
          'SELECT * FROM timbangan WHERE nota_id = ? ORDER BY urutan ASC',
          [oldId],
        );
        for (final ir in itemRows) {
          final oldNetto = ir['netto_gram'] as int;
          final oldBruto = ir['bruto_gram'] as int;
          final updatedNetto = weightDeltaGram != null
              ? oldNetto + weightDeltaGram
              : oldNetto;
          final updatedBruto = weightDeltaGram != null
              ? oldBruto + weightDeltaGram
              : oldBruto;
          if (updatedNetto <= 0) {
            throw ArgumentError('Netto setelah koreksi harus > 0');
          }
          final effectivePrice =
              newPricePerKgByQualityId[ir['kualitas_id']] ??
              newPricePerKg ??
              (ir['harga_per_kg'] as int?);
          final updatedVal = effectivePrice != null
              ? roundHalfUp(updatedNetto * effectivePrice, 1000)
              : null;

          final newItemId = _idGenerator.nextId();
          await tx.execute(
            '''
            INSERT INTO timbangan (
              id, dibuat_pada, dibuat_oleh, kode_hp,
              bisnis_id, nota_id, urutan, kualitas_id,
              bruto_gram, tara_gram, jumlah_karung, potongan_gram, netto_gram,
              harga_per_kg, alasan_harga, nilai, foto_path
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ''',
            [
              newItemId,
              now,
              actorAccountId,
              cleanCode,
              ir['bisnis_id'],
              newReceiptId,
              ir['urutan'],
              ir['kualitas_id'],
              updatedBruto,
              ir['tara_gram'],
              ir['jumlah_karung'],
              ir['potongan_gram'],
              updatedNetto,
              effectivePrice,
              ir['alasan_harga'],
              updatedVal,
              ir['foto_path'],
            ],
          );

          final oldDeductions = await tx.getAll(
            'SELECT * FROM potongan_timbangan WHERE timbangan_id = ?',
            [ir['id']],
          );
          for (final dr in oldDeductions) {
            await tx.execute(
              '''
              INSERT INTO potongan_timbangan (
                id, dibuat_pada, dibuat_oleh, kode_hp,
                bisnis_id, timbangan_id, nama, cara, nilai, hasil_gram,
                alasan_diubah
              ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
              ''',
              [
                _idGenerator.nextId(),
                now,
                actorAccountId,
                cleanCode,
                dr['bisnis_id'],
                newItemId,
                dr['nama'],
                dr['cara'],
                dr['nilai'],
                dr['hasil_gram'],
                dr['alasan_diubah'],
              ],
            );
          }
        }

        final comp = await _lockCorrectionInTx(
          tx,
          draftReceiptId: newReceiptId,
          actorAccountId: actorAccountId,
          deviceCode: cleanCode,
          nowIso: now,
        );
        results.add(comp);
      }
    });

    return results;
  }

  /// Returns the ordered correction chain containing [receiptId] (`UC-13-T3`).
  Future<List<Receipt>> getReceiptChain(String receiptId) async {
    final row = await _db.getOptional(
      'SELECT * FROM nota WHERE id = ?',
      [receiptId],
    );
    if (row == null) return const [];
    final current = _mapReceipt(row);

    final allRows = await _db.getAll(
      "SELECT * FROM nota WHERE bisnis_id = ? AND status != 'draf'",
      [current.businessId],
    );
    final byId = <String, Receipt>{};
    final nextByOldId = <String, Receipt>{};
    for (final r in allRows) {
      final mapped = _mapReceipt(r);
      byId[mapped.id] = mapped;
      if (mapped.correctsReceiptId != null) {
        nextByOldId[mapped.correctsReceiptId!] = mapped;
      }
    }

    // Walk back to head.
    var head = byId[receiptId] ?? current;
    final seenBack = <String>{head.id};
    while (head.correctsReceiptId != null &&
        byId.containsKey(head.correctsReceiptId) &&
        !seenBack.contains(head.correctsReceiptId)) {
      head = byId[head.correctsReceiptId!]!;
      seenBack.add(head.id);
    }

    // Walk forward to build ordered chain.
    final chain = <Receipt>[head];
    final seenFwd = <String>{head.id};
    var cursor = head;
    while (nextByOldId.containsKey(cursor.id) &&
        !seenFwd.contains(nextByOldId[cursor.id]!.id)) {
      cursor = nextByOldId[cursor.id]!;
      chain.add(cursor);
      seenFwd.add(cursor.id);
    }
    return chain;
  }

  /// Finds cancelled receipts that still have active unreversed payments
  /// (e.g. paid offline on HP-1 and cancelled offline on HP-2, `UC-13-T6`).
  Future<List<OrphanedPaymentOnCancelledReceipt>>
  listOrphanedPaymentsOnCancelledReceipts(String businessId) async {
    final rows = await _db.getAll(
      '''
      SELECT n.*, a.nama AS anggota_nama
      FROM nota n
      JOIN anggota a ON a.id = n.anggota_id
      WHERE n.bisnis_id = ?
        AND n.status = 'dibatalkan'
      ''',
      [businessId],
    );

    final out = <OrphanedPaymentOnCancelledReceipt>[];
    for (final r in rows) {
      final receipt = _mapReceipt(r);
      final replacement = await _db.getOptional(
        '''
        SELECT id FROM nota
        WHERE nota_akar_id = ?
          AND id != ?
          AND status IN ('terkunci', 'harga_menyusul')
        LIMIT 1
        ''',
        [receipt.rootReceiptId, receipt.id],
      );
      final payRows = await _db.getAll(
        '''
        SELECT b.id, b.jumlah, b.kode_hp
        FROM buku_kas b
        WHERE b.nota_akar_id = ?
          AND b.buku = 'pengepul_anggota'
          AND b.jenis IN ('bayar_tunai', 'uang_muka')
          AND NOT EXISTS (
            SELECT 1 FROM buku_kas rev
            WHERE rev.jenis = 'pembalik' AND rev.membalik_id = b.id
          )
        ''',
        [receipt.rootReceiptId],
      );
      final paid = payRows.fold<int>(0, (s, p) => s + (p['jumlah'] as int));
      final payDev = payRows.isNotEmpty
          ? (payRows.first['kode_hp'] as String?) ?? ''
          : '';
      final detected = detectOrphanedPaymentOnCancelledReceipt(
        receipt: receipt,
        memberName: (r['anggota_nama'] as String?) ?? '',
        hasActiveReplacementOnSameRoot: replacement != null,
        activePaidRupiah: paid,
        activePaymentRowIds: payRows.map((p) => p['id'] as String).toList(),
        paymentDeviceCode: payDev,
        cancellationDeviceCode: receipt.deviceCode,
      );
      if (detected != null) out.add(detected);
    }
    return out;
  }

  /// Converts orphaned active payments on a cancelled receipt into member `titipan` (`UC-13-T6`).
  Future<void> convertOrphanedPaymentToDeposit({
    required String receiptId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final now = _clock.nowIsoUtc();
    final cleanCode = deviceCode.trim().toUpperCase();

    await _db.writeTransaction((tx) async {
      final row = await _selectReceiptRow(tx, receiptId);
      if (row == null) throw StateError('Nota tidak ditemukan: $receiptId');
      final oldReceipt = _mapReceipt(row);
      await _convertOldMemberPaymentsOnCancellation(
        tx,
        oldReceipt: oldReceipt,
        reason: reason,
        actorAccountId: actorAccountId,
        deviceCode: cleanCode,
        nowIso: now,
      );
    });
  }

  /// A correction draft must go through [lockCorrectionReceipt], which also
  /// cancels the receipt it replaces; locking it alone would count both.
  void _rejectCorrectionDraft(Receipt receipt) {
    if (receipt.correctsReceiptId != null) {
      throw StateError('Draf koreksi dikunci lewat koreksi nota');
    }
  }

  Future<Map<String, dynamic>?> _selectReceiptRow(
    SqliteWriteContext tx,
    String receiptId,
  ) {
    return tx.getOptional(
      '''
      SELECT id, bisnis_id, sesi_id, anggota_id, nomor, status,
             total_netto_gram, penyesuaian, keterangan_penyesuaian,
             total_nilai, nota_akar_id, mengoreksi_nota_id, alasan_koreksi,
             pengantar, dikunci_pada, dibuat_pada, kode_hp
      FROM nota
      WHERE id = ?
      ''',
      [receiptId],
    );
  }

  Future<String> _nextDeviceReceiptNumber(
    SqliteWriteContext tx,
    String cleanCode,
  ) async {
    final existingNumbers = await tx.getAll(
      '''
      SELECT nomor
      FROM nota
      WHERE nomor LIKE ?
        AND nomor IS NOT NULL
        AND nomor != ''
      ''',
      ['$cleanCode-%'],
    );
    var maxSeq = 0;
    for (final nr in existingNumbers) {
      final parsed = parseReceiptSequence(
        (nr['nomor'] as String?) ?? '',
        cleanCode,
      );
      if (parsed != null && parsed > maxSeq) {
        maxSeq = parsed;
      }
    }
    return formatReceiptNumber(cleanCode, maxSeq + 1);
  }

  Receipt _mapReceipt(Map<String, dynamic> row) {
    return Receipt(
      id: row['id'] as String,
      businessId: row['bisnis_id'] as String,
      sessionId: row['sesi_id'] as String,
      memberId: row['anggota_id'] as String,
      number: (row['nomor'] as String?) ?? '',
      status: ReceiptStatus.fromDbValue(row['status'] as String),
      totalNettoGram: (row['total_netto_gram'] as int?) ?? 0,
      adjustmentRupiah: (row['penyesuaian'] as int?) ?? 0,
      adjustmentNote: row['keterangan_penyesuaian'] as String?,
      totalValueRupiah: row['total_nilai'] as int?,
      rootReceiptId: (row['nota_akar_id'] as String?) ?? (row['id'] as String),
      correctsReceiptId: row['mengoreksi_nota_id'] as String?,
      correctionReason: row['alasan_koreksi'] as String?,
      delivererName: row['pengantar'] as String?,
      lockedAt: row['dikunci_pada'] as String?,
      createdAt: (row['dibuat_pada'] as String?) ?? '',
      deviceCode: (row['kode_hp'] as String?) ?? '',
    );
  }

  ReceiptFeedback _mapFeedback(Map<String, dynamic> row) {
    return ReceiptFeedback(
      id: row['id'] as String,
      businessId: row['bisnis_id'] as String,
      receiptId: row['nota_id'] as String,
      type: ReceiptFeedbackType.fromDbValue(row['tanggapan'] as String),
      message: row['pesan'] as String?,
      reply: row['balasan'] as String?,
      repliedAt: row['dibalas_pada'] as String?,
      createdAt: (row['dibuat_pada'] as String?) ?? '',
    );
  }

  ReceiptLinkRecord _mapLink(Map<String, dynamic> row) {
    return ReceiptLinkRecord(
      id: row['id'] as String,
      businessId: row['bisnis_id'] as String,
      receiptId: row['nota_id'] as String,
      tokenHash: row['token_hash'] as String,
      expiresAt: row['kedaluwarsa_pada'] as String,
      revokedAt: row['dimatikan_pada'] as String?,
      createdAt: (row['dibuat_pada'] as String?) ?? '',
    );
  }
}

final receiptRepositoryProvider = Provider<ReceiptRepository>((ref) {
  return ReceiptRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
