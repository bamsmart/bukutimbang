import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/expenses/data/receipt_deduction_query.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Offline-first repository for `biaya_kebun`, `anggaran_kebun`, and
/// reimbursement/expense ledger entries in `buku_kas` (`UC-22`).
class ExpenseRepository {
  final PowerSyncDatabase _db;
  final IdGenerator _idGenerator;
  final Clock _clock;
  final CashLedger _ledger;

  const ExpenseRepository({
    required PowerSyncDatabase db,
    required IdGenerator idGenerator,
    required Clock clock,
    CashLedger ledger = const CashLedger(),
  }) : _db = db,
       _idGenerator = idGenerator,
       _clock = clock,
       _ledger = ledger;

  /// Records a new plantation expense (`UC-22-T2`).
  ///
  /// - If [actorAccountId] is the plot owner, `disetujui_pada` is stamped
  ///   immediately and `buku_kas` is written in the same transaction (`UC-22`).
  /// - If recorded by a worker, `disetujui_pada` stays `NULL` and NO `buku_kas`
  ///   row is written until the owner approves (`K3`).
  /// - Checks for duplicate `foto_sha256` across expenses (`K5`) and flags BOTH
  ///   the existing expense and the new expense in `pemeriksaan`.
  /// - Checks for >20% unit price jump over previous purchase of same category.
  Future<
    ({
      PlotExpense expense,
      List<String> duplicateExpenseIds,
      bool highUnitPrice,
    })
  >
  recordExpense({
    required String plotId,
    String? tenancyId,
    String? activityId,
    required String actorAccountId,
    required String deviceCode,
    required String category,
    required int amountRupiah,
    required int ownerPortionBp,
    required ExpensePayer paidBy,
    required String payDateYmd,
    String? useDateYmd,
    ExpenseGroup group = ExpenseGroup.operational,
    String? photoPath,
    String? photoSha256,
    double? quantityBought,
    String? unit,
    String? urgentReason,
  }) async {
    final saved = await recordSplitExpense(
      shares: [
        ExpensePlotShare(
          plotId: plotId,
          tenancyId: tenancyId,
          amountRupiah: amountRupiah,
          ownerPortionBp: ownerPortionBp,
        ),
      ],
      activityId: activityId,
      actorAccountId: actorAccountId,
      deviceCode: deviceCode,
      category: category,
      paidBy: paidBy,
      payDateYmd: payDateYmd,
      useDateYmd: useDateYmd,
      group: group,
      photoPath: photoPath,
      photoSha256: photoSha256,
      quantityBought: quantityBought,
      unit: unit,
      urgentReason: urgentReason,
    );
    return saved.single;
  }

  /// Records one receipt for one or more plots in a single transaction. Each
  /// owner only sees the row of their own plot. Rows of the same receipt share
  /// a photo on purpose, so they do not flag each other as duplicates.
  ///
  /// A worker buying above `batas_belanja_tanpa_izin` must give [urgentReason]
  /// (`K8`), which labels the expense for the owner to decide.
  Future<
    List<
      ({
        PlotExpense expense,
        List<String> duplicateExpenseIds,
        bool highUnitPrice,
      })
    >
  >
  recordSplitExpense({
    required List<ExpensePlotShare> shares,
    String? activityId,
    required String actorAccountId,
    required String deviceCode,
    required String category,
    required ExpensePayer paidBy,
    required String payDateYmd,
    String? useDateYmd,
    ExpenseGroup group = ExpenseGroup.operational,
    String? photoPath,
    String? photoSha256,
    double? quantityBought,
    String? unit,
    String? urgentReason,
  }) async {
    if (shares.isEmpty) throw ArgumentError('Minimal satu kebun harus dipilih');
    if (shares.map((s) => s.plotId).toSet().length != shares.length) {
      throw ArgumentError('Kebun yang sama dipilih dua kali');
    }
    final total = shares.fold<int>(0, (sum, s) => sum + s.amountRupiah);
    final rowIds = [for (final _ in shares) _idGenerator.nextId()];
    return _db.writeTransaction(
      (tx) async => [
        for (final (i, share) in shares.indexed)
          await _recordShare(
            tx,
            id: rowIds[i],
            siblingIds: rowIds,
            plotId: share.plotId,
            tenancyId: share.tenancyId,
            amountRupiah: share.amountRupiah,
            ownerPortionBp: share.ownerPortionBp,
            activityId: activityId,
            actorAccountId: actorAccountId,
            deviceCode: deviceCode,
            category: category,
            paidBy: paidBy,
            payDateYmd: payDateYmd,
            useDateYmd: useDateYmd,
            group: group,
            photoPath: photoPath,
            photoSha256: photoSha256,
            quantityBought: quantityBought == null || shares.length == 1
                ? quantityBought
                : quantityBought * share.amountRupiah / total,
            unit: unit,
            urgentReason: urgentReason,
          ),
      ],
    );
  }

  Future<
    ({
      PlotExpense expense,
      List<String> duplicateExpenseIds,
      bool highUnitPrice,
    })
  >
  _recordShare(
    SqliteWriteContext tx, {
    required String id,
    required List<String> siblingIds,
    required String plotId,
    required String? tenancyId,
    required String? activityId,
    required String actorAccountId,
    required String deviceCode,
    required String category,
    required int amountRupiah,
    required int ownerPortionBp,
    required ExpensePayer paidBy,
    required String payDateYmd,
    required String? useDateYmd,
    required ExpenseGroup group,
    required String? photoPath,
    required String? photoSha256,
    required double? quantityBought,
    required String? unit,
    required String? urgentReason,
  }) async {
    final cleanCategory = category.trim();
    if (cleanCategory.isEmpty) {
      throw ArgumentError('Jenis biaya wajib diisi');
    }
    if (amountRupiah <= 0) {
      throw ArgumentError.value(amountRupiah, 'amountRupiah');
    }
    if (ownerPortionBp < 0 || ownerPortionBp > 10000) {
      throw RangeError.range(ownerPortionBp, 0, 10000, 'ownerPortionBp');
    }
    parseYmdUtc(payDateYmd);
    if (useDateYmd != null && useDateYmd.trim().isNotEmpty) {
      parseYmdUtc(useDateYmd.trim());
    }

    final plotRow = await tx.getOptional(
      'SELECT pemilik_akun_id FROM lahan WHERE id = ?',
      [plotId],
    );
    if (plotRow == null) {
      throw StateError('Lahan tidak ditemukan: $plotId');
    }
    final isOwner = plotRow['pemilik_akun_id'] == actorAccountId;
    final reason = (urgentReason?.trim().isEmpty ?? true)
        ? null
        : urgentReason!.trim();
    final limitRow = isOwner || tenancyId == null
        ? null
        : await tx.getOptional(
            'SELECT batas_belanja_tanpa_izin FROM garapan WHERE id = ?',
            [tenancyId],
          );
    final skippedPermission = needsSpendingPermission(
      amountRupiah: amountRupiah,
      limitRupiah: limitRow?['batas_belanja_tanpa_izin'] as int?,
    );
    if (skippedPermission && reason == null) {
      throw ArgumentError('Belanja di atas batas perlu izin atau alasan');
    }

    final now = _clock.nowIsoUtc();
    final approvedAt = isOwner ? now : null;
    final cleanUseDate = (useDateYmd?.trim().isEmpty ?? true)
        ? null
        : useDateYmd!.trim();
    final cleanPhoto = (photoPath?.trim().isEmpty ?? true)
        ? null
        : photoPath!.trim();
    final cleanSha = (photoSha256?.trim().isEmpty ?? true)
        ? null
        : photoSha256!.trim();
    final cleanUnit = (unit?.trim().isEmpty ?? true) ? null : unit!.trim();

    final duplicateIds = <String>[];
    var highPrice = false;

    // K5: detect duplicate receipt photo hash across existing expenses
    if (cleanSha != null) {
      final dupRows = await tx.getAll(
        '''
          SELECT id, lahan_id, garapan_id FROM biaya_kebun
          WHERE foto_sha256 = ?
            AND id NOT IN (${List.filled(siblingIds.length, '?').join(',')})
          ''',
        [cleanSha, ...siblingIds],
      );
      for (final d in dupRows) {
        duplicateIds.add(d['id'] as String);
      }
    }

    // Check >20% unit price jump vs latest prior purchase of same category on plot
    if (quantityBought != null && quantityBought > 0) {
      final prevRow = await tx.getOptional(
        '''
          SELECT jumlah, jumlah_beli FROM biaya_kebun
          WHERE lahan_id = ?
            AND LOWER(jenis) = LOWER(?)
            AND tanggal_bayar IS NOT NULL
            AND jumlah_beli IS NOT NULL
            AND jumlah_beli > 0
          ORDER BY tanggal_bayar DESC, dibuat_pada DESC
          LIMIT 1
          ''',
        [plotId, cleanCategory],
      );
      if (prevRow != null) {
        highPrice = isUnitPriceExcessivelyHigher(
          newAmountRupiah: amountRupiah,
          newQuantity: quantityBought,
          prevAmountRupiah: prevRow['jumlah'] as int,
          prevQuantity: (prevRow['jumlah_beli'] as num).toDouble(),
        );
      }
    }

    await tx.execute(
      '''
        INSERT INTO biaya_kebun (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, kegiatan_id, jenis, jumlah,
          porsi_pemilik_bp, dibayar_oleh, tanggal_bayar, tanggal_pakai,
          golongan, foto_path, foto_sha256, jumlah_beli, satuan, disetujui_pada
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
      [
        id,
        now,
        actorAccountId,
        deviceCode,
        plotId,
        tenancyId,
        activityId,
        cleanCategory,
        amountRupiah,
        ownerPortionBp,
        paidBy.dbValue,
        payDateYmd,
        cleanUseDate,
        group.dbValue,
        cleanPhoto,
        cleanSha,
        quantityBought,
        cleanUnit,
        approvedAt,
      ],
    );

    if (cleanPhoto != null) {
      final photoQueueId = _idGenerator.nextId();
      await tx.execute(
        '''
          INSERT INTO antrean_foto (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
          ) VALUES (?, ?, ?, ?, 'biaya_kebun', ?, ?, ?, 0, NULL)
          ''',
        [
          photoQueueId,
          now,
          actorAccountId,
          deviceCode,
          id,
          cleanPhoto,
          'biaya_kebun/$photoQueueId.jpg',
        ],
      );
    }

    // K5: Flag BOTH previous expenses AND this new expense when duplicate photo found
    if (duplicateIds.isNotEmpty) {
      await _insertExpenseCheck(
        tx,
        plotId: plotId,
        tenancyId: tenancyId,
        expenseId: id,
        checkType: 'biaya_foto_ganda',
        message: 'Foto nota belanja sama dengan biaya lain.',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      for (final oldId in duplicateIds) {
        final oldRow = await tx.getOptional(
          'SELECT lahan_id, garapan_id FROM biaya_kebun WHERE id = ?',
          [oldId],
        );
        if (oldRow != null) {
          await _insertExpenseCheck(
            tx,
            plotId: oldRow['lahan_id'] as String,
            tenancyId: oldRow['garapan_id'] as String?,
            expenseId: oldId,
            checkType: 'biaya_foto_ganda',
            message: 'Foto nota belanja sama dengan biaya lain.',
            actorAccountId: actorAccountId,
            deviceCode: deviceCode,
            nowIso: now,
          );
        }
      }
    }

    if (highPrice) {
      await _insertExpenseCheck(
        tx,
        plotId: plotId,
        tenancyId: tenancyId,
        expenseId: id,
        checkType: 'biaya_harga_satuan_tinggi',
        message:
            'Harga per satuan lebih dari 20% di atas pembelian sebelumnya.',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    }

    if (skippedPermission) {
      await _insertExpenseCheck(
        tx,
        plotId: plotId,
        tenancyId: tenancyId,
        expenseId: id,
        checkType: 'biaya_tanpa_izin',
        message: 'Belanja dilakukan tanpa izin dulu.',
        explanation: reason,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    }

    if (await hasPossibleReceiptDeductionIn(
      tx,
      plotId: plotId,
      category: cleanCategory,
      dateYmd: payDateYmd,
    )) {
      await _insertExpenseCheck(
        tx,
        plotId: plotId,
        tenancyId: tenancyId,
        expenseId: id,
        checkType: 'biaya_sudah_dipotong',
        message: 'Ongkos ini sudah dipotong di nota?',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    }

    // Owner-created expense is auto-approved -> write buku_kas immediately
    if (isOwner) {
      await _writeExpenseLedgerIfNeeded(
        tx,
        expenseId: id,
        plotId: plotId,
        tenancyId: tenancyId,
        amountRupiah: amountRupiah,
        ownerPortionBp: ownerPortionBp,
        paidBy: paidBy,
        category: cleanCategory,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    }

    final expense = PlotExpense(
      id: id,
      plotId: plotId,
      tenancyId: tenancyId,
      activityId: activityId,
      category: cleanCategory,
      amountRupiah: amountRupiah,
      ownerPortionBp: ownerPortionBp,
      paidBy: paidBy,
      payDateYmd: payDateYmd,
      useDateYmd: cleanUseDate,
      group: group,
      photoPath: cleanPhoto,
      photoSha256: cleanSha,
      quantityBought: quantityBought,
      unit: cleanUnit,
      approvedAt: approvedAt,
      hasDuplicatePhotoFlag: duplicateIds.isNotEmpty,
      hasHighUnitPriceFlag: highPrice,
      createdAt: now,
      createdBy: actorAccountId,
    );

    return (
      expense: expense,
      duplicateExpenseIds: duplicateIds,
      highUnitPrice: highPrice,
    );
  }

  /// Owner approves a worker-recorded expense (`UC-22-T2`, `T3`, `K1`).
  ///
  /// Throws [OwnerOnlyExpenseException] if [actorAccountId] is not the plot owner
  /// (so a worker can NEVER approve their own expense!).
  /// Optionally lets owner adjust [overrideOwnerPortionBp] before approval.
  Future<PlotExpense> approveExpense({
    required String expenseId,
    required String actorAccountId,
    required String deviceCode,
    int? overrideOwnerPortionBp,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT b.*, l.pemilik_akun_id
      FROM biaya_kebun b
      JOIN lahan l ON l.id = b.lahan_id
      WHERE b.id = ?
      ''',
      [expenseId],
    );
    if (row == null) {
      throw StateError('Biaya kebun tidak ditemukan: $expenseId');
    }
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyExpenseException();
    }
    if (row['disetujui_pada'] != null) {
      return (await getExpenseById(expenseId))!;
    }
    if (row['tanggal_bayar'] == null) {
      throw StateError('Belanja ini belum dibayar, jadi belum bisa disetujui.');
    }

    final effectiveBp =
        overrideOwnerPortionBp ?? (row['porsi_pemilik_bp'] as int);
    if (effectiveBp < 0 || effectiveBp > 10000) {
      throw RangeError.range(effectiveBp, 0, 10000, 'overrideOwnerPortionBp');
    }

    final now = _clock.nowIsoUtc();
    final paidBy = ExpensePayer.fromDbValue(row['dibayar_oleh'] as String);

    await _db.writeTransaction((tx) async {
      final fresh = await tx.getOptional(
        'SELECT disetujui_pada FROM biaya_kebun WHERE id = ?',
        [expenseId],
      );
      if (fresh?['disetujui_pada'] != null) return;
      await tx.execute(
        '''
        UPDATE biaya_kebun
        SET porsi_pemilik_bp = ?, disetujui_pada = ?
        WHERE id = ?
        ''',
        [effectiveBp, now, expenseId],
      );

      await _writeExpenseLedgerIfNeeded(
        tx,
        expenseId: expenseId,
        plotId: row['lahan_id'] as String,
        tenancyId: row['garapan_id'] as String?,
        amountRupiah: row['jumlah'] as int,
        ownerPortionBp: effectiveBp,
        paidBy: paidBy,
        category: row['jenis'] as String,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });

    return (await getExpenseById(expenseId))!;
  }

  /// Owner rejects an unapproved expense with a mandatory [reason].
  /// Never writes `buku_kas` and records the rejection reason for the worker.
  Future<void> rejectExpense({
    required String expenseId,
    required String actorAccountId,
    required String deviceCode,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Alasan penolakan biaya wajib diisi');
    }
    final row = await _db.getOptional(
      '''
      SELECT b.*, l.pemilik_akun_id
      FROM biaya_kebun b
      JOIN lahan l ON l.id = b.lahan_id
      WHERE b.id = ?
      ''',
      [expenseId],
    );
    if (row == null) {
      throw StateError('Biaya kebun tidak ditemukan: $expenseId');
    }
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyExpenseException();
    }
    if (row['tanggal_bayar'] == null) {
      throw StateError('Permintaan izin dijawab lewat izin belanja.');
    }
    if (row['disetujui_pada'] != null) {
      throw StateError(
        'Biaya yang sudah disetujui harus dibatalkan dengan pembalik.',
      );
    }

    final now = _clock.nowIsoUtc();
    await _db.execute(
      '''
      INSERT INTO riwayat_perubahan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        bisnis_id, lahan_id, tabel, baris_id, kolom,
        nilai_lama, nilai_baru, alasan
      ) VALUES (?, ?, ?, ?, NULL, ?, 'biaya_kebun', ?, 'status', 'menunggu', 'ditolak', ?)
      ''',
      [
        _idGenerator.nextId(),
        now,
        actorAccountId,
        deviceCode,
        row['lahan_id'] as String,
        expenseId,
        cleanReason,
      ],
    );
  }

  /// Cancels an approved expense by appending a `pembalik` row in `buku_kas`
  /// and recording cancellation in `riwayat_perubahan` (`UC-22`).
  Future<void> cancelApprovedExpense({
    required String expenseId,
    required String actorAccountId,
    required String deviceCode,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Alasan pembatalan biaya wajib diisi');
    }
    final row = await _db.getOptional(
      '''
      SELECT b.*, l.pemilik_akun_id
      FROM biaya_kebun b
      JOIN lahan l ON l.id = b.lahan_id
      WHERE b.id = ?
      ''',
      [expenseId],
    );
    if (row == null) {
      throw StateError('Biaya kebun tidak ditemukan: $expenseId');
    }
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyExpenseException();
    }

    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      // Find associated buku_kas row(s) tagged with this expenseId in catatan
      final ledgerRows = await tx.getAll(
        '''
        SELECT id FROM buku_kas
        WHERE lahan_id = ?
          AND jenis IN ('biaya_ditanggung_penggarap', 'penggantian')
          AND catatan LIKE ?
        ''',
        [row['lahan_id'] as String, '%[biaya:$expenseId]%'],
      );
      for (final lr in ledgerRows) {
        await _ledger.writeReversal(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          reversesId: lr['id'] as String,
          note: 'Batal biaya $expenseId: $cleanReason',
        );
      }

      await tx.execute(
        'UPDATE biaya_kebun SET disetujui_pada = NULL WHERE id = ?',
        [expenseId],
      );
      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, lahan_id, tabel, baris_id, kolom,
          nilai_lama, nilai_baru, alasan
        ) VALUES (?, ?, ?, ?, NULL, ?, 'biaya_kebun', ?, 'status', 'disetujui', 'dibatalkan', ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          row['lahan_id'] as String,
          expenseId,
          cleanReason,
        ],
      );
    });
  }

  /// Records a reimbursement payment (`bayar_penggantian`) from owner to worker
  /// in `buku_kas`, reducing `efek_ganti` (`UC-22-T5`).
  Future<void> recordReimbursementPayment({
    required String plotId,
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    required int amountRupiah,
    LedgerSource source = LedgerSource.transfer,
    String? photoPath,
    String? note,
  }) async {
    if (amountRupiah <= 0) {
      throw ArgumentError.value(amountRupiah, 'amountRupiah');
    }
    final plotRow = await _db.getOptional(
      'SELECT pemilik_akun_id FROM lahan WHERE id = ?',
      [plotId],
    );
    if (plotRow == null || plotRow['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyExpenseException(
        'Hanya pemilik yang dapat mencatat pembayaran penggantian.',
      );
    }

    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await _ledger.writeEntry(
        tx,
        id: _idGenerator.nextId(),
        createdAt: now,
        createdBy: actorAccountId,
        deviceCode: deviceCode,
        book: LedgerBook.workerOwner,
        type: LedgerEntryType.payReimbursement,
        amount: amountRupiah,
        source: source,
        plotId: plotId,
        tenancyId: tenancyId,
        photoPath: photoPath,
        note: note?.trim().isEmpty ?? true ? null : note!.trim(),
      );
    });
  }

  /// Derives current reimbursement balance (`SUM(efek_ganti)`) strictly from
  /// `buku_kas` (`UC-22-T5`). Positive means owner still owes worker.
  Future<int> getReimbursementBalance({
    required String plotId,
    String? tenancyId,
  }) async {
    final row = tenancyId != null
        ? await _db.get(
            '''
            SELECT COALESCE(SUM(efek_ganti), 0) AS bal
            FROM buku_kas
            WHERE buku = 'penggarap_pemilik'
              AND lahan_id = ?
              AND garapan_id = ?
            ''',
            [plotId, tenancyId],
          )
        : await _db.get(
            '''
            SELECT COALESCE(SUM(efek_ganti), 0) AS bal
            FROM buku_kas
            WHERE buku = 'penggarap_pemilik'
              AND lahan_id = ?
            ''',
            [plotId],
          );
    return (row['bal'] as int?) ?? 0;
  }

  /// Saves (upserts) an annual budget row for a plot + year + category (`UC-22-T4`).
  Future<void> saveAnnualBudget({
    required String plotId,
    required int year,
    required String category,
    required int budgetRupiah,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (budgetRupiah < 0) {
      throw ArgumentError.value(budgetRupiah, 'budgetRupiah');
    }
    final plotRow = await _db.getOptional(
      'SELECT pemilik_akun_id FROM lahan WHERE id = ?',
      [plotId],
    );
    if (plotRow == null || plotRow['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyExpenseException(
        'Hanya pemilik yang dapat mengatur anggaran kebun.',
      );
    }

    final cleanCat = category.trim();
    final existing = await _db.getOptional(
      '''
      SELECT id FROM anggaran_kebun
      WHERE lahan_id = ? AND tahun = ? AND LOWER(jenis) = LOWER(?)
      ''',
      [plotId, year, cleanCat],
    );
    if (existing != null) {
      await _db.execute('UPDATE anggaran_kebun SET jumlah = ? WHERE id = ?', [
        budgetRupiah,
        existing['id'] as String,
      ]);
    } else {
      await _db.execute(
        '''
        INSERT INTO anggaran_kebun (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, tahun, jenis, jumlah
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          _idGenerator.nextId(),
          _clock.nowIsoUtc(),
          actorAccountId,
          deviceCode,
          plotId,
          year,
          cleanCat,
          budgetRupiah,
        ],
      );
    }
  }

  /// Loads annual budget vs actual realization (owner share of approved
  /// operational expenses), cost/ha, cost/kg, completed tasks count, and
  /// fertilizer/chemical stock with 30-day alert (`UC-22-T4`, `K2`, `K4`).
  Future<BudgetActualSummary> loadBudgetVsActual({
    required String plotId,
    required int year,
    String? todayYmd,
  }) async {
    final plotRow = await _db.getOptional(
      'SELECT luas_m2 FROM lahan WHERE id = ?',
      [plotId],
    );
    if (plotRow == null) {
      throw StateError('Lahan tidak ditemukan: $plotId');
    }
    final areaM2 = plotRow['luas_m2'] as int;
    final today = todayYmd ?? formatYmdUtc(_clock.localToday());
    final yearPrefix = '${year.toString().padLeft(4, '0')}-%';

    final budgetRows = await _db.getAll(
      '''
      SELECT jenis, jumlah FROM anggaran_kebun
      WHERE lahan_id = ? AND tahun = ?
      ORDER BY jenis ASC
      ''',
      [plotId, year],
    );

    final expenseRows = await _db.getAll(
      '''
      SELECT jenis, jumlah, porsi_pemilik_bp
      FROM biaya_kebun
      WHERE lahan_id = ?
        AND disetujui_pada IS NOT NULL
        AND golongan = 'operasional'
        AND tanggal_bayar LIKE ?
      ''',
      [plotId, yearPrefix],
    );

    final budgetByCat = <String, int>{};
    final actualByCat = <String, int>{};
    final allCats = <String>{};

    for (final b in budgetRows) {
      final cat = b['jenis'] as String;
      allCats.add(cat);
      budgetByCat[cat] = (budgetByCat[cat] ?? 0) + (b['jumlah'] as int);
    }
    for (final e in expenseRows) {
      final cat = e['jenis'] as String;
      allCats.add(cat);
      final ownerCost = ownerPortionRupiahR8(
        amountRupiah: e['jumlah'] as int,
        ownerPortionBp: e['porsi_pemilik_bp'] as int,
      );
      actualByCat[cat] = (actualByCat[cat] ?? 0) + ownerCost;
    }

    final sortedCats = allCats.toList()..sort();
    final comparisons = <BudgetCategoryComparison>[];
    var totalBudget = 0;
    var totalActual = 0;
    for (final cat in sortedCats) {
      final b = budgetByCat[cat] ?? 0;
      final a = actualByCat[cat] ?? 0;
      totalBudget += b;
      totalActual += a;
      comparisons.add(
        BudgetCategoryComparison(
          category: cat,
          budgetRupiah: b,
          actualRupiah: a,
          varianceRupiah: a - b,
        ),
      );
    }

    // Total produced kg (netto_gram) for cost/kg calculation
    final yieldRow = await _db.get(
      '''
      SELECT COALESCE(SUM(netto_gram), 0) AS total_gram
      FROM nota_lahan
      WHERE lahan_id = ?
        AND tanggal LIKE ?
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
        AND ganda_dari_id IS NULL
      ''',
      [plotId, yearPrefix],
    );
    final totalNettoGram = (yieldRow['total_gram'] as int?) ?? 0;

    // Completed care tasks in this year
    final taskRow = await _db.get(
      '''
      SELECT COUNT(*) AS cnt FROM kegiatan_kebun
      WHERE lahan_id = ?
        AND status = 'selesai'
        AND COALESCE(selesai, rencana) LIKE ?
      ''',
      [plotId, yearPrefix],
    );
    final completedTasksCount = (taskRow['cnt'] as int?) ?? 0;

    final stockItems = await loadStockItems(plotId: plotId, todayYmd: today);

    return BudgetActualSummary(
      plotId: plotId,
      year: year,
      areaM2: areaM2,
      totalBudgetRupiah: totalBudget,
      totalActualRupiah: totalActual,
      varianceRupiah: totalActual - totalBudget,
      costPerHectareRupiah: calculateCostPerHectareRupiah(
        actualCostRupiah: totalActual,
        areaM2: areaM2,
      ),
      costPerKgRupiah: calculateCostPerKgRupiah(
        actualCostRupiah: totalActual,
        totalNettoGram: totalNettoGram,
      ),
      completedTasksCount: completedTasksCount,
      categories: comparisons,
      stockItems: stockItems,
    );
  }

  /// Calculates remaining fertilizer/chemical stock (`dibeli - ditebar`) for
  /// [plotId] and checks the 30-day leftover alert (`UC-22`, `K4`).
  Future<List<StockItemStatus>> loadStockItems({
    required String plotId,
    String? todayYmd,
  }) async {
    final today = todayYmd ?? formatYmdUtc(_clock.localToday());
    final boughtRows = await _db.getAll(
      '''
      SELECT jenis, COALESCE(satuan, 'karung') AS satuan,
             SUM(jumlah_beli) AS total_beli
      FROM biaya_kebun
      WHERE lahan_id = ?
        AND disetujui_pada IS NOT NULL
        AND jumlah_beli IS NOT NULL
        AND jumlah_beli > 0
      GROUP BY jenis, COALESCE(satuan, 'karung')
      ORDER BY jenis ASC
      ''',
      [plotId],
    );

    final usedRows = await _db.getAll(
      '''
      SELECT pekerjaan, COALESCE(satuan, 'karung') AS satuan,
             SUM(jumlah_pakai) AS total_pakai,
             MAX(COALESCE(selesai, rencana)) AS last_date
      FROM kegiatan_kebun
      WHERE lahan_id = ?
        AND status = 'selesai'
        AND jumlah_pakai IS NOT NULL
        AND jumlah_pakai > 0
      GROUP BY pekerjaan, COALESCE(satuan, 'karung')
      ''',
      [plotId],
    );

    final items = <StockItemStatus>[];
    for (final b in boughtRows) {
      final category = b['jenis'] as String;
      final unit = b['satuan'] as String;
      final bought = (b['total_beli'] as num).toDouble();

      double used = 0;
      String? lastUsageDate;
      for (final u in usedRows) {
        final taskName = u['pekerjaan'] as String;
        final uUnit = u['satuan'] as String;
        final catMatches =
            (isFertilizingTask(category) && isFertilizingTask(taskName)) ||
            category.toLowerCase() == taskName.toLowerCase();
        if (catMatches && uUnit.toLowerCase() == unit.toLowerCase()) {
          used += (u['total_pakai'] as num).toDouble();
          final d = u['last_date'] as String?;
          if (d != null &&
              (lastUsageDate == null || d.compareTo(lastUsageDate) > 0)) {
            lastUsageDate = d;
          }
        }
      }

      items.add(
        evaluateStockStatus(
          category: category,
          unit: unit,
          boughtQuantity: bought,
          usedQuantity: used,
          lastUsageDateYmd: lastUsageDate,
          todayYmd: today,
        ),
      );
    }

    return items;
  }

  /// Lists all expenses for [plotId] newest first, hydrated with rejection &
  /// anomaly flags (`UC-22`).
  Future<List<PlotExpense>> listExpensesForPlot(String plotId) async {
    final rows = await _db.getAll(
      '''
      SELECT * FROM biaya_kebun
      WHERE lahan_id = ?
      ORDER BY COALESCE(tanggal_bayar, substr(dibuat_pada, 1, 10)) DESC,
               dibuat_pada DESC
      ''',
      [plotId],
    );
    return _hydrateExpenses(rows);
  }

  Future<PlotExpense?> getExpenseById(String expenseId) async {
    final row = await _db.getOptional(
      'SELECT * FROM biaya_kebun WHERE id = ?',
      [expenseId],
    );
    if (row == null) return null;
    final list = await _hydrateExpenses([row]);
    return list.first;
  }

  Future<List<PlotExpense>> _hydrateExpenses(
    List<Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) return const [];
    final ids = rows.map((r) => r['id'] as String).toList();
    final placeholders = List.filled(ids.length, '?').join(',');

    final historyRows = await _db.getAll('''
      SELECT baris_id, nilai_baru, alasan FROM riwayat_perubahan
      WHERE tabel = 'biaya_kebun' AND baris_id IN ($placeholders)
      ORDER BY dibuat_pada ASC
      ''', ids);
    final rejectedReasons = <String, String>{};
    final cancelledIds = <String>{};
    final deniedReasons = <String, String?>{};
    for (final h in historyRows) {
      final bid = h['baris_id'] as String;
      final newVal = h['nilai_baru'] as String?;
      if (newVal == 'ditolak') {
        rejectedReasons[bid] = (h['alasan'] as String?) ?? '';
      } else if (newVal == 'dibatalkan') {
        cancelledIds.add(bid);
      } else if (newVal == 'tidak_diizinkan') {
        deniedReasons[bid] = h['alasan'] as String?;
      }
    }

    final checkRows = await _db.getAll('''
      SELECT biaya_kebun_id, jenis, pesan, penjelasan FROM pemeriksaan
      WHERE biaya_kebun_id IN ($placeholders)
      ORDER BY dibuat_pada ASC, id ASC
      ''', ids);
    final questions = <String, List<ExpenseQuestion>>{};
    for (final c in checkRows) {
      questions
          .putIfAbsent(c['biaya_kebun_id'] as String, () => [])
          .add(
            ExpenseQuestion(
              type: c['jenis'] as String,
              message: (c['pesan'] as String?) ?? '',
              explanation: c['penjelasan'] as String?,
            ),
          );
    }

    return [
      for (final r in rows)
        PlotExpense(
          id: r['id'] as String,
          plotId: r['lahan_id'] as String,
          tenancyId: r['garapan_id'] as String?,
          activityId: r['kegiatan_id'] as String?,
          category: r['jenis'] as String,
          amountRupiah: r['jumlah'] as int,
          ownerPortionBp: r['porsi_pemilik_bp'] as int,
          paidBy: ExpensePayer.fromDbValue(r['dibayar_oleh'] as String),
          payDateYmd: r['tanggal_bayar'] as String?,
          useDateYmd: r['tanggal_pakai'] as String?,
          group: ExpenseGroup.fromDbValue(r['golongan'] as String),
          photoPath: r['foto_path'] as String?,
          photoSha256: r['foto_sha256'] as String?,
          quantityBought: (r['jumlah_beli'] as num?)?.toDouble(),
          unit: r['satuan'] as String?,
          approvedAt: r['disetujui_pada'] as String?,
          rejectedReason: rejectedReasons[r['id'] as String],
          isCancelled: cancelledIds.contains(r['id'] as String),
          hasDuplicatePhotoFlag:
              questions[r['id']]?.any((q) => q.type == 'biaya_foto_ganda') ??
              false,
          hasHighUnitPriceFlag:
              questions[r['id']]?.any(
                (q) => q.type == 'biaya_harga_satuan_tinggi',
              ) ??
              false,
          permissionGrantedAt: r['izin_pada'] as String?,
          permissionDeniedAt: r['ditolak_pada'] as String?,
          permissionDeniedReason: deniedReasons[r['id']],
          goodsArrivedAt: r['diterima_barang_pada'] as String?,
          arrivalPhotoPath: r['foto_terima_path'] as String?,
          questions: questions[r['id']] ?? const [],
          createdAt: r['dibuat_pada'] as String,
          createdBy: r['dibuat_oleh'] as String,
        ),
    ];
  }

  Future<void> _writeExpenseLedgerIfNeeded(
    SqliteWriteContext tx, {
    required String expenseId,
    required String plotId,
    required String? tenancyId,
    required int amountRupiah,
    required int ownerPortionBp,
    required ExpensePayer paidBy,
    required String category,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) async {
    final split = calculateExpenseSplitR8(
      amountRupiah: amountRupiah,
      mode: ExpenseResponsibilityMode.agreedSplit,
      agreedOwnerBp: ownerPortionBp,
      paidBy: paidBy,
    );
    if (split.ledgerEntryType == null || split.ledgerEntryAmountRupiah <= 0) {
      return;
    }
    await _ledger.writeEntry(
      tx,
      id: _idGenerator.nextId(),
      createdAt: nowIso,
      createdBy: actorAccountId,
      deviceCode: deviceCode,
      book: LedgerBook.workerOwner,
      type: split.ledgerEntryType!,
      amount: split.ledgerEntryAmountRupiah,
      source: LedgerSource.nonCash,
      plotId: plotId,
      tenancyId: tenancyId,
      note: '$category [biaya:$expenseId]',
    );
  }

  Future<void> _insertExpenseCheck(
    SqliteWriteContext tx, {
    required String plotId,
    required String? tenancyId,
    required String expenseId,
    required String checkType,
    required String message,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
    String? explanation,
  }) async {
    // `garapan_id` is required on the server, so fall back to the running one.
    final tenancy =
        tenancyId ??
        (await tx.getOptional(
              "SELECT id FROM garapan WHERE lahan_id = ? AND status = 'aktif' "
              'ORDER BY mulai DESC LIMIT 1',
              [plotId],
            ))?['id']
            as String?;
    if (tenancy == null) return;
    await tx.execute(
      '''
      INSERT INTO pemeriksaan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, garapan_id, biaya_kebun_id,
        jenis, pesan, dijelaskan_pada, penjelasan,
        penjelasan_ditolak_pada, alasan_ditolak
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, NULL)
      ''',
      [
        _idGenerator.nextId(),
        nowIso,
        actorAccountId,
        deviceCode,
        plotId,
        tenancy,
        expenseId,
        checkType,
        message,
        explanation == null ? null : nowIso,
        explanation,
      ],
    );
  }
}

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return ExpenseRepository(
    db: ref.watch(databaseProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
  );
});
