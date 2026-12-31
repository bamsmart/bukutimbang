import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/notifications/local_reminder_scheduler.dart';
import 'package:bukutimbang/core/photo/photo_queue.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_code.dart';
import 'package:bukutimbang/features/plots/domain/plot_lifecycle.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/settlement/domain/settlement_calculator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Offline-first repository for `UC-24`: tenancy termination, stop requests,
/// 14-day unilateral stop, `penyelesaian`, `barang_kebun`, post-stop sales of
/// pre-stop harvests, temporary replacement workers, and plot status changes.
class SettlementRepository {
  final PowerSyncDatabase _db;
  final IdGenerator _idGenerator;
  final Clock _clock;
  final CashLedger _ledger;
  final LocalReminderScheduler _reminderScheduler;

  const SettlementRepository({
    required PowerSyncDatabase db,
    required IdGenerator idGenerator,
    required Clock clock,
    required LocalReminderScheduler reminderScheduler,
    CashLedger ledger = const CashLedger(),
  }) : _db = db,
       _idGenerator = idGenerator,
       _clock = clock,
       _reminderScheduler = reminderScheduler,
       _ledger = ledger;

  /// Owner initiates stopping a tenancy (`diberhentikan`, `mengundurkan_diri`,
  /// `meninggal`) (`UC-24`):
  /// - Transitions `garapan.status` from `aktif` -> `penyelesaian`.
  /// - Stamps `berhenti` and `cara_berhenti`.
  /// - Deactivates ONLY this tenancy's `kode_lahan` (`aktif = 0`, `K3`) —
  ///   leaving other tenancies/plots of the same worker completely intact (`K4`).
  /// - Auto-closes any open `kasbon` requests (`status = 'diajukan'`).
  /// - Creates initial `penyelesaian` row using **R14** from `buku_kas`.
  /// - Sends neutral "kode kebun berganti" notification (without reason!) to
  ///   any collector who previously scanned this tenancy's code.
  Future<SettlementRecord> initiateOwnerStopTenancy({
    required String tenancyId,
    required String stopDateYmd,
    required TenancyStopReason reasonType,
    String? note,
    required String actorAccountId,
    required String deviceCode,
    int? loanDeductionOverrideRupiah,
  }) async {
    parseYmdUtc(stopDateYmd);
    final row = await _loadTenancyWithPlot(tenancyId);
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw StateError('Hanya pemilik kebun yang dapat menghentikan garapan.');
    }

    final currentStatus = TenancyStatus.fromDbValue(row['status'] as String);
    assertValidTenancyStatusTransition(
      from: currentStatus,
      to: TenancyStatus.settling,
    );

    final now = _clock.nowIsoUtc();
    final plotId = row['lahan_id'] as String;
    late SettlementRecord settlement;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE garapan
        SET status = ?, berhenti = ?, cara_berhenti = ?
        WHERE id = ?
        ''',
        [TenancyStatus.settling.dbValue, stopDateYmd, reasonType.dbValue, tenancyId],
      );

      await _deactivateTenancyCodesAndCloseCashAdvances(
        tx,
        plotId: plotId,
        tenancyId: tenancyId,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );

      settlement = await _upsertSettlementTx(
        tx,
        plotId: plotId,
        tenancyId: tenancyId,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
        loanDeductionOverride: loanDeductionOverrideRupiah,
      );
    });

    return settlement;
  }

  /// Worker (or owner) submits `"Ajukan berhenti"` (`UC-24-T7`).
  /// Stamps `diajukan_berhenti_pada` and `berhenti`, notifies the other party,
  /// and keeps tenancy `aktif` until answered or 14 days pass (`K6`).
  Future<void> requestStopTenancy({
    required String tenancyId,
    required String proposedStopDateYmd,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    parseYmdUtc(proposedStopDateYmd);
    final row = await _loadTenancyWithPlot(tenancyId);
    final currentStatus = TenancyStatus.fromDbValue(row['status'] as String);
    if (currentStatus != TenancyStatus.active) {
      throw StateError('Pengajuan berhenti hanya untuk garapan aktif.');
    }

    final now = _clock.nowIsoUtc();
    final ownerId = row['pemilik_akun_id'] as String;
    final workerId = row['penggarap_akun_id'] as String?;
    final recipientId = actorAccountId == ownerId ? workerId : ownerId;
    final plotName = row['nama_lahan'] as String;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE garapan
        SET diajukan_berhenti_pada = ?, berhenti = ?
        WHERE id = ?
        ''',
        [now, proposedStopDateYmd, tenancyId],
      );

      if (recipientId != null) {
        await tx.execute(
          '''
          INSERT INTO pemberitahuan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            akun_id, jenis, judul, isi, rute, dibaca_pada
          ) VALUES (?, ?, ?, ?, ?, 'berhenti', ?, ?, ?, NULL)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            recipientId,
            'Pengajuan berhenti garapan',
            'Ada pengajuan berhenti untuk $plotName mulai $proposedStopDateYmd.',
            '/settlement/$tenancyId',
          ],
        );
      }
    });
  }

  /// Cancels a pending `"Ajukan berhenti"` request before 14 days elapse (`UC-24-T7`).
  Future<void> cancelStopRequest({
    required String tenancyId,
    required String actorAccountId,
  }) async {
    final row = await _loadTenancyWithPlot(tenancyId);
    final currentStatus = TenancyStatus.fromDbValue(row['status'] as String);
    if (currentStatus != TenancyStatus.active ||
        row['diajukan_berhenti_pada'] == null) {
      throw StateError('Tidak ada pengajuan berhenti yang aktif.');
    }
    await _db.execute(
      '''
      UPDATE garapan
      SET diajukan_berhenti_pada = NULL, berhenti = NULL
      WHERE id = ?
      ''',
      [tenancyId],
    );
  }

  /// Unilaterally stops a tenancy after 14 days of no answer (`UC-24-T7`, `K6`).
  ///
  /// Tenancy becomes `belum_sepakat` (no longer active, code deactivated),
  /// while financial numbers stay unresolved (`belum_sepakat`) until agreed!
  Future<SettlementRecord> finalizeUnansweredStopAfter14Days({
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    String? todayYmd,
  }) async {
    final row = await _loadTenancyWithPlot(tenancyId);
    final reqIso = row['diajukan_berhenti_pada'] as String?;
    if (reqIso == null || reqIso.isEmpty) {
      throw StateError('Belum ada pengajuan berhenti.');
    }
    final today = todayYmd ?? formatYmdUtc(_clock.localToday());
    final progress = evaluateStopRequestProgress(
      requestedAtDateYmd: reqIso.substring(0, 10),
      todayYmd: today,
    );
    if (!progress.canUnilaterallyStop) {
      throw StateError(
        'Belum genap 14 hari sejak pengajuan berhenti (${progress.daysWaiting} hari).',
      );
    }

    final currentStatus = TenancyStatus.fromDbValue(row['status'] as String);
    assertValidTenancyStatusTransition(
      from: currentStatus,
      to: TenancyStatus.disputed,
    );

    final now = _clock.nowIsoUtc();
    final plotId = row['lahan_id'] as String;
    final stopDate = (row['berhenti'] as String?) ?? today;
    late SettlementRecord settlement;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE garapan
        SET status = ?, berhenti = ?, cara_berhenti = ?
        WHERE id = ?
        ''',
        [
          TenancyStatus.disputed.dbValue,
          stopDate,
          TenancyStopReason.resigned.dbValue,
          tenancyId,
        ],
      );

      await _deactivateTenancyCodesAndCloseCashAdvances(
        tx,
        plotId: plotId,
        tenancyId: tenancyId,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );

      settlement = await _upsertSettlementTx(
        tx,
        plotId: plotId,
        tenancyId: tenancyId,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });

    return settlement;
  }

  /// Adds an equipment / plot item to track return (`barang_kebun`, `UC-24-T3`).
  Future<PlotItemRecord> addPlotItem({
    required String plotId,
    required String tenancyId,
    required String itemName,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final clean = itemName.trim();
    if (clean.isEmpty) throw ArgumentError('Nama barang kebun wajib diisi');
    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    await _db.execute(
      '''
      INSERT INTO barang_kebun (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, garapan_id, nama, keadaan, kembali_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, 'ada', NULL)
      ''',
      [id, now, actorAccountId, deviceCode, plotId, tenancyId, clean],
    );
    return PlotItemRecord(
      id: id,
      plotId: plotId,
      tenancyId: tenancyId,
      name: clean,
      returnedAt: null,
      createdAt: now,
    );
  }

  Future<void> markPlotItemReturned(String itemId) {
    return _db.execute(
      'UPDATE barang_kebun SET kembali_pada = ? WHERE id = ?',
      [_clock.nowIsoUtc(), itemId],
    );
  }

  Future<List<PlotItemRecord>> listPlotItems(String tenancyId) async {
    final rows = await _db.getAll(
      'SELECT * FROM barang_kebun WHERE garapan_id = ? ORDER BY dibuat_pada ASC',
      [tenancyId],
    );
    return rows
        .map(
          (r) => PlotItemRecord(
            id: r['id'] as String,
            plotId: r['lahan_id'] as String,
            tenancyId: r['garapan_id'] as String,
            name: r['nama'] as String,
            returnedAt: r['kembali_pada'] as String?,
            createdAt: r['dibuat_pada'] as String,
          ),
        )
        .toList(growable: false);
  }

  /// Loads or refreshes the R14 settlement record for [tenancyId].
  Future<SettlementRecord?> getSettlement(String tenancyId) async {
    final row = await _db.getOptional(
      'SELECT * FROM penyelesaian WHERE garapan_id = ?',
      [tenancyId],
    );
    return row == null ? null : _mapSettlement(row);
  }

  Future<TenancyStatus?> getTenancyStatus(String tenancyId) async {
    final row = await _db.getOptional(
      'SELECT status FROM garapan WHERE id = ?',
      [tenancyId],
    );
    return row == null
        ? null
        : TenancyStatus.fromDbValue(row['status'] as String);
  }

  /// Whether the worker side can only agree on paper: no account, or deceased
  /// (`UC-24-T8`). The owner then records that side with a photo.
  Future<bool> workerAgreesOnPaper(String tenancyId) async {
    final row = await _db.getOptional(
      'SELECT penggarap_akun_id, cara_berhenti FROM garapan WHERE id = ?',
      [tenancyId],
    );
    if (row == null) return false;
    return row['penggarap_akun_id'] == null ||
        row['cara_berhenti'] == TenancyStopReason.deceased.dbValue;
  }

  /// Recomputes an open settlement from `buku_kas`, because an old harvest can
  /// still be sold after the settlement was opened (`UC-24`, K5). Approvals
  /// given to the previous numbers are cleared. Only the owner may write the
  /// amounts, so the worker sees the new numbers once the owner opens it.
  Future<SettlementRecord?> refreshOpenSettlement({
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final current = await getSettlement(tenancyId);
    if (current == null || current.isApprovedByBoth) return current;
    final bal = await _loadLedgerBalances(_db, tenancyId);
    if (bal.share == current.remainingShareRupiah &&
        bal.reimbursement == current.reimbursementRupiah &&
        bal.loan == current.totalLoanRupiah) {
      return current;
    }
    // A full deduction stays full; an agreed smaller one is kept.
    final deduction = current.loanDeductionRupiah == current.totalLoanRupiah
        ? bal.loan
        : current.loanDeductionRupiah.clamp(0, bal.loan);
    await _db.writeTransaction((tx) async {
      await _upsertSettlementTx(
        tx,
        plotId: current.plotId,
        tenancyId: tenancyId,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: _clock.nowIsoUtc(),
        loanDeductionOverride: deduction,
      );
      await tx.execute(
        '''
        UPDATE penyelesaian
        SET disetujui_pemilik_pada = NULL, disetujui_penggarap_pada = NULL
        WHERE id = ?
        ''',
        [current.id],
      );
    });
    return getSettlement(tenancyId);
  }

  /// Updates the agreed loan deduction on an open settlement and recomputes R14.
  Future<SettlementRecord> updateLoanDeduction({
    required String tenancyId,
    required int loanDeductionRupiah,
  }) async {
    final current = await getSettlement(tenancyId);
    if (current == null) {
      throw StateError('Data penyelesaian tidak ditemukan: $tenancyId');
    }
    if (current.isApprovedByBoth) {
      throw StateError('Penyelesaian sudah disetujui kedua pihak.');
    }
    if (loanDeductionRupiah > current.totalLoanRupiah) {
      throw ArgumentError('Potongan melebihi sisa pinjaman');
    }
    final calc = calculateFinalSettlementR14(
      remainingShareRupiah: current.remainingShareRupiah,
      reimbursementRupiah: current.reimbursementRupiah,
      loanDeductionRupiah: loanDeductionRupiah,
    );
    await _db.execute(
      '''
      UPDATE penyelesaian
      SET potong_pinjaman = ?, dibayar_pemilik = ?,
          disetujui_pemilik_pada = NULL, disetujui_penggarap_pada = NULL
      WHERE id = ?
      ''',
      [calc.loanDeductionRupiah, calc.ownerPaysRupiah, current.id],
    );
    return (await getSettlement(tenancyId))!;
  }

  /// Approves a settlement as owner or worker (`UC-24-T3`, `T8`).
  ///
  /// - Tenancy ONLY transitions to `selesai` once BOTH owner and worker have
  ///   approved (`UC-24-T3`).
  /// - Supports paper approval (`AgreementMethod.paper`) with representative
  ///   name + photo for accounts without phone / deceased (`UC-24-T8`).
  Future<({SettlementRecord settlement, TenancyStatus tenancyStatus})>
  approveSettlement({
    required String tenancyId,
    required bool asOwner,
    AgreementMethod method = AgreementMethod.app,
    String? representativeName,
    String? approvalPhotoPath,
    String? actorAccountId,
    String? deviceCode,
  }) async {
    if (method == AgreementMethod.paper) {
      if (representativeName == null || representativeName.trim().isEmpty) {
        throw ArgumentError('Nama wakil wajib diisi untuk persetujuan kertas');
      }
      if (approvalPhotoPath == null || approvalPhotoPath.trim().isEmpty) {
        throw ArgumentError(
          'Foto persetujuan kertas wajib dilampirkan',
        );
      }
    }

    final existing = await getSettlement(tenancyId);
    if (existing == null) {
      throw StateError('Data penyelesaian tidak ditemukan: $tenancyId');
    }
    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      if (asOwner) {
        await tx.execute(
          '''
          UPDATE penyelesaian
          SET disetujui_pemilik_pada = ?,
              cara_setuju_pemilik = ?,
              wakil_penyetuju = COALESCE(?, wakil_penyetuju),
              foto_persetujuan_path = COALESCE(?, foto_persetujuan_path)
          WHERE id = ?
          ''',
          [
            now,
            method.dbValue,
            representativeName?.trim(),
            approvalPhotoPath?.trim(),
            existing.id,
          ],
        );
      } else {
        await tx.execute(
          '''
          UPDATE penyelesaian
          SET disetujui_penggarap_pada = ?,
              cara_setuju_penggarap = ?,
              wakil_penyetuju = COALESCE(?, wakil_penyetuju),
              foto_persetujuan_path = COALESCE(?, foto_persetujuan_path)
          WHERE id = ?
          ''',
          [
            now,
            method.dbValue,
            representativeName?.trim(),
            approvalPhotoPath?.trim(),
            existing.id,
          ],
        );
      }

      final updatedRow = await tx.get(
        'SELECT * FROM penyelesaian WHERE id = ?',
        [existing.id],
      );
      final cleanPhoto = approvalPhotoPath?.trim() ?? '';
      if (cleanPhoto.isNotEmpty) {
        await queueRecordPhoto(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId ?? updatedRow['dibuat_oleh'] as String,
          deviceCode: deviceCode ?? updatedRow['kode_hp'] as String,
          table: 'penyelesaian',
          rowId: existing.id,
          localPath: cleanPhoto,
        );
      }
      final updated = _mapSettlement(updatedRow);
      if (updated.isApprovedByBoth) {
        await tx.execute(
          'UPDATE garapan SET status = ? WHERE id = ?',
          [TenancyStatus.finished.dbValue, tenancyId],
        );
      }
    });

    final finalSettlement = (await getSettlement(tenancyId))!;
    final gRow = await _db.get(
      'SELECT status FROM garapan WHERE id = ?',
      [tenancyId],
    );
    return (
      settlement: finalSettlement,
      tenancyStatus: TenancyStatus.fromDbValue(gRow['status'] as String),
    );
  }

  /// Records a disagreement (`belum_sepakat`) preserving BOTH parties'
  /// objections without deciding who is right (`UC-24`).
  Future<SettlementRecord> recordDisputeObjection({
    required String tenancyId,
    required String partyLabel,
    required String objection,
  }) async {
    final clean = objection.trim();
    if (clean.isEmpty) throw ArgumentError('Keberatan wajib diisi');
    final existing = await getSettlement(tenancyId);
    if (existing == null) {
      throw StateError('Data penyelesaian tidak ditemukan: $tenancyId');
    }
    final merged = [
      if (existing.objectionNote != null && existing.objectionNote!.isNotEmpty)
        existing.objectionNote!,
      '$partyLabel: $clean',
    ].join('\n');

    await _db.writeTransaction((tx) async {
      await tx.execute(
        'UPDATE penyelesaian SET keberatan = ? WHERE id = ?',
        [merged, existing.id],
      );
      await tx.execute(
        'UPDATE garapan SET status = ? WHERE id = ?',
        [TenancyStatus.disputed.dbValue, tenancyId],
      );
    });
    return (await getSettlement(tenancyId))!;
  }

  /// Records a post-stop sale of a pre-stop harvest (`UC-24-T8`, `K5`).
  ///
  /// - Rejects if harvest occurred AFTER `garapan.berhenti`.
  /// - Uses the historical `aturan_bagi` active on `panen.waktu` (NOT any new
  ///   worker's share rule!).
  /// - Links `nota_lahan` + `panen_nota` atomically.
  Future<({String plotReceiptId, int ownerShareRupiah, int workerShareRupiah})>
  recordPostStopSaleOfOldHarvest({
    required String harvestId,
    required String saleDateYmd,
    required String collectorName,
    required int nettoGram,
    required int pricePerKg,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    parseYmdUtc(saleDateYmd);
    if (nettoGram <= 0 || pricePerKg <= 0) {
      throw ArgumentError('Berat dan harga harus lebih dari nol');
    }
    final hRow = await _db.getOptional(
      '''
      SELECT p.*, g.status AS g_status, g.berhenti AS g_berhenti
      FROM panen p
      JOIN garapan g ON g.id = p.garapan_id
      WHERE p.id = ?
      ''',
      [harvestId],
    );
    if (hRow == null) {
      throw StateError('Catatan panen tidak ditemukan: $harvestId');
    }

    final harvestDateYmd = (hRow['waktu'] as String).substring(0, 10);
    final stopDateYmd = hRow['g_berhenti'] as String?;
    final tenancyStatus = TenancyStatus.fromDbValue(hRow['g_status'] as String);

    if (!canRecordPostStopSaleForHarvest(
      tenancyStatus: tenancyStatus,
      stopDateYmd: stopDateYmd,
      harvestDateYmd: harvestDateYmd,
    )) {
      throw StateError(
        'Penjualan hanya diterima untuk panen sebelum tanggal berhenti.',
      );
    }

    final plotId = hRow['lahan_id'] as String;
    final tenancyId = hRow['garapan_id'] as String;

    // Resolve historical share rule effective on harvestDateYmd
    final ruleRows = await _db.getAll(
      'SELECT * FROM aturan_bagi WHERE garapan_id = ?',
      [tenancyId],
    );
    final rules = ruleRows
        .map(
          (r) => ShareRule(
            id: r['id'] as String,
            plotId: r['lahan_id'] as String,
            tenancyId: r['garapan_id'] as String,
            ownerShareBp: r['bagian_pemilik_bp'] as int,
            effectiveFromYmd: r['berlaku_dari'] as String,
            ownerApprovedAt: r['disetujui_pemilik_pada'] as String?,
            workerApprovedAt: r['disetujui_penggarap_pada'] as String?,
            workerAgreementMethod: AgreementMethod.fromDbValue(
              r['cara_setuju_penggarap'] as String?,
            ),
            agreementPhotoPath: r['foto_persetujuan_path'] as String?,
            createdAt: r['dibuat_pada'] as String,
          ),
        )
        .toList();
    final activeRule = selectActiveShareRule(
      rules,
      targetDateYmd: harvestDateYmd,
    );
    if (activeRule == null) {
      throw StateError('Aturan bagi hasil pada tanggal panen tidak ditemukan.');
    }

    final valueRupiah = (nettoGram * pricePerKg + 500) ~/ 1000;
    final split = calculateShareSplit(
      valueRupiah: valueRupiah,
      ownerShareBp: activeRule.ownerShareBp,
    );
    final plotReceiptId = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, nota_id, nota_luar_id, tanggal,
          nama_pengepul, bruto_gram, potongan_gram, netto_gram,
          kg_perkiraan, harga_per_kg, penyesuaian, keterangan_penyesuaian,
          nilai, bagian_pemilik, bagian_penggarap, label_sumber,
          pihak_sama, dihubungkan_susulan, ganda_dari_id,
          uang_diterima_pada, alasan_mutu, foto_path,
          ditolak_penggarap_pada, dibatalkan_pada
        ) VALUES (
          ?, ?, ?, ?,
          ?, ?, NULL, NULL, ?,
          ?, ?, 0, ?,
          0, ?, 0, NULL,
          ?, ?, ?, 'dicatat_sendiri',
          0, 0, NULL,
          NULL, NULL, NULL,
          NULL, NULL
        )
        ''',
        [
          plotReceiptId,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          saleDateYmd,
          collectorName.trim(),
          nettoGram,
          nettoGram,
          pricePerKg,
          valueRupiah,
          split.ownerShareRupiah,
          split.workerShareRupiah,
        ],
      );

      await tx.execute(
        '''
        INSERT INTO panen_nota (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, panen_id, nota_lahan_id, gram
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          plotId,
          harvestId,
          plotReceiptId,
          nettoGram,
        ],
      );

      // Same rule as a normal sale: a harvest sold in part stays open.
      final sold = await tx.get(
        'SELECT COALESCE(SUM(gram), 0) AS total FROM panen_nota WHERE panen_id = ?',
        [harvestId],
      );
      final fieldGram = hRow['berat_kebun_gram'] as int?;
      if (fieldGram == null || (sold['total'] as int) >= fieldGram) {
        await tx.execute(
          "UPDATE panen SET keadaan = 'terjual' WHERE id = ?",
          [harvestId],
        );
      }

      if (split.ownerShareRupiah > 0) {
        await _ledger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.workerOwner,
          type: LedgerEntryType.ownerShare,
          amount: split.ownerShareRupiah,
          source: LedgerSource.nonCash,
          plotId: plotId,
          tenancyId: tenancyId,
          plotReceiptId: plotReceiptId,
          note: 'Penjualan panen lama (${collectorName.trim()})',
        );
      }
    });

    return (
      plotReceiptId: plotReceiptId,
      ownerShareRupiah: split.ownerShareRupiah,
      workerShareRupiah: split.workerShareRupiah,
    );
  }

  /// Creates a temporary replacement tenancy (`penggarap pengganti`) with an
  /// explicit end date while keeping the original tenancy intact (`UC-24-T5`).
  Future<({String tenancyId, String plotCode})> createTemporaryReplacement({
    required String plotId,
    required String replacementWorkerName,
    String? replacementWorkerAccountId,
    required int ownerShareBp,
    required String startDateYmd,
    required String endDateYmd,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    parseYmdUtc(startDateYmd);
    parseYmdUtc(endDateYmd);
    if (endDateYmd.compareTo(startDateYmd) < 0) {
      throw ArgumentError('Tanggal berakhir pengganti harus >= tanggal mulai');
    }

    final plotRow = await _db.getOptional(
      'SELECT pemilik_akun_id, luas_m2 FROM lahan WHERE id = ?',
      [plotId],
    );
    if (plotRow == null || plotRow['pemilik_akun_id'] != actorAccountId) {
      throw StateError('Hanya pemilik kebun yang dapat menambah pengganti.');
    }

    final tenancyId = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final code = generatePlotCode();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO garapan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, penggarap_akun_id, nama_penggarap, luas_m2,
          cara_upah, cara_bayar, batas_kasbon, mulai,
          diajukan_berhenti_pada, berhenti, status, cara_berhenti
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'bagi_hasil', 'lewat_penggarap', NULL, ?, NULL, ?, 'aktif', 'pengganti_sementara')
        ''',
        [
          tenancyId,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          replacementWorkerAccountId,
          replacementWorkerName.trim(),
          plotRow['luas_m2'] as int,
          startDateYmd,
          endDateYmd,
        ],
      );

      await tx.execute(
        '''
        INSERT INTO aturan_bagi (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, bagian_pemilik_bp, berlaku_dari,
          disetujui_pemilik_pada, disetujui_penggarap_pada,
          cara_setuju_penggarap, foto_persetujuan_path
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'aplikasi', NULL)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          ownerShareBp,
          startDateYmd,
          now,
          now,
        ],
      );

      await tx.execute(
        '''
        INSERT INTO kode_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, kode, aktif, dimatikan_pada
        ) VALUES (?, ?, ?, ?, ?, ?, ?, 1, NULL)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          code,
        ],
      );
    });

    return (tenancyId: tenancyId, plotCode: code);
  }

  /// Automatically expires temporary replacement tenancies whose `berhenti`
  /// end date has passed and deactivates their `kode_lahan` (`UC-24-T5`).
  Future<List<String>> expireTemporaryReplacements({String? todayYmd}) async {
    final today = todayYmd ?? formatYmdUtc(_clock.localToday());
    final rows = await _db.getAll(
      '''
      SELECT id, berhenti FROM garapan
      WHERE status = 'aktif'
        AND cara_berhenti = 'pengganti_sementara'
        AND berhenti IS NOT NULL
      ''',
    );
    final expired = <String>[];
    final now = _clock.nowIsoUtc();
    for (final r in rows) {
      final endDate = r['berhenti'] as String;
      if (isTemporaryReplacementExpired(endDateYmd: endDate, todayYmd: today)) {
        final tid = r['id'] as String;
        await _db.writeTransaction((tx) async {
          await tx.execute(
            '''
            UPDATE garapan
            SET status = ?, cara_berhenti = ?
            WHERE id = ?
            ''',
            [
              TenancyStatus.finished.dbValue,
              TenancyStopReason.temporaryEnded.dbValue,
              tid,
            ],
          );
          await tx.execute(
            '''
            UPDATE kode_lahan
            SET aktif = 0, dimatikan_pada = ?
            WHERE garapan_id = ? AND aktif = 1
            ''',
            [now, tid],
          );
        });
        expired.add(tid);
      }
    }
    return expired;
  }

  /// Transitions a plot to `istirahat` with a return date, pausing reminders
  /// and monitoring (`UC-24-T6`).
  Future<void> setPlotResting({
    required String plotId,
    required String restingUntilYmd,
    required String actorAccountId,
  }) async {
    parseYmdUtc(restingUntilYmd);
    final plotRow = await _loadPlotForOwner(plotId, actorAccountId);
    final from = PlotStatus.fromDbValue(plotRow['status'] as String);
    assertValidPlotStatusTransition(from: from, to: PlotStatus.resting);

    await _db.execute(
      '''
      UPDATE lahan
      SET status = ?, istirahat_sampai = ?
      WHERE id = ?
      ''',
      [PlotStatus.resting.dbValue, restingUntilYmd, plotId],
    );
    await _cancelAllPlotReminders(plotId);
  }

  /// Transitions a plot to `berhenti`, deactivates all plot codes, finishes
  /// open cash advances, cancels all local reminders, and preserves history (`UC-24-T6`).
  Future<void> closePlot({
    required String plotId,
    required String stopDateYmd,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    parseYmdUtc(stopDateYmd);
    final plotRow = await _loadPlotForOwner(plotId, actorAccountId);
    final from = PlotStatus.fromDbValue(plotRow['status'] as String);
    assertValidPlotStatusTransition(from: from, to: PlotStatus.closed);

    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        "UPDATE lahan SET status = 'berhenti', istirahat_sampai = NULL WHERE id = ?",
        [plotId],
      );
      await tx.execute(
        '''
        UPDATE garapan
        SET status = 'penyelesaian',
            berhenti = COALESCE(berhenti, ?),
            cara_berhenti = COALESCE(cara_berhenti, ?)
        WHERE lahan_id = ? AND status = 'aktif'
        ''',
        [stopDateYmd, TenancyStopReason.plotClosed.dbValue, plotId],
      );
      await tx.execute(
        '''
        UPDATE kode_lahan
        SET aktif = 0, dimatikan_pada = ?
        WHERE lahan_id = ? AND aktif = 1
        ''',
        [now, plotId],
      );
      await tx.execute(
        '''
        UPDATE kasbon
        SET status = 'ditolak', dijawab_pada = ?, alasan_jawaban = 'Lahan berhenti'
        WHERE lahan_id = ? AND status = 'diajukan'
        ''',
        [now, plotId],
      );
    });
    await _cancelAllPlotReminders(plotId);
  }

  /// Marks a plot as `pindah_pemilik` and records whether the old owner
  /// consents to sharing historical records with the new owner (`UC-24-T6`).
  Future<void> transferPlotOwnership({
    required String plotId,
    required bool carryHistoryToNewOwner,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final plotRow = await _loadPlotForOwner(plotId, actorAccountId);
    final from = PlotStatus.fromDbValue(plotRow['status'] as String);
    assertValidPlotStatusTransition(from: from, to: PlotStatus.transferred);

    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        "UPDATE lahan SET status = 'pindah_pemilik' WHERE id = ?",
        [plotId],
      );
      await tx.execute(
        '''
        UPDATE kode_lahan
        SET aktif = 0, dimatikan_pada = ?
        WHERE lahan_id = ? AND aktif = 1
        ''',
        [now, plotId],
      );
      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, lahan_id, tabel, baris_id, kolom,
          nilai_lama, nilai_baru, alasan
        ) VALUES (?, ?, ?, ?, NULL, ?, 'lahan', ?, 'pindah_pemilik', ?, ?, ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          plotId,
          plotId,
          from.dbValue,
          PlotStatus.transferred.dbValue,
          carryHistoryToNewOwner
              ? 'riwayat_disetujui_ikut'
              : 'riwayat_tidak_ikut',
        ],
      );
    });
    await _cancelAllPlotReminders(plotId);
  }

  /// Whether the final payment was already recorded for [settlementId].
  Future<bool> isSettlementPaid(String settlementId) async {
    final row = await _db.getOptional(
      '''
      SELECT id FROM riwayat_perubahan
      WHERE tabel = 'penyelesaian' AND baris_id = ? AND kolom = 'dibayar_pada'
      LIMIT 1
      ''',
      [settlementId],
    );
    return row != null;
  }

  /// Records final settlement payment in `buku_kas`, once.
  ///
  /// What the worker still owed closes as `setoran_diterima`; a share the owner
  /// still held for the worker closes as `bayar_bagian_penggarap`.
  Future<void> recordSettlementPayment({
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    LedgerSource source = LedgerSource.transfer,
  }) async {
    final settlement = await getSettlement(tenancyId);
    if (settlement == null) {
      throw StateError('Penyelesaian tidak ditemukan: $tenancyId');
    }
    if (!settlement.isApprovedByBoth) {
      throw StateError('Penyelesaian belum disetujui kedua pihak.');
    }
    if (await isSettlementPaid(settlement.id)) return;
    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, lahan_id, tabel, baris_id, kolom,
          nilai_lama, nilai_baru, alasan
        ) VALUES (?, ?, ?, ?, NULL, ?, 'penyelesaian', ?, 'dibayar_pada', NULL, ?, ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          settlement.plotId,
          settlement.id,
          now,
          'dibayar_pemilik=${settlement.ownerPaysRupiah};sumber=${source.dbValue}',
        ],
      );
      if (settlement.remainingShareRupiah != 0) {
        final ownerHoldsShare = settlement.remainingShareRupiah > 0;
        await _ledger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.workerOwner,
          type: ownerHoldsShare
              ? LedgerEntryType.payWorkerShare
              : LedgerEntryType.remittanceReceived,
          amount: settlement.remainingShareRupiah.abs(),
          source: source,
          plotId: settlement.plotId,
          tenancyId: tenancyId,
          note: ownerHoldsShare
              ? 'Penyelesaian akhir bagian penggarap'
              : 'Penyelesaian akhir bagian pemilik',
        );
      }
      if (settlement.reimbursementRupiah > 0) {
        await _ledger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.workerOwner,
          type: LedgerEntryType.payReimbursement,
          amount: settlement.reimbursementRupiah,
          source: source,
          plotId: settlement.plotId,
          tenancyId: tenancyId,
          note: 'Penyelesaian akhir penggantian',
        );
      }
      if (settlement.loanDeductionRupiah > 0) {
        await _ledger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.workerOwner,
          type: LedgerEntryType.payLoan,
          amount: settlement.loanDeductionRupiah,
          source: LedgerSource.nonCash,
          plotId: settlement.plotId,
          tenancyId: tenancyId,
          note: 'Potong pinjaman pada penyelesaian akhir',
        );
      }
    });
  }

  Future<void> _deactivateTenancyCodesAndCloseCashAdvances(
    SqliteWriteContext tx, {
    required String plotId,
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) async {
    // K3 & K4: Deactivate ONLY this tenancy's kode_lahan!
    await tx.execute(
      '''
      UPDATE kode_lahan
      SET aktif = 0, dimatikan_pada = ?
      WHERE garapan_id = ? AND aktif = 1
      ''',
      [nowIso, tenancyId],
    );

    // Auto-close open cash advance requests (kasbon already received remains in efek_pinjam)
    await tx.execute(
      '''
      UPDATE kasbon
      SET status = 'ditolak', dijawab_pada = ?, alasan_jawaban = 'Garapan berhenti'
      WHERE garapan_id = ? AND status = 'diajukan'
      ''',
      [nowIso, tenancyId],
    );

    // Notify collectors who previously linked receipts to this tenancy (without reason!)
    final collectorRows = await tx.getAll(
      '''
      SELECT DISTINCT b.pemilik_akun_id AS collector_account_id
      FROM nota_lahan nl
      JOIN nota n ON n.id = nl.nota_id
      JOIN bisnis b ON b.id = n.bisnis_id
      WHERE nl.garapan_id = ?
      ''',
      [tenancyId],
    );
    for (final c in collectorRows) {
      final collectorId = c['collector_account_id'] as String?;
      if (collectorId == null) continue;
      await tx.execute(
        '''
        INSERT INTO pemberitahuan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          akun_id, jenis, judul, isi, rute, dibaca_pada
        ) VALUES (?, ?, ?, ?, ?, 'kode_berganti', ?, ?, '/collector', NULL)
        ''',
        [
          _idGenerator.nextId(),
          nowIso,
          actorAccountId,
          deviceCode,
          collectorId,
          'Kode kebun berganti',
          'Salah satu kode kebun yang pernah dipindai sudah tidak aktif.',
        ],
      );
    }
  }

  Future<({int share, int reimbursement, int loan})> _loadLedgerBalances(
    SqliteReadContext ctx,
    String tenancyId,
  ) async {
    final row = await ctx.get(
      '''
      SELECT COALESCE(SUM(efek_bagian), 0) AS sum_bagian,
             COALESCE(SUM(efek_ganti), 0) AS sum_ganti,
             COALESCE(SUM(efek_pinjam), 0) AS sum_pinjam
      FROM buku_kas
      WHERE buku = 'penggarap_pemilik'
        AND garapan_id = ?
      ''',
      [tenancyId],
    );
    final loan = row['sum_pinjam'] as int;
    return (
      share: remainingShareFromLedgerSum(row['sum_bagian'] as int),
      reimbursement: row['sum_ganti'] as int,
      loan: loan < 0 ? 0 : loan,
    );
  }

  Future<SettlementRecord> _upsertSettlementTx(
    SqliteWriteContext tx, {
    required String plotId,
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
    int? loanDeductionOverride,
  }) async {
    final bal = await _loadLedgerBalances(tx, tenancyId);
    final remainingShare = bal.share;
    final reimbursement = bal.reimbursement;
    final totalLoan = bal.loan;
    final loanDeduction = loanDeductionOverride ?? totalLoan;

    final calc = calculateFinalSettlementR14(
      remainingShareRupiah: remainingShare,
      reimbursementRupiah: reimbursement,
      loanDeductionRupiah: loanDeduction,
    );

    final existing = await tx.getOptional(
      'SELECT id FROM penyelesaian WHERE garapan_id = ?',
      [tenancyId],
    );
    final id = (existing?['id'] as String?) ?? _idGenerator.nextId();
    if (existing != null) {
      await tx.execute(
        '''
        UPDATE penyelesaian
        SET sisa_bagian = ?, penggantian = ?, pinjaman = ?,
            potong_pinjaman = ?, dibayar_pemilik = ?
        WHERE id = ?
        ''',
        [
          calc.remainingShareRupiah,
          calc.reimbursementRupiah,
          totalLoan,
          calc.loanDeductionRupiah,
          calc.ownerPaysRupiah,
          id,
        ],
      );
    } else {
      await tx.execute(
        '''
        INSERT INTO penyelesaian (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, sisa_bagian, penggantian,
          pinjaman, potong_pinjaman, dibayar_pemilik,
          disetujui_pemilik_pada, disetujui_penggarap_pada,
          cara_setuju_pemilik, cara_setuju_penggarap,
          wakil_penyetuju, foto_persetujuan_path, keberatan
        ) VALUES (
          ?, ?, ?, ?,
          ?, ?, ?, ?,
          ?, ?, ?,
          NULL, NULL,
          NULL, NULL,
          NULL, NULL, NULL
        )
        ''',
        [
          id,
          nowIso,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          calc.remainingShareRupiah,
          calc.reimbursementRupiah,
          totalLoan,
          calc.loanDeductionRupiah,
          calc.ownerPaysRupiah,
        ],
      );
    }

    final saved = await tx.get('SELECT * FROM penyelesaian WHERE id = ?', [id]);
    return _mapSettlement(saved);
  }

  Future<void> _cancelAllPlotReminders(String plotId) async {
    final schedRows = await _db.getAll(
      'SELECT id FROM jadwal_kebun WHERE lahan_id = ?',
      [plotId],
    );
    for (final s in schedRows) {
      await _reminderScheduler.cancelScheduleReminder(s['id'] as String);
    }
  }

  Future<Map<String, dynamic>> _loadTenancyWithPlot(String tenancyId) async {
    final row = await _db.getOptional(
      '''
      SELECT g.*, l.pemilik_akun_id, l.nama AS nama_lahan
      FROM garapan g
      JOIN lahan l ON l.id = g.lahan_id
      WHERE g.id = ?
      ''',
      [tenancyId],
    );
    if (row == null) throw StateError('Garapan tidak ditemukan: $tenancyId');
    return row;
  }

  Future<Map<String, dynamic>> _loadPlotForOwner(
    String plotId,
    String ownerAccountId,
  ) async {
    final row = await _db.getOptional(
      'SELECT * FROM lahan WHERE id = ?',
      [plotId],
    );
    if (row == null) throw StateError('Lahan tidak ditemukan: $plotId');
    if (row['pemilik_akun_id'] != ownerAccountId) {
      throw StateError('Hanya pemilik kebun yang dapat mengubah status lahan.');
    }
    return row;
  }

  SettlementRecord _mapSettlement(Map<String, dynamic> row) {
    return SettlementRecord(
      id: row['id'] as String,
      plotId: row['lahan_id'] as String,
      tenancyId: row['garapan_id'] as String,
      remainingShareRupiah: row['sisa_bagian'] as int,
      reimbursementRupiah: row['penggantian'] as int,
      totalLoanRupiah: row['pinjaman'] as int,
      loanDeductionRupiah: row['potong_pinjaman'] as int,
      ownerPaysRupiah: row['dibayar_pemilik'] as int,
      ownerApprovedAt: row['disetujui_pemilik_pada'] as String?,
      workerApprovedAt: row['disetujui_penggarap_pada'] as String?,
      ownerApprovalMethod: AgreementMethod.fromDbValue(
        row['cara_setuju_pemilik'] as String?,
      ),
      workerApprovalMethod: AgreementMethod.fromDbValue(
        row['cara_setuju_penggarap'] as String?,
      ),
      representativeName: row['wakil_penyetuju'] as String?,
      approvalPhotoPath: row['foto_persetujuan_path'] as String?,
      objectionNote: row['keberatan'] as String?,
      createdAt: row['dibuat_pada'] as String,
    );
  }
}

final settlementRepositoryProvider = Provider<SettlementRepository>((ref) {
  return SettlementRepository(
    db: ref.watch(databaseProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
    reminderScheduler: ref.watch(localReminderSchedulerProvider),
  );
});
