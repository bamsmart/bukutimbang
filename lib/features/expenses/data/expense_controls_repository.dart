import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/expenses/data/receipt_deduction_query.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Offline-first writes that keep garden costs honest (`UC-22-T7`..`T9`):
/// agreed work rates and wages, spending permission, goods receipt, and the
/// tool list. Every flag is a question in `pemeriksaan`, never a verdict.
class ExpenseControlsRepository {
  final PowerSyncDatabase _db;
  final IdGenerator _idGenerator;
  final Clock _clock;
  final CashLedger _ledger;

  const ExpenseControlsRepository({
    required PowerSyncDatabase db,
    required IdGenerator idGenerator,
    required Clock clock,
    CashLedger ledger = const CashLedger(),
  }) : _db = db,
       _idGenerator = idGenerator,
       _clock = clock,
       _ledger = ledger;

  // ── Work rates (`UC-22-T7`) ────────────────────────────────────────────────

  /// Adds a new rate row. Old rows stay, so past wages keep their own rate.
  Future<WorkRate> saveWorkRate({
    required String plotId,
    required String actorAccountId,
    required String deviceCode,
    required String workName,
    required WorkUnit unit,
    required int unitPriceRupiah,
    required String effectiveFromYmd,
  }) async {
    final name = workName.trim();
    if (name.isEmpty) throw ArgumentError('Nama pekerjaan wajib diisi');
    if (unitPriceRupiah <= 0) {
      throw ArgumentError.value(unitPriceRupiah, 'unitPriceRupiah');
    }
    parseYmdUtc(effectiveFromYmd);
    await _requireOwner(plotId, actorAccountId);
    final id = _idGenerator.nextId();
    await _db.execute(
      '''
      INSERT INTO tarif_kerja (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, pekerjaan, satuan_kerja, harga_satuan, berlaku_dari
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        id,
        _clock.nowIsoUtc(),
        actorAccountId,
        deviceCode,
        plotId,
        name,
        unit.dbValue,
        unitPriceRupiah,
        effectiveFromYmd,
      ],
    );
    return WorkRate(
      id: id,
      plotId: plotId,
      workName: name,
      unit: unit,
      unitPriceRupiah: unitPriceRupiah,
      effectiveFromYmd: effectiveFromYmd,
    );
  }

  Future<void> approveWorkRateAsWorker({
    required String rateId,
    required String actorAccountId,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT t.id FROM tarif_kerja t
      JOIN garapan g ON g.lahan_id = t.lahan_id
      WHERE t.id = ? AND g.penggarap_akun_id = ? AND g.status = 'aktif'
      ''',
      [rateId, actorAccountId],
    );
    if (row == null) {
      throw StateError('Tarif hanya disetujui penggarap yang masih aktif.');
    }
    await _db.execute(
      '''
      UPDATE tarif_kerja SET disetujui_penggarap_pada = ?
      WHERE id = ? AND disetujui_penggarap_pada IS NULL
      ''',
      [_clock.nowIsoUtc(), rateId],
    );
  }

  Future<List<WorkRate>> listWorkRates(String plotId) async {
    final rows = await _db.getAll(
      '''
      SELECT * FROM tarif_kerja WHERE lahan_id = ?
      ORDER BY pekerjaan ASC, berlaku_dari ASC, dibuat_pada ASC
      ''',
      [plotId],
    );
    return [
      for (final r in rows)
        WorkRate(
          id: r['id'] as String,
          plotId: r['lahan_id'] as String,
          workName: r['pekerjaan'] as String,
          unit: WorkUnit.fromDbValue(r['satuan_kerja'] as String),
          unitPriceRupiah: r['harga_satuan'] as int,
          effectiveFromYmd: r['berlaku_dari'] as String,
          workerApprovedAt: r['disetujui_penggarap_pada'] as String?,
        ),
    ];
  }

  /// Records a wage as `biaya_kebun` plus `pekerja_biaya` and its questions in
  /// one transaction (`K6`, `K7`, `K9`, `K11`).
  Future<({String expenseId, WageEvaluation evaluation, bool maybeDeducted})>
  recordWage({
    required String plotId,
    required String? tenancyId,
    required String actorAccountId,
    required String deviceCode,
    required String workName,
    required WorkUnit unit,
    required int workAmount,
    required int unitPriceRupiah,
    required int billedRupiah,
    required int ownerPortionBp,
    required ExpensePayer paidBy,
    required String payDateYmd,
    required String workDateYmd,
    List<DailyWorkerInput> workers = const [],
    String? activityId,
    String? photoPath,
    String? photoSha256,
  }) async {
    final name = workName.trim();
    if (name.isEmpty) throw ArgumentError('Nama pekerjaan wajib diisi');
    if (billedRupiah <= 0) {
      throw ArgumentError.value(billedRupiah, 'billedRupiah');
    }
    if (ownerPortionBp < 0 || ownerPortionBp > 10000) {
      throw RangeError.range(ownerPortionBp, 0, 10000, 'ownerPortionBp');
    }
    parseYmdUtc(payDateYmd);
    parseYmdUtc(workDateYmd);
    if (unit == WorkUnit.personDay) {
      if (!areDailyWorkersComplete(personDays: workAmount, workers: workers)) {
        throw ArgumentError(
          'Jumlah hari tiap nama harus sama dengan jumlah hari kerja',
        );
      }
      if (_clean(photoPath) == null) {
        throw ArgumentError('Foto saat bekerja wajib untuk upah harian');
      }
    }

    final plot = await _loadPlot(plotId);
    final isOwner = plot['pemilik_akun_id'] == actorAccountId;
    final rate = effectiveWorkRate(
      rates: await listWorkRates(plotId),
      workName: name,
      unit: unit,
      dateYmd: workDateYmd,
    );
    final evaluation = evaluateWageR18(
      unit: unit,
      workAmount: workAmount,
      unitPriceRupiah: unitPriceRupiah,
      billedRupiah: billedRupiah,
      agreedRateRupiah: rate?.unitPriceRupiah,
      plotAreaM2: plot['luas_m2'] as int,
    );
    final category = 'Upah $name';
    final maybeDeducted = await hasPossibleReceiptDeduction(
      plotId: plotId,
      category: category,
      dateYmd: payDateYmd,
    );

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO biaya_kebun (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, kegiatan_id, jenis, jumlah,
          porsi_pemilik_bp, dibayar_oleh, tanggal_bayar, tanggal_pakai,
          golongan, foto_path, foto_sha256,
          jumlah_kerja, satuan_kerja, harga_satuan, disetujui_pada
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'operasional', ?, ?, ?, ?, ?, ?)
        ''',
        [
          id,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          activityId,
          category,
          billedRupiah,
          ownerPortionBp,
          paidBy.dbValue,
          payDateYmd,
          workDateYmd,
          _clean(photoPath),
          _clean(photoSha256),
          workAmount,
          unit.dbValue,
          unitPriceRupiah,
          isOwner ? now : null,
        ],
      );
      await _queuePhoto(
        tx,
        table: 'biaya_kebun',
        rowId: id,
        localPath: photoPath,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      if (unit == WorkUnit.personDay) {
        for (final w in workers) {
          await tx.execute(
            '''
            INSERT INTO pekerja_biaya (
              id, dibuat_pada, dibuat_oleh, kode_hp,
              lahan_id, garapan_id, biaya_kebun_id, nama, hari_kerja
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ''',
            [
              _idGenerator.nextId(),
              now,
              actorAccountId,
              deviceCode,
              plotId,
              tenancyId,
              id,
              w.name.trim(),
              w.workDays,
            ],
          );
        }
      }
      for (final flag in evaluation.flags) {
        await _insertCheck(
          tx,
          plotId: plotId,
          tenancyId: tenancyId,
          expenseId: id,
          type: flag.checkType,
          message: switch (flag) {
            WageFlag.amountAboveCalculation =>
              'Tagihan ${formatRupiah(billedRupiah)}, hitungan menurut hasil '
                  'kerja ${formatRupiah(evaluation.calculatedRupiah)}. '
                  'Apakah ada tambahan pekerjaan?',
            WageFlag.priceAboveRate =>
              'Harga ${formatRupiah(unitPriceRupiah)}, tarif yang disepakati '
                  '${formatRupiah(rate!.unitPriceRupiah)}. '
                  'Apakah tarifnya berubah?',
            WageFlag.areaAbovePlot =>
              'Luas kerja lebih besar dari luas kebun. '
                  'Apakah dikerjakan lebih dari sekali?',
          },
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          nowIso: now,
        );
      }
      if (maybeDeducted) {
        await _insertDeductionCheck(
          tx,
          plotId: plotId,
          tenancyId: tenancyId,
          expenseId: id,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          nowIso: now,
        );
      }
      if (isOwner) {
        await _writeLedger(
          tx,
          expenseId: id,
          plotId: plotId,
          tenancyId: tenancyId,
          amountRupiah: billedRupiah,
          ownerPortionBp: ownerPortionBp,
          paidBy: paidBy,
          category: category,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          nowIso: now,
        );
      }
    });
    return (
      expenseId: id,
      evaluation: evaluation,
      maybeDeducted: maybeDeducted,
    );
  }

  Future<List<DailyWorkerInput>> listDailyWorkers(String expenseId) async {
    final rows = await _db.getAll(
      '''
      SELECT nama, hari_kerja FROM pekerja_biaya
      WHERE biaya_kebun_id = ? ORDER BY nama ASC
      ''',
      [expenseId],
    );
    return [
      for (final r in rows)
        DailyWorkerInput(
          name: r['nama'] as String,
          workDays: r['hari_kerja'] as int,
        ),
    ];
  }

  /// `K9`: a receipt within three days already carries a negative adjustment.
  Future<bool> hasPossibleReceiptDeduction({
    required String plotId,
    required String category,
    required String dateYmd,
  }) async {
    return hasPossibleReceiptDeductionIn(
      _db,
      plotId: plotId,
      category: category,
      dateYmd: dateYmd,
    );
  }

  // ── Spending permission (`UC-22-T8`) ───────────────────────────────────────

  Future<void> setSpendingLimit({
    required String tenancyId,
    required String actorAccountId,
    required int? limitRupiah,
  }) async {
    if (limitRupiah != null && limitRupiah < 0) {
      throw ArgumentError.value(limitRupiah, 'limitRupiah');
    }
    final t = await _db.get('SELECT lahan_id FROM garapan WHERE id = ?', [
      tenancyId,
    ]);
    await _requireOwner(t['lahan_id'] as String, actorAccountId);
    await _db.execute(
      'UPDATE garapan SET batas_belanja_tanpa_izin = ? WHERE id = ?',
      [limitRupiah, tenancyId],
    );
  }

  Future<int?> getSpendingLimit(String tenancyId) async {
    final row = await _db.getOptional(
      'SELECT batas_belanja_tanpa_izin FROM garapan WHERE id = ?',
      [tenancyId],
    );
    return row?['batas_belanja_tanpa_izin'] as int?;
  }

  /// `K8`: stored without `tanggal_bayar`, so no report or balance counts it.
  Future<String> requestSpending({
    required String plotId,
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    required String category,
    required int estimateRupiah,
    required int ownerPortionBp,
    required String photoPath,
    ExpensePayer paidBy = ExpensePayer.worker,
    ExpenseGroup group = ExpenseGroup.operational,
    double? quantity,
    String? unit,
  }) async {
    final cleanCategory = category.trim();
    if (cleanCategory.isEmpty) throw ArgumentError('Jenis biaya wajib diisi');
    if (estimateRupiah <= 0) {
      throw ArgumentError.value(estimateRupiah, 'estimateRupiah');
    }
    if (_clean(photoPath) == null) {
      throw ArgumentError('Foto keadaannya wajib dilampirkan');
    }
    final plot = await _loadPlot(plotId);
    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      // `foto_terima_path` stays free for the goods; the state photo becomes
      // `foto_path` until the receipt photo replaces it on completion.
      await tx.execute(
        '''
        INSERT INTO biaya_kebun (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, jenis, jumlah, porsi_pemilik_bp,
          dibayar_oleh, golongan, foto_path, jumlah_beli, satuan
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          id,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          cleanCategory,
          estimateRupiah,
          ownerPortionBp,
          paidBy.dbValue,
          group.dbValue,
          photoPath.trim(),
          quantity,
          _clean(unit),
        ],
      );
      await _queuePhoto(
        tx,
        table: 'biaya_kebun',
        rowId: id,
        localPath: photoPath,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      await _notify(
        tx,
        accountId: plot['pemilik_akun_id'] as String,
        tenancyId: tenancyId,
        type: 'izin_belanja',
        title: 'Minta izin belanja',
        body:
            '${plot['nama']}: $cleanCategory, perkiraan '
            '${formatRupiah(estimateRupiah)}.',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });
    return id;
  }

  /// Owner allows ([denyReason] null) or refuses a purchase. Permission is not
  /// an approval of the cost itself.
  Future<void> answerSpending({
    required String expenseId,
    required String actorAccountId,
    required String deviceCode,
    String? denyReason,
  }) async {
    final granted = denyReason == null;
    if (!granted && denyReason.trim().isEmpty) {
      throw ArgumentError('Alasan penolakan izin wajib diisi');
    }
    final row = await _loadExpense(expenseId);
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyExpenseException(
        'Hanya pemilik kebun yang dapat menjawab izin belanja.',
      );
    }
    if (row['tanggal_bayar'] != null) {
      throw StateError('Belanja ini sudah dibayar.');
    }
    if (row['izin_pada'] != null || row['ditolak_pada'] != null) {
      throw StateError('Izin belanja ini sudah dijawab.');
    }
    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        'UPDATE biaya_kebun SET ${granted ? 'izin_pada' : 'ditolak_pada'} = ? '
        'WHERE id = ?',
        [now, expenseId],
      );
      await _logChange(
        tx,
        plotId: row['lahan_id'] as String,
        rowId: expenseId,
        column: 'izin',
        oldValue: 'menunggu',
        newValue: granted ? 'diizinkan' : 'tidak_diizinkan',
        reason: denyReason?.trim(),
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      await _notify(
        tx,
        accountId: row['dibuat_oleh'] as String,
        tenancyId: row['garapan_id'] as String?,
        type: 'izin_belanja_dijawab',
        title: granted ? 'Belanja diizinkan' : 'Belanja tidak diizinkan',
        body: granted
            ? '${row['jenis']}: silakan belanja, lalu kirim foto notanya.'
            : '${row['jenis']}: ${denyReason.trim()}',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });
  }

  /// Requester adds the pay date and receipt after buying. A purchase without
  /// permission needs [urgentReason] and is labelled for the owner to decide.
  Future<void> completeSpending({
    required String expenseId,
    required String actorAccountId,
    required String deviceCode,
    required int amountRupiah,
    required String payDateYmd,
    required String receiptPhotoPath,
    String? receiptPhotoSha256,
    double? quantity,
    String? unit,
    String? urgentReason,
  }) async {
    if (amountRupiah <= 0) {
      throw ArgumentError.value(amountRupiah, 'amountRupiah');
    }
    if (_clean(receiptPhotoPath) == null) {
      throw ArgumentError('Foto nota wajib dilampirkan');
    }
    parseYmdUtc(payDateYmd);
    final row = await _loadExpense(expenseId);
    if (row['dibuat_oleh'] != actorAccountId) {
      throw StateError('Belanja dilengkapi oleh yang meminta izin.');
    }
    if (row['tanggal_bayar'] != null) {
      throw StateError('Belanja ini sudah dilengkapi.');
    }
    final permitted = row['izin_pada'] != null;
    final reason = _clean(urgentReason);
    if (!permitted && reason == null) {
      throw ArgumentError('Tulis alasan belanja tanpa izin dulu');
    }
    final plotId = row['lahan_id'] as String;
    final tenancyId = row['garapan_id'] as String?;
    final sha = _clean(receiptPhotoSha256);
    final deducted = await hasPossibleReceiptDeduction(
      plotId: plotId,
      category: row['jenis'] as String,
      dateYmd: payDateYmd,
    );
    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE biaya_kebun
        SET jumlah = ?, tanggal_bayar = ?, foto_path = ?, foto_sha256 = ?,
            jumlah_beli = COALESCE(?, jumlah_beli), satuan = COALESCE(?, satuan)
        WHERE id = ?
        ''',
        [
          amountRupiah,
          payDateYmd,
          receiptPhotoPath.trim(),
          sha,
          quantity,
          _clean(unit),
          expenseId,
        ],
      );
      await _logChange(
        tx,
        plotId: plotId,
        rowId: expenseId,
        column: 'jumlah',
        oldValue: '${row['jumlah']}',
        newValue: '$amountRupiah',
        reason: 'Foto keadaan: ${row['foto_path']}',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      await _queuePhoto(
        tx,
        table: 'biaya_kebun',
        rowId: expenseId,
        localPath: receiptPhotoPath,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      final same = sha == null
          ? const <Map<String, dynamic>>[]
          : await tx.getAll(
              '''
              SELECT id, lahan_id, garapan_id FROM biaya_kebun
              WHERE foto_sha256 = ? AND id != ?
              ''',
              [sha, expenseId],
            );
      final checks = <(String, String, String?, String, String, String?)>[
        for (final s in same)
          (
            s['id'] as String,
            s['lahan_id'] as String,
            s['garapan_id'] as String?,
            'biaya_foto_ganda',
            'Foto nota belanja sama dengan biaya lain.',
            null,
          ),
        if (same.isNotEmpty)
          (
            expenseId,
            plotId,
            tenancyId,
            'biaya_foto_ganda',
            'Foto nota belanja sama dengan biaya lain.',
            null,
          ),
        if (!permitted)
          (
            expenseId,
            plotId,
            tenancyId,
            'biaya_tanpa_izin',
            'Belanja dilakukan tanpa izin dulu.',
            reason,
          ),
      ];
      for (final (id, plot, tenancy, type, message, explanation) in checks) {
        await _insertCheck(
          tx,
          plotId: plot,
          tenancyId: tenancy,
          expenseId: id,
          type: type,
          message: message,
          explanation: explanation,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          nowIso: now,
        );
      }
      if (deducted) {
        await _insertDeductionCheck(
          tx,
          plotId: plotId,
          tenancyId: tenancyId,
          expenseId: expenseId,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          nowIso: now,
        );
      }
      await _notify(
        tx,
        accountId: row['pemilik_akun_id'] as String,
        tenancyId: tenancyId,
        type: 'biaya_menunggu',
        title: 'Biaya menunggu persetujuan',
        body:
            '${row['plot_nama']}: ${row['jenis']} '
            '${formatRupiah(amountRupiah)}.',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });
  }

  // ── Goods receipt (`UC-22-T8`, `K10`) ──────────────────────────────────────

  /// Records what actually arrived. Stock then uses [arrivedQuantity], and a
  /// shortage or a different brand becomes a question for the owner.
  Future<void> confirmGoodsArrived({
    required String expenseId,
    required String actorAccountId,
    required String deviceCode,
    required String photoPath,
    double? arrivedQuantity,
    String? mismatchNote,
  }) async {
    if (_clean(photoPath) == null) {
      throw ArgumentError('Foto barang yang datang wajib dilampirkan');
    }
    if (arrivedQuantity != null && arrivedQuantity < 0) {
      throw ArgumentError.value(arrivedQuantity, 'arrivedQuantity');
    }
    final row = await _loadExpense(expenseId);
    if (row['tanggal_bayar'] == null) {
      throw StateError('Belanja ini belum dibayar.');
    }
    if (row['diterima_barang_pada'] != null) {
      throw StateError('Barang ini sudah dicatat datang.');
    }
    final bought = (row['jumlah_beli'] as num?)?.toDouble();
    final arrived = arrivedQuantity ?? bought;
    final note = _clean(mismatchNote);
    final unit = (row['satuan'] as String?) ?? '';
    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE biaya_kebun
        SET foto_terima_path = ?, diterima_barang_pada = ?, jumlah_beli = ?
        WHERE id = ?
        ''',
        [photoPath.trim(), now, arrived, expenseId],
      );
      await _queuePhoto(
        tx,
        table: 'biaya_kebun',
        rowId: expenseId,
        localPath: photoPath,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      if (arrived == bought && note == null) return;
      final message = [
        if (arrived != bought)
          '${row['jenis']}: dibeli ${_qty(bought)} $unit, '
              'yang datang ${_qty(arrived)} $unit.',
        ?note,
      ].join(' ');
      await _logChange(
        tx,
        plotId: row['lahan_id'] as String,
        rowId: expenseId,
        column: 'jumlah_beli',
        oldValue: _qty(bought),
        newValue: _qty(arrived),
        reason: note,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      await _insertCheck(
        tx,
        plotId: row['lahan_id'] as String,
        tenancyId: row['garapan_id'] as String?,
        expenseId: expenseId,
        type: 'barang_tidak_sesuai',
        message: message,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      await _notify(
        tx,
        accountId: row['pemilik_akun_id'] as String,
        tenancyId: row['garapan_id'] as String?,
        type: 'barang_tidak_sesuai',
        title: 'Barang yang datang tidak sesuai',
        body: message,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });
  }

  // ── Tools (`UC-22-T9`) ─────────────────────────────────────────────────────

  /// Lists a tool. [replacesId] points to the broken or lost one it replaces,
  /// and [expenseId] to the purchase.
  Future<String> addTool({
    required String plotId,
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    required String name,
    String? photoPath,
    String? replacesId,
    String? expenseId,
  }) async {
    final clean = name.trim();
    if (clean.isEmpty) throw ArgumentError('Nama alat wajib diisi');
    await _requireOwner(plotId, actorAccountId);
    if (replacesId != null) {
      final old = await _db.getOptional(
        'SELECT lahan_id, keadaan FROM barang_kebun WHERE id = ?',
        [replacesId],
      );
      if (old == null || old['lahan_id'] != plotId) {
        throw StateError('Alat lama tidak ditemukan di kebun ini.');
      }
      if (ToolCondition.fromDbValue(old['keadaan'] as String?) ==
          ToolCondition.present) {
        throw StateError('Alat lama masih tercatat ada.');
      }
    }
    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO barang_kebun (
          id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
          nama, foto_path, keadaan, pengganti_dari_id, biaya_kebun_id
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'ada', ?, ?)
        ''',
        [
          id,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          clean,
          _clean(photoPath),
          replacesId,
          expenseId,
        ],
      );
      await _queuePhoto(
        tx,
        table: 'barang_kebun',
        rowId: id,
        localPath: photoPath,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });
    return id;
  }

  /// Six-monthly check, or a report that a tool broke or disappeared. A photo
  /// is required unless the tool is lost.
  Future<void> checkTool({
    required String toolId,
    required String actorAccountId,
    required String deviceCode,
    required ToolCondition condition,
    String? photoPath,
    String? note,
  }) async {
    final photo = _clean(photoPath);
    if (photo == null && condition != ToolCondition.lost) {
      throw ArgumentError('Foto alat wajib dilampirkan');
    }
    final row = await _db.getOptional(
      '''
      SELECT b.*, l.pemilik_akun_id, l.nama AS plot_nama
      FROM barang_kebun b JOIN lahan l ON l.id = b.lahan_id
      WHERE b.id = ?
      ''',
      [toolId],
    );
    if (row == null) throw StateError('Alat tidak ditemukan: $toolId');
    final before = ToolCondition.fromDbValue(row['keadaan'] as String?);
    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE barang_kebun
        SET keadaan = ?, terakhir_dicek = ?, foto_path = COALESCE(?, foto_path)
        WHERE id = ?
        ''',
        [condition.dbValue, now, photo, toolId],
      );
      await _queuePhoto(
        tx,
        table: 'barang_kebun',
        rowId: toolId,
        localPath: photo,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      if (condition == before) return;
      await _logChange(
        tx,
        table: 'barang_kebun',
        plotId: row['lahan_id'] as String,
        rowId: toolId,
        column: 'keadaan',
        oldValue: before.dbValue,
        newValue: condition.dbValue,
        reason: _clean(note),
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      if (row['pemilik_akun_id'] == actorAccountId) return;
      await _notify(
        tx,
        accountId: row['pemilik_akun_id'] as String,
        tenancyId: row['garapan_id'] as String?,
        type: 'keadaan_alat',
        title: 'Keadaan alat berubah',
        body:
            '${row['plot_nama']}: ${row['nama']} sekarang '
            '${condition.dbValue}.',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });
  }

  Future<List<PlotTool>> listTools(String tenancyId) async {
    final rows = await _db.getAll(
      'SELECT * FROM barang_kebun WHERE garapan_id = ? '
      'ORDER BY dibuat_pada ASC, id ASC',
      [tenancyId],
    );
    return [
      for (final r in rows)
        PlotTool(
          id: r['id'] as String,
          plotId: r['lahan_id'] as String,
          tenancyId: r['garapan_id'] as String,
          name: r['nama'] as String,
          photoPath: r['foto_path'] as String?,
          condition: ToolCondition.fromDbValue(r['keadaan'] as String?),
          lastCheckedAt: r['terakhir_dicek'] as String?,
          replacesId: r['pengganti_dari_id'] as String?,
          expenseId: r['biaya_kebun_id'] as String?,
          returnedAt: r['kembali_pada'] as String?,
          createdAt: r['dibuat_pada'] as String,
        ),
    ];
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static String? _clean(String? raw) {
    final v = raw?.trim() ?? '';
    return v.isEmpty ? null : v;
  }

  static String _qty(double? v) => v == null
      ? '-'
      : v == v.roundToDouble()
      ? v.round().toString()
      : v.toString().replaceAll('.', ',');

  Future<Map<String, dynamic>> _loadPlot(String plotId) async {
    final row = await _db.getOptional(
      'SELECT pemilik_akun_id, nama, luas_m2 FROM lahan WHERE id = ?',
      [plotId],
    );
    if (row == null) throw StateError('Lahan tidak ditemukan: $plotId');
    return row;
  }

  Future<void> _requireOwner(String plotId, String actorAccountId) async {
    final plot = await _loadPlot(plotId);
    if (plot['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyExpenseException(
        'Hanya pemilik kebun yang dapat mengubah ini.',
      );
    }
  }

  Future<Map<String, dynamic>> _loadExpense(String expenseId) async {
    final row = await _db.getOptional(
      '''
      SELECT b.*, l.pemilik_akun_id, l.nama AS plot_nama
      FROM biaya_kebun b JOIN lahan l ON l.id = b.lahan_id
      WHERE b.id = ?
      ''',
      [expenseId],
    );
    if (row == null) {
      throw StateError('Biaya kebun tidak ditemukan: $expenseId');
    }
    return row;
  }

  Future<void> _writeLedger(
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
    if (split.ledgerEntryType == null) return;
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
      // Same tag as `ExpenseRepository`, so a cancellation finds this row.
      note: '$category [biaya:$expenseId]',
    );
  }

  Future<void> _insertDeductionCheck(
    SqliteWriteContext tx, {
    required String plotId,
    required String? tenancyId,
    required String expenseId,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) => _insertCheck(
    tx,
    plotId: plotId,
    tenancyId: tenancyId,
    expenseId: expenseId,
    type: 'biaya_sudah_dipotong',
    message: 'Ongkos ini sudah dipotong di nota?',
    actorAccountId: actorAccountId,
    deviceCode: deviceCode,
    nowIso: nowIso,
  );

  /// `pemeriksaan.garapan_id` is required, so a cost without a tenancy uses the
  /// running one. Without any tenancy there is nobody to ask.
  Future<void> _insertCheck(
    SqliteWriteContext tx, {
    required String plotId,
    required String? tenancyId,
    required String expenseId,
    required String type,
    required String message,
    String? explanation,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) async {
    var tenancy = tenancyId;
    if (tenancy == null) {
      final active = await tx.getOptional(
        "SELECT id FROM garapan WHERE lahan_id = ? AND status = 'aktif' "
        'ORDER BY mulai DESC LIMIT 1',
        [plotId],
      );
      tenancy = active?['id'] as String?;
    }
    if (tenancy == null) return;
    await tx.execute(
      '''
      INSERT INTO pemeriksaan (
        id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
        biaya_kebun_id, jenis, pesan, dijelaskan_pada, penjelasan
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        _idGenerator.nextId(),
        nowIso,
        actorAccountId,
        deviceCode,
        plotId,
        tenancy,
        expenseId,
        type,
        message,
        explanation == null ? null : nowIso,
        explanation,
      ],
    );
  }

  Future<void> _logChange(
    SqliteWriteContext tx, {
    String table = 'biaya_kebun',
    required String plotId,
    required String rowId,
    required String column,
    required String oldValue,
    required String newValue,
    required String? reason,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) => tx.execute(
    '''
    INSERT INTO riwayat_perubahan (
      id, dibuat_pada, dibuat_oleh, kode_hp,
      lahan_id, tabel, baris_id, kolom, nilai_lama, nilai_baru, alasan
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ''',
    [
      _idGenerator.nextId(),
      nowIso,
      actorAccountId,
      deviceCode,
      plotId,
      table,
      rowId,
      column,
      oldValue,
      newValue,
      reason,
    ],
  );

  Future<void> _notify(
    SqliteWriteContext tx, {
    required String accountId,
    required String? tenancyId,
    required String type,
    required String title,
    required String body,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) => tx.execute(
    '''
    INSERT INTO pemberitahuan (
      id, dibuat_pada, dibuat_oleh, kode_hp, akun_id, jenis, judul, isi, rute
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ''',
    [
      _idGenerator.nextId(),
      nowIso,
      actorAccountId,
      deviceCode,
      accountId,
      type,
      title,
      body,
      tenancyId == null
          ? '/garden/expenses'
          : '/garden/expenses?tenancyId=$tenancyId',
    ],
  );

  Future<void> _queuePhoto(
    SqliteWriteContext tx, {
    required String table,
    required String rowId,
    required String? localPath,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) async {
    final path = _clean(localPath);
    if (path == null) return;
    final queueId = _idGenerator.nextId();
    await tx.execute(
      '''
      INSERT INTO antrean_foto (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        tabel, baris_id, path_hp, path_server, percobaan
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0)
      ''',
      [
        queueId,
        nowIso,
        actorAccountId,
        deviceCode,
        table,
        rowId,
        path,
        '$table/$queueId.jpg',
      ],
    );
  }
}

final expenseControlsRepositoryProvider = Provider<ExpenseControlsRepository>((
  ref,
) {
  return ExpenseControlsRepository(
    db: ref.watch(databaseProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
  );
});
