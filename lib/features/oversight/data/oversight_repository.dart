import 'dart:math';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/garden/domain/auto_checks.dart';
import 'package:bukutimbang/features/oversight/domain/oversight_models.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Repository for owner-only `acuan_harga`, `cek_lapangan`, `pemeriksaan`
/// explanation/rejection workflow, and 3-month factual summaries (`UC-18-T6`, `T7`, `T11`).
class OversightRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;

  const OversightRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator;

  /// Owner-only creation of a price reference (`acuan_harga`, `UC-18-T6`, K7).
  Future<PriceReference> savePriceReference({
    required String plotId,
    required String actorAccountId,
    required String deviceCode,
    required String dateYmd,
    required int pricePerKg,
    String? note,
  }) async {
    await _assertOwner(plotId, actorAccountId, 'savePriceReference');
    if (pricePerKg <= 0) {
      throw ArgumentError('Price reference must be positive');
    }

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final cleanNote =
        (note == null || note.trim().isEmpty) ? null : note.trim();

    await _db.execute(
      '''
      INSERT INTO acuan_harga (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, tanggal, harga_per_kg, catatan
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [id, now, actorAccountId, deviceCode, plotId, dateYmd, pricePerKg, cleanNote],
    );

    return PriceReference(
      id: id,
      plotId: plotId,
      dateYmd: dateYmd,
      pricePerKg: pricePerKg,
      note: cleanNote,
      createdAt: now,
    );
  }

  /// Returns latest `acuan_harga` for [plotId], or null if unset.
  Future<PriceReference?> getLatestPriceReference(String plotId) async {
    final row = await _db.getOptional(
      '''
      SELECT * FROM acuan_harga
      WHERE lahan_id = ?
      ORDER BY tanggal DESC, dibuat_pada DESC
      LIMIT 1
      ''',
      [plotId],
    );
    if (row == null) return null;
    return PriceReference(
      id: row['id'] as String,
      plotId: row['lahan_id'] as String,
      dateYmd: row['tanggal'] as String,
      pricePerKg: row['harga_per_kg'] as int,
      note: row['catatan'] as String?,
      createdAt: row['dibuat_pada'] as String,
    );
  }

  /// Generates monthly random checks for [plotId] in [monthYm] (`YYYY-MM`)
  /// (`UC-18-T6`, `T11`, K9, K14):
  /// - Normally picks **1** receipt per plot per month (prioritizing new collectors).
  /// - If the previous month had a `beda` outcome, picks **2** receipts (K14).
  /// - Once both checks in the previous month are `cocok`, returns to **1**.
  Future<List<FieldCheckRecord>> generateMonthlyRandomChecks({
    required String plotId,
    required String actorAccountId,
    required String deviceCode,
    required String monthYm,
    required String previousMonthYm,
    Random? random,
  }) async {
    await _assertOwner(plotId, actorAccountId, 'generateMonthlyRandomChecks');

    // Return existing picks for this month if already generated
    final existing = await _db.getAll(
      '''
      SELECT * FROM cek_lapangan
      WHERE lahan_id = ? AND jenis = 'cek_acak' AND substr(dipilih_pada, 1, 7) = ?
      ORDER BY dipilih_pada ASC
      ''',
      [plotId, monthYm],
    );
    if (existing.isNotEmpty) {
      return existing.map(_mapFieldCheck).toList(growable: false);
    }

    // Check previous month outcomes to decide 1 vs 2 picks (K14)
    final prevRows = await _db.getAll(
      '''
      SELECT hasil FROM cek_lapangan
      WHERE lahan_id = ? AND jenis = 'cek_acak' AND substr(dipilih_pada, 1, 7) = ?
      ''',
      [plotId, previousMonthYm],
    );
    final prevOutcomes = prevRows
        .map((r) => FieldCheckOutcome.fromDbValue(r['hasil'] as String?))
        .whereType<FieldCheckOutcome>()
        .toList();
    final targetCount = requiredRandomCheckCount(
      previousMonthOutcomes: prevOutcomes,
    );

    // Find active non-duplicate receipts in [monthYm]
    final receiptRows = await _db.getAll(
      '''
      SELECT id, nama_pengepul
      FROM nota_lahan
      WHERE lahan_id = ?
        AND substr(tanggal, 1, 7) = ?
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
        AND ganda_dari_id IS NULL
      ORDER BY tanggal DESC
      ''',
      [plotId, monthYm],
    );
    if (receiptRows.isEmpty) return const [];

    // Identify collectors seen BEFORE [monthYm] so new collectors are prioritized
    final priorCollectorRows = await _db.getAll(
      '''
      SELECT DISTINCT LOWER(TRIM(COALESCE(nama_pengepul, ''))) AS col
      FROM nota_lahan
      WHERE lahan_id = ?
        AND substr(tanggal, 1, 7) < ?
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
      ''',
      [plotId, monthYm],
    );
    final knownCollectors = priorCollectorRows
        .map((r) => (r['col'] as String?) ?? '')
        .where((c) => c.isNotEmpty)
        .toSet();

    final candidates = receiptRows.map((r) {
      final colName = (r['nama_pengepul'] as String?) ?? '';
      final isNew =
          colName.trim().isNotEmpty &&
          !knownCollectors.contains(colName.trim().toLowerCase());
      return RandomCheckCandidate(
        plotReceiptId: r['id'] as String,
        collectorName: colName,
        isNewCollector: isNew,
      );
    }).toList();

    final picked = selectMonthlyRandomChecks(
      candidates: candidates,
      count: targetCount,
      random: random,
    );

    final selectedAt = '$monthYm-01T08:00:00Z';
    final now = _clock.nowIsoUtc();
    final created = <FieldCheckRecord>[];

    await _db.writeTransaction((tx) async {
      for (final pick in picked) {
        final id = _idGenerator.nextId();
        await tx.execute(
          '''
          INSERT INTO cek_lapangan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, nota_lahan_id, jenis, dipilih_pada,
            dikerjakan_pada, hasil, foto_path, catatan
          ) VALUES (?, ?, ?, ?, ?, ?, 'cek_acak', ?, NULL, NULL, NULL, NULL)
          ''',
          [id, now, actorAccountId, deviceCode, plotId, pick.plotReceiptId, selectedAt],
        );
        created.add(
          FieldCheckRecord(
            id: id,
            plotId: plotId,
            plotReceiptId: pick.plotReceiptId,
            type: 'cek_acak',
            selectedAt: selectedAt,
          ),
        );
      }
    });

    return created;
  }

  /// Owner records outcome (`cocok`, `beda`, `tidak_terhubung`) of a `cek_lapangan`.
  /// When outcome is `beda`, inserts a new `pemeriksaan` so the worker can explain (`UC-18-T6`, `T11`).
  Future<FieldCheckRecord> recordFieldCheckOutcome({
    required String fieldCheckId,
    required String actorAccountId,
    required String deviceCode,
    required FieldCheckOutcome outcome,
    String? note,
    String? photoPath,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT cl.*, l.pemilik_akun_id, nl.garapan_id
      FROM cek_lapangan cl
      JOIN lahan l ON l.id = cl.lahan_id
      LEFT JOIN nota_lahan nl ON nl.id = cl.nota_lahan_id
      WHERE cl.id = ?
      ''',
      [fieldCheckId],
    );
    if (row == null) throw StateError('Field check not found: $fieldCheckId');
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyActionException('recordFieldCheckOutcome');
    }

    final now = _clock.nowIsoUtc();
    final cleanNote =
        (note == null || note.trim().isEmpty) ? null : note.trim();
    final cleanPhoto =
        (photoPath == null || photoPath.trim().isEmpty) ? null : photoPath.trim();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE cek_lapangan
        SET dikerjakan_pada = ?, hasil = ?, catatan = ?, foto_path = ?
        WHERE id = ?
        ''',
        [now, outcome.dbValue, cleanNote, cleanPhoto, fieldCheckId],
      );

      if (outcome == FieldCheckOutcome.different) {
        await tx.execute(
          '''
          INSERT INTO pemeriksaan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, garapan_id, nota_lahan_id, kabar_panen_id,
            jenis, pesan, dijelaskan_pada, penjelasan,
            penjelasan_ditolak_pada, alasan_ditolak
          ) VALUES (?, ?, ?, ?, ?, ?, ?, NULL, 'cek_acak_beda', ?, NULL, NULL, NULL, NULL)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            row['lahan_id'] as String,
            row['garapan_id'] as String?,
            row['nota_lahan_id'] as String?,
            cleanNote ??
                'Angka hasil konfirmasi dengan pengepul berbeda dari catatan. Apakah ada keterangan tambahan?',
          ],
        );
      }
    });

    final updated = await _db.get(
      'SELECT * FROM cek_lapangan WHERE id = ?',
      [fieldCheckId],
    );
    return _mapFieldCheck(updated);
  }

  /// Lists field checks for [plotId], newest first.
  Future<List<FieldCheckRecord>> listFieldChecksForPlot(String plotId) async {
    final rows = await _db.getAll(
      'SELECT * FROM cek_lapangan WHERE lahan_id = ? ORDER BY dipilih_pada DESC',
      [plotId],
    );
    return rows.map(_mapFieldCheck).toList(growable: false);
  }

  /// Worker submits (or resubmits) an explanation for an open `pemeriksaan` (`UC-18-T11`).
  /// Clears any prior `penjelasan_ditolak_pada` so the owner can review the new explanation.
  Future<void> submitExplanation({
    required String inspectionId,
    required String explanation,
  }) async {
    final clean = explanation.trim();
    if (clean.isEmpty) {
      throw ArgumentError('Explanation cannot be empty');
    }
    final now = _clock.nowIsoUtc();
    await _db.execute(
      '''
      UPDATE pemeriksaan
      SET penjelasan = ?, dijelaskan_pada = ?, penjelasan_ditolak_pada = NULL, alasan_ditolak = NULL
      WHERE id = ?
      ''',
      [clean, now, inspectionId],
    );
  }

  /// Owner rejects an implausible worker explanation (`Belum bisa diterima`, `UC-18-T11`).
  /// Keeps the check open in R13 so worker may explain again.
  Future<void> rejectExplanation({
    required String inspectionId,
    required String actorAccountId,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Rejection reason is required');
    }
    final row = await _db.getOptional(
      '''
      SELECT l.pemilik_akun_id
      FROM pemeriksaan p
      JOIN lahan l ON l.id = p.lahan_id
      WHERE p.id = ?
      ''',
      [inspectionId],
    );
    if (row == null) throw StateError('Inspection not found: $inspectionId');
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyActionException('rejectExplanation');
    }
    final now = _clock.nowIsoUtc();
    await _db.execute(
      '''
      UPDATE pemeriksaan
      SET penjelasan_ditolak_pada = ?, alasan_ditolak = ?
      WHERE id = ?
      ''',
      [now, cleanReason, inspectionId],
    );
  }

  /// Loads purely factual 3-month summary (last 90 days) for [plotId] (`UC-18-T7`).
  Future<ThreeMonthFactualSummary> loadThreeMonthSummary({
    required String plotId,
    DateTime? asOfUtc,
  }) async {
    final now = (asOfUtc ?? DateTime.parse(_clock.nowIsoUtc())).toUtc();
    final start = now.subtract(const Duration(days: 90));
    final startYmd =
        '${start.year.toString().padLeft(4, '0')}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';

    final plotRow = await _db.getOptional(
      'SELECT batas_hari_setor FROM lahan WHERE id = ?',
      [plotId],
    );
    final maxRemitDays =
        (plotRow?['batas_hari_setor'] as int?) ?? kDefaultRemitLimitDays;

    final receipts = await _db.getAll(
      '''
      SELECT id, tanggal, label_sumber, foto_path, nilai, bagian_pemilik, uang_diterima_pada
      FROM nota_lahan
      WHERE lahan_id = ?
        AND tanggal >= ?
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
        AND ganda_dari_id IS NULL
      ''',
      [plotId, startYmd],
    );

    var withoutPhoto = 0;
    var lateCount = 0;
    for (final r in receipts) {
      final source = r['label_sumber'] as String;
      final photo = r['foto_path'] as String?;
      if (source != 'dari_pengepul' && (photo == null || photo.trim().isEmpty)) {
        withoutPhoto++;
      }
      final share = (r['bagian_pemilik'] as int?) ?? 0;
      final confirmedRow = await _db.get(
        '''
        SELECT COALESCE(SUM(sn.jumlah), 0) AS total
        FROM setoran_nota sn
        JOIN setoran s ON s.id = sn.setoran_id
        WHERE sn.nota_lahan_id = ? AND s.status = 'diterima'
        ''',
        [r['id'] as String],
      );
      final confirmed = (confirmedRow['total'] as int?) ?? 0;
      final remaining = share > confirmed ? share - confirmed : 0;
      final eval = evaluateRemittanceDeadline(
        hasValue: r['nilai'] != null,
        remainingOwnerShareRupiah: remaining,
        saleDateYmd: r['tanggal'] as String,
        todayUtc: now,
        maxRemitDays: maxRemitDays,
        moneyReceivedByWorkerYmd: r['uang_diterima_pada'] as String?,
      );
      if (eval.isLate) lateCount++;
    }

    final harvestNoPhotoRow = await _db.get(
      '''
      SELECT COUNT(*) AS cnt
      FROM panen
      WHERE lahan_id = ?
        AND substr(waktu, 1, 10) >= ?
        AND (foto_path IS NULL OR TRIM(foto_path) = '')
      ''',
      [plotId, startYmd],
    );

    final mismatchRow = await _db.get(
      '''
      SELECT COUNT(*) AS cnt
      FROM pemeriksaan
      WHERE lahan_id = ?
        AND substr(dibuat_pada, 1, 10) >= ?
        AND jenis = 'hitungan_tidak_cocok'
      ''',
      [plotId, startYmd],
    );

    final duplicateRow = await _db.get(
      '''
      SELECT COUNT(*) AS cnt
      FROM pemeriksaan
      WHERE lahan_id = ?
        AND substr(dibuat_pada, 1, 10) >= ?
        AND jenis IN ('nota_ganda', 'nota_ganda_antar_kebun', 'foto_ganda')
      ''',
      [plotId, startYmd],
    );

    final diffChecksRow = await _db.get(
      '''
      SELECT COUNT(*) AS cnt
      FROM cek_lapangan
      WHERE lahan_id = ?
        AND substr(dipilih_pada, 1, 10) >= ?
        AND hasil = 'beda'
      ''',
      [plotId, startYmd],
    );

    return ThreeMonthFactualSummary(
      totalReceipts: receipts.length,
      receiptsWithoutPhoto: withoutPhoto,
      harvestsWithoutPhoto: (harvestNoPhotoRow['cnt'] as int?) ?? 0,
      lateRemittances: lateCount,
      calculationMismatches: (mismatchRow['cnt'] as int?) ?? 0,
      fieldChecksDifferent: (diffChecksRow['cnt'] as int?) ?? 0,
      duplicateFlags: (duplicateRow['cnt'] as int?) ?? 0,
    );
  }

  Future<void> _assertOwner(
    String plotId,
    String actorAccountId,
    String action,
  ) async {
    final row = await _db.getOptional(
      'SELECT pemilik_akun_id FROM lahan WHERE id = ?',
      [plotId],
    );
    if (row == null) throw StateError('Plot not found: $plotId');
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw OwnerOnlyActionException(action);
    }
  }

  FieldCheckRecord _mapFieldCheck(Map<String, Object?> row) {
    return FieldCheckRecord(
      id: row['id'] as String,
      plotId: row['lahan_id'] as String,
      plotReceiptId: row['nota_lahan_id'] as String?,
      type: row['jenis'] as String,
      selectedAt: row['dipilih_pada'] as String,
      completedAt: row['dikerjakan_pada'] as String?,
      outcome: FieldCheckOutcome.fromDbValue(row['hasil'] as String?),
      photoPath: row['foto_path'] as String?,
      note: row['catatan'] as String?,
    );
  }
}

final oversightRepositoryProvider = Provider<OversightRepository>((ref) {
  return OversightRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
