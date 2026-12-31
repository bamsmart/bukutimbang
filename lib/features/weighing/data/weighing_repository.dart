import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Exception thrown when closing a session that still has unfinished drafts.
class SessionHasDraftsException implements Exception {
  final List<Receipt> drafts;
  const SessionHasDraftsException(this.drafts);

  @override
  String toString() =>
      'SessionHasDraftsException(${drafts.length} unfinished draft receipts)';
}

/// Exception thrown when trying to mutate a non-draft (locked/cancelled) receipt.
class ReceiptLockedException implements Exception {
  final String receiptId;
  const ReceiptLockedException(this.receiptId);

  @override
  String toString() => 'ReceiptLockedException($receiptId cannot be modified)';
}

/// Repository for `sesi_timbang`, `nota` (drafts), `timbangan`, and
/// `potongan_timbangan`. All multi-table writes run in a single SQLite
/// transaction and work fully offline (`UC-08-T3`).
class WeighingRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;

  const WeighingRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator;

  /// Finds an open (`buka`) session from a previous date (before [todayYmd])
  /// so the UI can ask whether to continue yesterday's session or start a new
  /// one (`UC-08-T10`).
  Future<WeighingSession?> findOpenPreviousSession({
    required String businessId,
    required String locationId,
    required String todayYmd,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT id, bisnis_id, tempat_id, tanggal, status, dibuat_pada
      FROM sesi_timbang
      WHERE bisnis_id = ?
        AND tempat_id = ?
        AND status = 'buka'
        AND tanggal < ?
      ORDER BY tanggal DESC, dibuat_pada DESC
      LIMIT 1
      ''',
      [businessId, locationId, todayYmd],
    );
    return row == null ? null : _mapSession(row);
  }

  /// Opens or returns the existing open session for `(businessId, locationId, dateYmd)`.
  Future<WeighingSession> openOrContinueSession({
    required String businessId,
    required String locationId,
    required String dateYmd,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final existing = await _db.getOptional(
      '''
      SELECT id, bisnis_id, tempat_id, tanggal, status, dibuat_pada
      FROM sesi_timbang
      WHERE bisnis_id = ?
        AND tempat_id = ?
        AND tanggal = ?
        AND status = 'buka'
      ORDER BY dibuat_pada DESC
      LIMIT 1
      ''',
      [businessId, locationId, dateYmd],
    );
    if (existing != null) return _mapSession(existing);

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    await _db.execute(
      '''
      INSERT INTO sesi_timbang (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        bisnis_id, tempat_id, tanggal, status
      ) VALUES (?, ?, ?, ?, ?, ?, ?, 'buka')
      ''',
      [id, now, actorAccountId, deviceCode, businessId, locationId, dateYmd],
    );

    return WeighingSession(
      id: id,
      businessId: businessId,
      locationId: locationId,
      dateYmd: dateYmd,
      status: WeighingSessionStatus.open,
      createdAt: now,
    );
  }

  /// Closes [sessionId]. Throws [SessionHasDraftsException] if any draft
  /// receipts still exist in this session.
  Future<void> closeSession(String sessionId) async {
    final drafts = await listDraftReceipts(sessionId: sessionId);
    if (drafts.isNotEmpty) {
      throw SessionHasDraftsException(drafts);
    }
    await _db.execute(
      "UPDATE sesi_timbang SET status = 'tutup' WHERE id = ?",
      [sessionId],
    );
  }

  /// Lists sessions for [businessId] ordered newest-first with aggregated
  /// receipt count, draft count, total netto gram, and total Rupiah (`UC-08-T7`).
  Future<List<SessionSummary>> listSessionsWithTotals({
    required String businessId,
  }) async {
    final rows = await _db.getAll(
      '''
      SELECT s.id, s.bisnis_id, s.tempat_id, s.tanggal, s.status, s.dibuat_pada,
             COALESCE(t.nama, '') AS tempat_nama,
             COALESCE(SUM(CASE WHEN n.status IN ('terkunci', 'harga_menyusul') THEN 1 ELSE 0 END), 0) AS receipt_count,
             COALESCE(SUM(CASE WHEN n.status = 'draf' THEN 1 ELSE 0 END), 0) AS draft_count,
             COALESCE(SUM(CASE WHEN n.status IN ('terkunci', 'harga_menyusul') THEN n.total_netto_gram ELSE 0 END), 0) AS total_netto,
             COALESCE(SUM(CASE WHEN n.status = 'terkunci' THEN COALESCE(n.total_nilai, 0) ELSE 0 END), 0) AS total_nilai
      FROM sesi_timbang s
      LEFT JOIN tempat t ON t.id = s.tempat_id
      LEFT JOIN nota n ON n.sesi_id = s.id
      WHERE s.bisnis_id = ?
      GROUP BY s.id
      ORDER BY s.tanggal DESC, s.dibuat_pada DESC
      ''',
      [businessId],
    );

    return rows
        .map(
          (row) => SessionSummary(
            session: _mapSession(row),
            locationName: (row['tempat_nama'] as String?) ?? '',
            receiptCount: (row['receipt_count'] as int?) ?? 0,
            draftCount: (row['draft_count'] as int?) ?? 0,
            totalNettoGram: (row['total_netto'] as int?) ?? 0,
            totalValueRupiah: (row['total_nilai'] as int?) ?? 0,
          ),
        )
        .toList(growable: false);
  }

  /// Creates a new draft receipt (`nota` with `status = 'draf'`) in SQLite.
  Future<Receipt> createDraftReceipt({
    required String businessId,
    required String sessionId,
    required String memberId,
    String? delivererName,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final cleanDeliverer = delivererName?.trim().isEmpty ?? true
        ? null
        : delivererName!.trim();

    await _db.execute(
      '''
      INSERT INTO nota (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        bisnis_id, sesi_id, anggota_id, nomor, status,
        total_netto_gram, penyesuaian, keterangan_penyesuaian,
        total_nilai, nota_akar_id, mengoreksi_nota_id, alasan_koreksi,
        pengantar, dikunci_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, '', 'draf', 0, 0, NULL, 0, ?, NULL, NULL, ?, NULL)
      ''',
      [
        id,
        now,
        actorAccountId,
        deviceCode,
        businessId,
        sessionId,
        memberId,
        id,
        cleanDeliverer,
      ],
    );

    return Receipt(
      id: id,
      businessId: businessId,
      sessionId: sessionId,
      memberId: memberId,
      number: '',
      status: ReceiptStatus.draft,
      totalNettoGram: 0,
      adjustmentRupiah: 0,
      totalValueRupiah: 0,
      rootReceiptId: id,
      delivererName: cleanDeliverer,
      createdAt: now,
      deviceCode: deviceCode,
    );
  }

  /// Lists unfinished draft receipts for a session (or entire business if
  /// [sessionId] is omitted) so drafts can be recovered after app restart (K3).
  Future<List<Receipt>> listDraftReceipts({
    String? businessId,
    String? sessionId,
  }) async {
    final conditions = <String>["status = 'draf'"];
    final args = <Object?>[];
    if (businessId != null) {
      conditions.add('bisnis_id = ?');
      args.add(businessId);
    }
    if (sessionId != null) {
      conditions.add('sesi_id = ?');
      args.add(sessionId);
    }
    final rows = await _db.getAll(
      '''
      SELECT id, bisnis_id, sesi_id, anggota_id, nomor, status,
             total_netto_gram, penyesuaian, keterangan_penyesuaian,
             total_nilai, nota_akar_id, mengoreksi_nota_id, alasan_koreksi,
             pengantar, dikunci_pada, dibuat_pada, kode_hp
      FROM nota
      WHERE ${conditions.join(' AND ')}
      ORDER BY dibuat_pada DESC
      ''',
      args,
    );
    return rows.map(_mapReceipt).toList(growable: false);
  }

  Future<Receipt?> getReceiptById(String receiptId) =>
      _receiptById(_db, receiptId);

  Future<Receipt?> _receiptById(SqliteReadContext db, String receiptId) async {
    final row = await db.getOptional(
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
    return row == null ? null : _mapReceipt(row);
  }

  /// Loads a receipt that may still be edited. Call it inside the write
  /// transaction so a lock or second tap in between cannot slip through.
  Future<Receipt> _requireDraft(SqliteReadContext tx, String receiptId) async {
    final receipt = await _receiptById(tx, receiptId);
    if (receipt == null) throw StateError('Receipt $receiptId not found');
    if (receipt.status != ReceiptStatus.draft) {
      throw ReceiptLockedException(receiptId);
    }
    return receipt;
  }

  /// Adds one weighing (`timbangan`) together with all its copied deduction
  /// lines (`potongan_timbangan`), optional offline photo queue entry, and
  /// updated `nota` totals atomically in ONE transaction (`UC-08-T3`).
  Future<WeighingItem> addWeighingItem({
    required String businessId,
    required String receiptId,
    required String qualityId,
    required int brutoGram,
    int taraGram = 0,
    int sackCount = 0,
    required List<DeductionInput> deductions,
    int roundingGram = 0,
    int? pricePerKg,
    String? priceReason,
    String? photoLocalPath,
    required String actorAccountId,
    required String deviceCode,
    Future<void> Function()? onBeforeCommitForTest,
  }) async {
    final calc = calculateWeighing(
      brutoGram: brutoGram,
      taraGram: taraGram,
      sackCount: sackCount,
      deductions: deductions,
      roundingGram: roundingGram,
      pricePerKg: pricePerKg,
    );

    final cleanPriceReason = priceReason?.trim().isEmpty ?? true
        ? null
        : priceReason!.trim();

    final now = _clock.nowIsoUtc();
    final itemId = _idGenerator.nextId();
    final serverPhotoPath = photoLocalPath != null
        ? 'timbangan/$businessId/$itemId.jpg'
        : null;
    late final int nextSeq;

    await _db.writeTransaction((tx) async {
      final receipt = await _requireDraft(tx, receiptId);
      final existingItems = await _weighingItems(tx, receiptId);
      nextSeq = existingItems.length + 1;
      final newNettoList = [
        ...existingItems.map((e) => e.nettoGram),
        calc.nettoGram,
      ];
      final newValuesList = [
        ...existingItems.map((e) => e.valueRupiah),
        calc.valueRupiah,
      ];
      final totals = calculateReceiptTotals(
        itemNettoGrams: newNettoList,
        itemValuesRupiah: newValuesList,
        adjustmentRupiah: receipt.adjustmentRupiah,
        adjustmentNote: receipt.adjustmentNote,
      );

      await tx.execute(
        '''
        INSERT INTO timbangan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, nota_id, urutan, kualitas_id,
          bruto_gram, tara_gram, jumlah_karung,
          potongan_gram, netto_gram, harga_per_kg, alasan_harga,
          nilai, foto_path
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          itemId,
          now,
          actorAccountId,
          deviceCode,
          businessId,
          receiptId,
          nextSeq,
          qualityId,
          brutoGram,
          taraGram,
          sackCount,
          calc.deductionGram,
          calc.nettoGram,
          pricePerKg,
          cleanPriceReason,
          calc.valueRupiah,
          serverPhotoPath,
        ],
      );

      for (final d in calc.deduction.items) {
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
            deviceCode,
            businessId,
            itemId,
            d.name,
            d.method.dbValue,
            d.value,
            d.resultGram,
            d.overrideReason,
          ],
        );
      }

      if (photoLocalPath != null && serverPhotoPath != null) {
        // The camera already queued this file under the draft; keep one row.
        await tx.execute(
          'DELETE FROM antrean_foto WHERE path_hp = ? AND terkirim_pada IS NULL',
          [photoLocalPath],
        );
        await tx.execute(
          '''
          INSERT INTO antrean_foto (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
          ) VALUES (?, ?, ?, ?, 'timbangan', ?, ?, ?, 0, NULL)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            itemId,
            photoLocalPath,
            serverPhotoPath,
          ],
        );
      }

      await tx.execute(
        '''
        UPDATE nota
        SET total_netto_gram = ?, total_nilai = ?
        WHERE id = ?
        ''',
        [totals.totalNettoGram, totals.totalRupiah, receiptId],
      );

      if (onBeforeCommitForTest != null) {
        await onBeforeCommitForTest();
      }
    });

    return WeighingItem(
      id: itemId,
      businessId: businessId,
      receiptId: receiptId,
      sequence: nextSeq,
      qualityId: qualityId,
      brutoGram: brutoGram,
      taraGram: taraGram,
      sackCount: sackCount,
      deductionGram: calc.deductionGram,
      nettoGram: calc.nettoGram,
      pricePerKg: pricePerKg,
      priceReason: cleanPriceReason,
      valueRupiah: calc.valueRupiah,
      photoPath: serverPhotoPath,
      deductions: calc.deduction.items,
    );
  }

  /// Updates `penyesuaian`, `keterangan_penyesuaian`, and `pengantar` on a
  /// draft receipt (`UC-08-T9`). Rejects locked receipts or missing reason.
  Future<Receipt> updateDraftDetails({
    required String receiptId,
    int? adjustmentRupiah,
    String? adjustmentNote,
    String? delivererName,
  }) async {
    await _db.writeTransaction((tx) async {
      final receipt = await _requireDraft(tx, receiptId);
      final nextAdj = adjustmentRupiah ?? receipt.adjustmentRupiah;
      final nextNote = adjustmentRupiah != null
          ? (adjustmentNote?.trim().isEmpty ?? true ? null : adjustmentNote!.trim())
          : receipt.adjustmentNote;
      final nextDeliverer = delivererName != null
          ? (delivererName.trim().isEmpty ? null : delivererName.trim())
          : receipt.delivererName;

      final items = await _weighingItems(tx, receiptId);
      final totals = calculateReceiptTotals(
        itemNettoGrams: items.map((e) => e.nettoGram).toList(),
        itemValuesRupiah: items.map((e) => e.valueRupiah).toList(),
        adjustmentRupiah: nextAdj,
        adjustmentNote: nextNote,
      );

      await tx.execute(
        '''
        UPDATE nota
        SET penyesuaian = ?,
            keterangan_penyesuaian = ?,
            pengantar = ?,
            total_netto_gram = ?,
            total_nilai = ?
        WHERE id = ?
        ''',
        [
          nextAdj,
          nextNote,
          nextDeliverer,
          totals.totalNettoGram,
          totals.totalRupiah,
          receiptId,
        ],
      );
    });

    return (await getReceiptById(receiptId))!;
  }

  /// Deletes a draft receipt and its child weighings/deductions atomically.
  /// Locked receipts are strictly rejected (K1 in UC-09).
  Future<void> deleteDraftReceipt(String receiptId) async {
    await _db.writeTransaction((tx) async {
      if (await _receiptById(tx, receiptId) == null) return;
      await _requireDraft(tx, receiptId);
      await tx.execute(
        '''
        DELETE FROM potongan_timbangan
        WHERE timbangan_id IN (SELECT id FROM timbangan WHERE nota_id = ?)
        ''',
        [receiptId],
      );
      await tx.execute('DELETE FROM timbangan WHERE nota_id = ?', [receiptId]);
      await tx.execute('DELETE FROM nota WHERE id = ?', [receiptId]);
    });
  }

  /// Lists all [WeighingItem]s (with their copied [CalculatedDeductionItem]s)
  /// belonging to [receiptId].
  Future<List<WeighingItem>> listWeighingItems(String receiptId) =>
      _weighingItems(_db, receiptId);

  Future<List<WeighingItem>> _weighingItems(
    SqliteReadContext db,
    String receiptId,
  ) async {
    final rows = await db.getAll(
      '''
      SELECT id, bisnis_id, nota_id, urutan, kualitas_id,
             bruto_gram, tara_gram, jumlah_karung,
             potongan_gram, netto_gram, harga_per_kg, alasan_harga,
             nilai, foto_path
      FROM timbangan
      WHERE nota_id = ?
      ORDER BY urutan ASC
      ''',
      [receiptId],
    );

    final items = <WeighingItem>[];
    for (final row in rows) {
      final itemId = row['id'] as String;
      final dedRows = await db.getAll(
        '''
        SELECT nama, cara, nilai, hasil_gram, alasan_diubah
        FROM potongan_timbangan
        WHERE timbangan_id = ?
        ORDER BY dibuat_pada ASC
        ''',
        [itemId],
      );
      final deductions = dedRows
          .map(
            (d) => CalculatedDeductionItem(
              name: d['nama'] as String,
              method: DeductionMethod.fromDbValue(d['cara'] as String),
              value: d['nilai'] as int,
              resultGram: d['hasil_gram'] as int,
              overrideReason: d['alasan_diubah'] as String?,
            ),
          )
          .toList(growable: false);

      items.add(
        WeighingItem(
          id: itemId,
          businessId: row['bisnis_id'] as String,
          receiptId: row['nota_id'] as String,
          sequence: row['urutan'] as int,
          qualityId: row['kualitas_id'] as String,
          brutoGram: row['bruto_gram'] as int,
          taraGram: row['tara_gram'] as int,
          sackCount: row['jumlah_karung'] as int,
          deductionGram: row['potongan_gram'] as int,
          nettoGram: row['netto_gram'] as int,
          pricePerKg: row['harga_per_kg'] as int?,
          priceReason: row['alasan_harga'] as String?,
          valueRupiah: row['nilai'] as int?,
          photoPath: row['foto_path'] as String?,
          deductions: deductions,
        ),
      );
    }
    return items;
  }

  /// Fetches up to 10 most recent `bruto_gram` values for [memberId] to detect
  /// >3x unusual weights (`UC-08-T6`).
  Future<List<int>> getRecentMemberWeights({
    required String businessId,
    required String memberId,
  }) async {
    final rows = await _db.getAll(
      '''
      SELECT tb.bruto_gram
      FROM timbangan tb
      JOIN nota n ON n.id = tb.nota_id
      WHERE n.bisnis_id = ?
        AND n.anggota_id = ?
        AND n.status IN ('terkunci', 'harga_menyusul')
      ORDER BY tb.dibuat_pada DESC
      LIMIT 10
      ''',
      [businessId, memberId],
    );
    return rows.map((r) => r['bruto_gram'] as int).toList(growable: false);
  }

  /// Detects receipts in [businessId] with identical `(anggota_id, tanggal,
  /// total_netto_gram)` created from two different `kode_hp` (`K7`, `UC-08-T10`).
  Future<Set<String>> detectDuplicateDeviceReceiptIds({
    required String businessId,
  }) async {
    final rows = await _db.getAll(
      '''
      SELECT n.id, n.anggota_id, s.tanggal, n.total_netto_gram, n.kode_hp
      FROM nota n
      JOIN sesi_timbang s ON s.id = n.sesi_id
      WHERE n.bisnis_id = ?
        AND n.status IN ('terkunci', 'harga_menyusul')
      ''',
      [businessId],
    );
    final candidates = rows
        .map(
          (r) => DuplicateSubmissionCandidate(
            receiptId: r['id'] as String,
            memberId: r['anggota_id'] as String,
            sessionDateYmd: r['tanggal'] as String,
            totalNettoGram: r['total_netto_gram'] as int,
            deviceCode: r['kode_hp'] as String,
          ),
        )
        .toList(growable: false);
    return findDuplicateDeviceReceiptIds(candidates);
  }

  WeighingSession _mapSession(Map<String, Object?> row) {
    return WeighingSession(
      id: row['id'] as String,
      businessId: row['bisnis_id'] as String,
      locationId: row['tempat_id'] as String,
      dateYmd: row['tanggal'] as String,
      status: WeighingSessionStatus.fromDbValue(row['status'] as String),
      createdAt: (row['dibuat_pada'] as String?) ?? '',
    );
  }

  Receipt _mapReceipt(Map<String, Object?> row) {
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
      rootReceiptId: row['nota_akar_id'] as String,
      correctsReceiptId: row['mengoreksi_nota_id'] as String?,
      correctionReason: row['alasan_koreksi'] as String?,
      delivererName: row['pengantar'] as String?,
      lockedAt: row['dikunci_pada'] as String?,
      createdAt: (row['dibuat_pada'] as String?) ?? '',
      deviceCode: (row['kode_hp'] as String?) ?? '',
    );
  }
}

final weighingRepositoryProvider = Provider<WeighingRepository>((ref) {
  return WeighingRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
