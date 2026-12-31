import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/kasbon/domain/kasbon_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Offline-first repository for UC-33 (`Kasbon penggarap ke pemilik lahan`)
/// and shared append-only `foto_kesepakatan` helper (`UC-33-T2`, `T5`, `T7`).
class KasbonRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final CashLedger _cashLedger;

  const KasbonRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
    CashLedger cashLedger = const CashLedger(),
  })  : _db = db,
        _clock = clock,
        _idGenerator = idGenerator,
        _cashLedger = cashLedger;

  /// Computes remaining plot kasbon balance strictly from `buku_kas` (`SUM(efek_pinjam)`).
  Future<int> getPlotKasbonBalance(String tenancyId) =>
      _plotKasbonBalance(_db, tenancyId);

  Future<int> _plotKasbonBalance(SqliteReadContext db, String tenancyId) async {
    final row = await db.get(
      '''
      SELECT COALESCE(SUM(efek_pinjam), 0) AS saldo
      FROM buku_kas
      WHERE buku = 'penggarap_pemilik' AND garapan_id = ?
      ''',
      [tenancyId],
    );
    return (row['saldo'] as int?) ?? 0;
  }

  /// Returns latest active agreed monthly installment (`kasbon.cicilan`) for
  /// R17 offer when sending a remittance (`UC-33-T4`).
  Future<int> getLatestAgreedInstallment(String tenancyId) async {
    final row = await _db.getOptional(
      '''
      SELECT cicilan FROM kasbon
      WHERE pihak = 'pemilik_lahan'
        AND garapan_id = ?
        AND status = 'diterima'
        AND cicilan IS NOT NULL
        AND cicilan > 0
      ORDER BY diterima_pada DESC, dibuat_pada DESC
      LIMIT 1
      ''',
      [tenancyId],
    );
    return (row?['cicilan'] as int?) ?? 0;
  }

  /// Computes average monthly worker share over the last 3 calendar months (`UC-33`).
  Future<int> getAverageWorkerShare3Months(String tenancyId) async {
    final now = _clock.nowUtc();
    final cutoff = DateTime.utc(now.year, now.month - 3, now.day);
    final cutoffYmd = _fmtYmd(cutoff);
    final row = await _db.get(
      '''
      SELECT COALESCE(SUM(bagian_penggarap), 0) AS total
      FROM nota_lahan
      WHERE garapan_id = ?
        AND tanggal >= ?
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
      ''',
      [tenancyId, cutoffYmd],
    );
    final total = (row['total'] as int?) ?? 0;
    if (total <= 0) return 0;
    return roundHalfUp(total, KasbonConfig.recentShareAverageMonths);
  }

  /// Loads complete plot kasbon summary for worker or owner.
  /// Enforces K6 owner isolation: if [viewerOwnerAccountId] is provided and does
  /// NOT own the plot, returns `null`.
  Future<PlotKasbonSummary?> loadPlotKasbonSummary({
    required String tenancyId,
    String? viewerOwnerAccountId,
  }) async {
    final meta = await _db.getOptional(
      '''
      SELECT g.id AS garapan_id, g.lahan_id, g.penggarap_akun_id,
             g.nama_penggarap, g.batas_kasbon, g.status AS garapan_status,
             l.nama AS nama_lahan, l.pemilik_akun_id
      FROM garapan g
      INNER JOIN lahan l ON l.id = g.lahan_id
      WHERE g.id = ?
      ''',
      [tenancyId],
    );
    if (meta == null) return null;

    if (viewerOwnerAccountId != null &&
        meta['pemilik_akun_id'] != viewerOwnerAccountId) {
      return null; // K6: another owner NEVER sees this plot's kasbon
    }

    final balance = await getPlotKasbonBalance(tenancyId);
    final avgShare = await getAverageWorkerShare3Months(tenancyId);
    final rows = await _db.getAll(
      '''
      SELECT * FROM kasbon
      WHERE pihak = 'pemilik_lahan' AND garapan_id = ?
      ORDER BY dibuat_pada DESC
      ''',
      [tenancyId],
    );
    final requests = rows.map(KasbonRecord.fromRow).toList(growable: false);

    final photosByKasbon = <String, List<AgreementPhotoRecord>>{};
    for (final req in requests) {
      photosByKasbon[req.id] = await listAgreementPhotos(kasbonId: req.id);
    }

    final workerId = meta['penggarap_akun_id'] as String?;
    return PlotKasbonSummary(
      plotId: meta['lahan_id'] as String,
      plotName: (meta['nama_lahan'] as String?) ?? '',
      tenancyId: tenancyId,
      workerName: (meta['nama_penggarap'] as String?) ?? '',
      workerHasAccount: workerId != null && workerId.isNotEmpty,
      tenancyIsActive: meta['garapan_status'] == 'aktif',
      remainingBalanceRupiah: balance,
      limitRupiah: meta['batas_kasbon'] as int?,
      averageWorkerShare3MonthsRupiah: avgShare,
      requests: requests,
      photosByKasbonId: photosByKasbon,
    );
  }

  /// Worker requests a plot kasbon (works completely offline, `K7`).
  ///
  /// - Rejects if tenancy is not active (`garapan.status != 'aktif'`).
  /// - Still allowed if over `garapan.batas_kasbon` (returns `overLimit: true`).
  /// - Notification to owner NEVER includes money amounts on lock screen.
  Future<({KasbonRecord record, bool overLimit})> requestPlotKasbon({
    required String tenancyId,
    required int amountRupiah,
    required String purpose,
    int? installmentRupiah,
    String? dueDateYmd,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (amountRupiah <= 0) {
      throw ArgumentError('Jumlah kasbon harus lebih dari 0.');
    }
    final cleanPurpose = purpose.trim();
    if (cleanPurpose.isEmpty) {
      throw ArgumentError('Keperluan kasbon wajib diisi.');
    }

    final meta = await _db.getOptional(
      '''
      SELECT g.lahan_id, g.penggarap_akun_id, g.status, g.batas_kasbon,
             l.pemilik_akun_id, l.nama AS nama_lahan
      FROM garapan g
      INNER JOIN lahan l ON l.id = g.lahan_id
      WHERE g.id = ?
      ''',
      [tenancyId],
    );
    if (meta == null) throw StateError('Garapan tidak ditemukan.');
    if (meta['status'] != 'aktif') {
      throw StateError('Garapan sudah berhenti; kasbon baru tidak dapat diajukan.');
    }
    if (meta['penggarap_akun_id'] != actorAccountId) {
      throw const KasbonPermissionException(
        'Hanya penggarap garapan ini yang dapat mengajukan kasbon.',
      );
    }

    final currentBalance = await getPlotKasbonBalance(tenancyId);
    final limit = meta['batas_kasbon'] as int?;
    final overLimit = isOverKasbonLimit(
      remainingKasbonRupiah: currentBalance,
      requestedAmountRupiah: amountRupiah,
      limitRupiah: limit,
    );

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final plotId = meta['lahan_id'] as String;
    final ownerId = meta['pemilik_akun_id'] as String;
    final plotName = (meta['nama_lahan'] as String?) ?? '';

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO kasbon
          (id, dibuat_pada, dibuat_oleh, kode_hp, pihak, lahan_id, garapan_id,
           diajukan_oleh, saldo_awal, jumlah_diminta, keperluan, cicilan,
           jatuh_tempo, status, cara_setuju)
        VALUES (?, ?, ?, ?, 'pemilik_lahan', ?, ?, 'peminjam', 0, ?, ?, ?, ?, 'diajukan', 'aplikasi')
        ''',
        [
          id,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          amountRupiah,
          cleanPurpose,
          installmentRupiah,
          dueDateYmd,
        ],
      );

      // Lock-screen safe notification: NO Rupiah amount!
      await tx.execute(
        '''
        INSERT INTO pemberitahuan
          (id, dibuat_pada, dibuat_oleh, kode_hp, akun_id, jenis, judul, isi, rute)
        VALUES (?, ?, ?, ?, ?, 'kasbon_diajukan', ?, ?, ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          ownerId,
          'Permintaan kasbon baru',
          'Ada permintaan kasbon untuk $plotName. Ketuk untuk memeriksa.',
          '/garden/kasbon/$tenancyId',
        ],
      );
    });

    final created = await _getKasbonById(id);
    return (record: created!, overLimit: overLimit);
  }

  /// Owner answers a kasbon request: approve full, approve partial (`K1`), or
  /// reject with mandatory reason (`UC-33-T3`).
  /// Worker CANNOT call this — throws [KasbonPermissionException].
  Future<KasbonRecord> answerPlotKasbon({
    required String kasbonId,
    required bool approve,
    int? approvedAmountRupiah,
    String? reason,
    required String actorAccountId,
  }) async {
    final row = await _loadPlotKasbonWithOwner(kasbonId);
    final isOwner = row['pemilik_akun_id'] == actorAccountId;
    final currentStatus = KasbonStatus.fromDb(row['status'] as String);
    final targetStatus =
        approve ? KasbonStatus.approved : KasbonStatus.rejected;

    KasbonStateMachine.assertTransition(
      from: currentStatus,
      to: targetStatus,
      actor: isOwner ? KasbonActorRole.lender : KasbonActorRole.borrower,
    );

    final requested = (row['jumlah_diminta'] as int?) ?? 0;
    final cleanReason = reason?.trim();
    if (!approve && (cleanReason == null || cleanReason.isEmpty)) {
      throw ArgumentError('Alasan penolakan wajib diisi.');
    }

    int? finalApproved;
    if (approve) {
      finalApproved = approvedAmountRupiah ?? requested;
      if (finalApproved <= 0 || finalApproved > requested) {
        throw ArgumentError(
          'Jumlah disetujui harus antara Rp1 sampai jumlah yang diminta.',
        );
      }
    }

    final now = _clock.nowIsoUtc();
    await _db.execute(
      '''
      UPDATE kasbon
      SET status = ?, jumlah_disetujui = ?, dijawab_pada = ?, alasan_jawaban = ?
      WHERE id = ?
      ''',
      [targetStatus.dbValue, finalApproved, now, cleanReason, kasbonId],
    );
    return (await _getKasbonById(kasbonId))!;
  }

  /// Owner marks an approved kasbon as handed over (`Sudah diserahkan`).
  ///
  /// - Optional proof & agreement photo (`K9`: succeeds with zero photos!).
  /// - Does NOT write `buku_kas` yet (`K2`: balance does not increase until
  ///   worker taps `"Uang diterima"`!).
  Future<KasbonRecord> markHandedOver({
    required String kasbonId,
    required String actorAccountId,
    required String deviceCode,
    String? proofPath,
    String? agreementPhotoPath,
    PhotoOrigin agreementPhotoOrigin = PhotoOrigin.camera,
    String? agreementPhotoNote,
  }) async {
    final row = await _loadPlotKasbonWithOwner(kasbonId);
    final isOwner = row['pemilik_akun_id'] == actorAccountId;
    final currentStatus = KasbonStatus.fromDb(row['status'] as String);

    KasbonStateMachine.assertTransition(
      from: currentStatus,
      to: KasbonStatus.handedOver,
      actor: isOwner ? KasbonActorRole.lender : KasbonActorRole.borrower,
    );

    final now = _clock.nowIsoUtc();
    final cleanProof =
        (proofPath == null || proofPath.trim().isEmpty) ? null : proofPath.trim();
    final plotId = row['lahan_id'] as String;
    final tenancyId = row['garapan_id'] as String;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE kasbon
        SET status = 'diserahkan', diserahkan_pada = ?, bukti_path = COALESCE(?, bukti_path)
        WHERE id = ?
        ''',
        [now, cleanProof, kasbonId],
      );

      if (agreementPhotoPath != null && agreementPhotoPath.trim().isNotEmpty) {
        await _insertAgreementPhotoInTx(
          tx,
          kasbonId: kasbonId,
          plotId: plotId,
          tenancyId: tenancyId,
          photoPath: agreementPhotoPath.trim(),
          origin: agreementPhotoOrigin,
          note: agreementPhotoNote,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          nowIso: now,
        );
      }
    });

    return (await _getKasbonById(kasbonId))!;
  }

  /// Owner initiates a kasbon directly without prior worker request (`UC-33`).
  /// Balance STILL does not increase until worker confirms `"Uang diterima"`.
  Future<KasbonRecord> createOwnerInitiatedKasbon({
    required String tenancyId,
    required int amountRupiah,
    required String purpose,
    int? installmentRupiah,
    required String actorAccountId,
    required String deviceCode,
    String? proofPath,
    String? agreementPhotoPath,
    PhotoOrigin agreementPhotoOrigin = PhotoOrigin.camera,
  }) async {
    if (amountRupiah <= 0) {
      throw ArgumentError('Jumlah kasbon harus lebih dari 0.');
    }
    final meta = await _loadTenancyWithOwner(tenancyId);
    if (meta['pemilik_akun_id'] != actorAccountId) {
      throw const KasbonPermissionException(
        'Hanya pemilik lahan yang dapat mencatat kasbon langsung.',
      );
    }
    if (meta['status'] != 'aktif') {
      throw StateError('Garapan sudah berhenti.');
    }

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final plotId = meta['lahan_id'] as String;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO kasbon
          (id, dibuat_pada, dibuat_oleh, kode_hp, pihak, lahan_id, garapan_id,
           diajukan_oleh, saldo_awal, jumlah_diminta, jumlah_disetujui,
           keperluan, cicilan, status, dijawab_pada, diserahkan_pada,
           bukti_path, cara_setuju)
        VALUES (?, ?, ?, ?, 'pemilik_lahan', ?, ?, 'pemberi', 0, ?, ?, ?, ?, 'diserahkan', ?, ?, ?, 'aplikasi')
        ''',
        [
          id,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          amountRupiah,
          amountRupiah,
          purpose.trim(),
          installmentRupiah,
          now,
          now,
          proofPath?.trim(),
        ],
      );
      if (agreementPhotoPath != null && agreementPhotoPath.trim().isNotEmpty) {
        await _insertAgreementPhotoInTx(
          tx,
          kasbonId: id,
          plotId: plotId,
          tenancyId: tenancyId,
          photoPath: agreementPhotoPath.trim(),
          origin: agreementPhotoOrigin,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          nowIso: now,
        );
      }
    });

    return (await _getKasbonById(id))!;
  }

  /// Worker confirms `"Uang diterima"` (`UC-33-T2`, K1):
  /// Atomically updates `kasbon.status = 'diterima'` AND writes `buku_kas`
  /// (`jenis = 'pinjaman'`, `efek_pinjam = +approvedAmount`) in ONE transaction.
  Future<KasbonRecord> confirmReceived({
    required String kasbonId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final row = await _loadPlotKasbonWithOwner(kasbonId);
    final isWorker = row['penggarap_akun_id'] == actorAccountId;
    final currentStatus = KasbonStatus.fromDb(row['status'] as String);

    KasbonStateMachine.assertTransition(
      from: currentStatus,
      to: KasbonStatus.received,
      actor: isWorker ? KasbonActorRole.borrower : KasbonActorRole.lender,
    );

    final amount =
        (row['jumlah_disetujui'] as int?) ?? (row['jumlah_diminta'] as int);
    final isOpening = ((row['saldo_awal'] as int?) ?? 0) == 1;
    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      final fresh = await tx.getOptional(
        'SELECT status FROM kasbon WHERE id = ?',
        [kasbonId],
      );
      if (fresh?['status'] != row['status']) {
        throw StateError('Kasbon sudah diproses');
      }
      await tx.execute(
        '''
        UPDATE kasbon
        SET status = 'diterima', diterima_pada = ?
        WHERE id = ?
        ''',
        [now, kasbonId],
      );

      await _cashLedger.writeEntry(
        tx,
        id: _idGenerator.nextId(),
        createdAt: now,
        createdBy: actorAccountId,
        deviceCode: deviceCode,
        book: LedgerBook.workerOwner,
        type: LedgerEntryType.loan,
        amount: amount,
        source: isOpening ? LedgerSource.nonCash : LedgerSource.cash,
        plotId: row['lahan_id'] as String,
        tenancyId: row['garapan_id'] as String,
        cashAdvanceId: kasbonId,
        photoPath: row['bukti_path'] as String?,
        note: row['keperluan'] as String?,
      );
    });

    return (await _getKasbonById(kasbonId))!;
  }

  /// Worker reports money was NOT received (`Belum diterima` -> `berselisih`).
  /// Balance does NOT change; both statements are preserved.
  Future<KasbonRecord> markDisputedNotReceived({
    required String kasbonId,
    required String reason,
    required String actorAccountId,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Keterangan wajib diisi.');
    }
    final row = await _loadPlotKasbonWithOwner(kasbonId);
    final isWorker = row['penggarap_akun_id'] == actorAccountId;
    final currentStatus = KasbonStatus.fromDb(row['status'] as String);

    KasbonStateMachine.assertTransition(
      from: currentStatus,
      to: KasbonStatus.disputed,
      actor: isWorker ? KasbonActorRole.borrower : KasbonActorRole.lender,
    );

    await _db.execute(
      '''
      UPDATE kasbon
      SET status = 'berselisih', alasan_jawaban = ?
      WHERE id = ?
      ''',
      [cleanReason, kasbonId],
    );
    return (await _getKasbonById(kasbonId))!;
  }

  /// Records a pre-app kasbon opening balance (`UC-33-T5`).
  /// Stored with `saldo_awal = 1` and `status = 'diserahkan'`; does NOT enter
  /// the balance until the worker approves it via [confirmReceived]!
  Future<KasbonRecord> recordOpeningBalance({
    required String tenancyId,
    required int amountRupiah,
    required String oldNotePhotoPath,
    PhotoOrigin photoOrigin = PhotoOrigin.camera,
    String? note,
    int? installmentRupiah,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (amountRupiah <= 0) {
      throw ArgumentError('Saldo awal kasbon harus lebih dari 0.');
    }
    if (oldNotePhotoPath.trim().isEmpty) {
      throw ArgumentError('Foto catatan lama wajib dilampirkan untuk saldo awal.');
    }
    final meta = await _loadTenancyWithOwner(tenancyId);
    if (meta['pemilik_akun_id'] != actorAccountId) {
      throw const KasbonPermissionException(
        'Hanya pemilik lahan yang boleh mengisi saldo awal kasbon.',
      );
    }

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final plotId = meta['lahan_id'] as String;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO kasbon
          (id, dibuat_pada, dibuat_oleh, kode_hp, pihak, lahan_id, garapan_id,
           diajukan_oleh, saldo_awal, jumlah_diminta, jumlah_disetujui,
           keperluan, cicilan, status, dijawab_pada, diserahkan_pada,
           bukti_path, cara_setuju)
        VALUES (?, ?, ?, ?, 'pemilik_lahan', ?, ?, 'pemberi', 1, ?, ?, ?, ?, 'diserahkan', ?, ?, ?, 'aplikasi')
        ''',
        [
          id,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          amountRupiah,
          amountRupiah,
          note?.trim().isNotEmpty == true ? note!.trim() : 'Saldo awal kasbon',
          installmentRupiah,
          now,
          now,
          oldNotePhotoPath.trim(),
        ],
      );
      await _insertAgreementPhotoInTx(
        tx,
        kasbonId: id,
        plotId: plotId,
        tenancyId: tenancyId,
        photoPath: oldNotePhotoPath.trim(),
        origin: photoOrigin,
        note: 'Foto catatan kasbon lama',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });

    return (await _getKasbonById(id))!;
  }

  /// Records a paper-receipt kasbon for a worker WITHOUT an app account (`UC-33-T5`).
  /// Marked `cara_setuju = 'kertas'` ("di kertas") and immediately posts
  /// `buku_kas(pinjaman)` atomically with the paper photo.
  Future<KasbonRecord> recordPaperKasbonForNoAccountWorker({
    required String tenancyId,
    required int amountRupiah,
    required String purpose,
    required String paperReceiptPhotoPath,
    PhotoOrigin photoOrigin = PhotoOrigin.camera,
    int? installmentRupiah,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (amountRupiah <= 0) {
      throw ArgumentError('Jumlah kasbon harus lebih dari 0.');
    }
    if (paperReceiptPhotoPath.trim().isEmpty) {
      throw ArgumentError('Foto tanda terima kertas wajib dilampirkan.');
    }
    final meta = await _loadTenancyWithOwner(tenancyId);
    if (meta['pemilik_akun_id'] != actorAccountId) {
      throw const KasbonPermissionException(
        'Hanya pemilik lahan yang boleh mencatat kasbon di kertas.',
      );
    }
    final workerAccount = meta['penggarap_akun_id'] as String?;
    if (workerAccount != null && workerAccount.isNotEmpty) {
      throw StateError(
        'Penggarap sudah punya akun; persetujuan harus dilakukan lewat aplikasi.',
      );
    }

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final plotId = meta['lahan_id'] as String;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO kasbon
          (id, dibuat_pada, dibuat_oleh, kode_hp, pihak, lahan_id, garapan_id,
           diajukan_oleh, saldo_awal, jumlah_diminta, jumlah_disetujui,
           keperluan, cicilan, status, dijawab_pada, diserahkan_pada,
           diterima_pada, bukti_path, cara_setuju)
        VALUES (?, ?, ?, ?, 'pemilik_lahan', ?, ?, 'pemberi', 0, ?, ?, ?, ?, 'diterima', ?, ?, ?, ?, 'kertas')
        ''',
        [
          id,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          amountRupiah,
          amountRupiah,
          purpose.trim(),
          installmentRupiah,
          now,
          now,
          now,
          paperReceiptPhotoPath.trim(),
        ],
      );
      await _insertAgreementPhotoInTx(
        tx,
        kasbonId: id,
        plotId: plotId,
        tenancyId: tenancyId,
        photoPath: paperReceiptPhotoPath.trim(),
        origin: photoOrigin,
        note: 'Tanda terima kertas',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
      await _cashLedger.writeEntry(
        tx,
        id: _idGenerator.nextId(),
        createdAt: now,
        createdBy: actorAccountId,
        deviceCode: deviceCode,
        book: LedgerBook.workerOwner,
        type: LedgerEntryType.loan,
        amount: amountRupiah,
        source: LedgerSource.cash,
        plotId: plotId,
        tenancyId: tenancyId,
        cashAdvanceId: id,
        photoPath: paperReceiptPhotoPath.trim(),
        note: purpose.trim(),
      );
    });

    return (await _getKasbonById(id))!;
  }

  /// Owner forgives remaining (or partial) kasbon (`Anggap lunas`, `UC-33-T5`):
  /// writes `buku_kas(jenis = 'bayar_pinjaman', sumber = 'bukan_uang')` with reason.
  Future<void> forgiveKasbon({
    required String tenancyId,
    required int amountRupiah,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Alasan anggap lunas wajib diisi.');
    }
    final meta = await _loadTenancyWithOwner(tenancyId);
    if (meta['pemilik_akun_id'] != actorAccountId) {
      throw const KasbonPermissionException(
        'Hanya pemilik lahan yang boleh menganggap lunas kasbon.',
      );
    }
    if (amountRupiah <= 0) {
      throw ArgumentError('Jumlah yang dianggap lunas harus lebih dari 0.');
    }

    await _db.writeTransaction((tx) async {
      validateLoanInstallmentPayment(
        forLoanAmountRupiah: amountRupiah,
        remainingKasbonRupiah: await _plotKasbonBalance(tx, tenancyId),
      );
      await _cashLedger.writeEntry(
        tx,
        id: _idGenerator.nextId(),
        createdAt: _clock.nowIsoUtc(),
        createdBy: actorAccountId,
        deviceCode: deviceCode,
        book: LedgerBook.workerOwner,
        type: LedgerEntryType.payLoan,
        amount: amountRupiah,
        source: LedgerSource.nonCash,
        plotId: meta['lahan_id'] as String,
        tenancyId: tenancyId,
        note: cleanReason,
      );
    });
  }

  /// Cancels an already-received kasbon by appending a `pembalik` row in `buku_kas`
  /// with mandatory reason (`UC-33`: "Salah catat -> Batalkan dengan pembalik dan alasan").
  Future<KasbonRecord> cancelReceivedKasbonWithReversal({
    required String kasbonId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Alasan pembatalan wajib diisi.');
    }
    final row = await _loadPlotKasbonWithOwner(kasbonId);
    final isOwner = row['pemilik_akun_id'] == actorAccountId;
    final currentStatus = KasbonStatus.fromDb(row['status'] as String);

    KasbonStateMachine.assertTransition(
      from: currentStatus,
      to: KasbonStatus.cancelled,
      actor: isOwner ? KasbonActorRole.lender : KasbonActorRole.borrower,
    );

    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      final ledgerRows = await tx.getAll(
        '''
        SELECT id FROM buku_kas
        WHERE kasbon_id = ?
          AND jenis = 'pinjaman'
          AND id NOT IN (
            SELECT membalik_id FROM buku_kas WHERE membalik_id IS NOT NULL
          )
        ''',
        [kasbonId],
      );
      for (final lr in ledgerRows) {
        await _cashLedger.writeReversal(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          reversesId: lr['id'] as String,
          note: cleanReason,
        );
      }
      await tx.execute(
        '''
        UPDATE kasbon
        SET status = 'dibatalkan', alasan_jawaban = ?
        WHERE id = ?
        ''',
        [cleanReason, kasbonId],
      );
    });

    return (await _getKasbonById(kasbonId))!;
  }

  /// Appends an agreement photo (`foto_kesepakatan`) + upload queue entry
  /// (`antrean_foto`) — append-only, NEVER overwrites or deletes existing photos
  /// (`UC-33-T7`, K10). Shared by UC-10, UC-33, and UC-34.
  Future<AgreementPhotoRecord> addAgreementPhoto({
    String? kasbonId,
    String? ledgerEntryId,
    String? plotId,
    String? tenancyId,
    String? businessId,
    String? memberId,
    required String photoPath,
    required PhotoOrigin origin,
    String? note,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (photoPath.trim().isEmpty) {
      throw ArgumentError('Path foto kesepakatan wajib diisi.');
    }
    final now = _clock.nowIsoUtc();
    late final String id;
    await _db.writeTransaction((tx) async {
      id = await _insertAgreementPhotoInTx(
        tx,
        kasbonId: kasbonId,
        ledgerEntryId: ledgerEntryId,
        plotId: plotId,
        tenancyId: tenancyId,
        businessId: businessId,
        memberId: memberId,
        photoPath: photoPath.trim(),
        origin: origin,
        note: note,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });

    return AgreementPhotoRecord(
      id: id,
      kasbonId: kasbonId,
      ledgerEntryId: ledgerEntryId,
      plotId: plotId,
      tenancyId: tenancyId,
      businessId: businessId,
      memberId: memberId,
      photoPath: photoPath.trim(),
      origin: origin,
      note: note?.trim(),
      createdAt: now,
      createdBy: actorAccountId,
      isPendingUpload: true,
    );
  }

  /// Lists append-only agreement photos for a kasbon or ledger entry, enriched
  /// with uploader name (`akun.nama`) and upload queue status (`antrean_foto`).
  Future<List<AgreementPhotoRecord>> listAgreementPhotos({
    String? kasbonId,
    String? ledgerEntryId,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (kasbonId != null) {
      where.add('fk.kasbon_id = ?');
      args.add(kasbonId);
    }
    if (ledgerEntryId != null) {
      where.add('fk.buku_kas_id = ?');
      args.add(ledgerEntryId);
    }
    if (where.isEmpty) return const [];

    final rows = await _db.getAll(
      '''
      SELECT fk.*,
             a.nama AS pengirim_nama,
             (SELECT COUNT(*) FROM antrean_foto af
              WHERE af.tabel = 'foto_kesepakatan'
                AND af.baris_id = fk.id
                AND af.terkirim_pada IS NULL) AS belum_terkirim
      FROM foto_kesepakatan fk
      LEFT JOIN akun a ON a.id = fk.dibuat_oleh
      WHERE ${where.join(' AND ')}
      ORDER BY fk.dibuat_pada ASC
      ''',
      args,
    );

    return rows
        .map(
          (r) => AgreementPhotoRecord(
            id: r['id'] as String,
            kasbonId: r['kasbon_id'] as String?,
            ledgerEntryId: r['buku_kas_id'] as String?,
            plotId: r['lahan_id'] as String?,
            tenancyId: r['garapan_id'] as String?,
            businessId: r['bisnis_id'] as String?,
            memberId: r['anggota_id'] as String?,
            photoPath: (r['foto_path'] as String?) ?? '',
            origin: PhotoOrigin.fromDb(r['foto_asal'] as String?),
            note: r['catatan'] as String?,
            createdAt: (r['dibuat_pada'] as String?) ?? '',
            createdBy: (r['dibuat_oleh'] as String?) ?? '',
            senderDisplayName: r['pengirim_nama'] as String?,
            isPendingUpload: ((r['belum_terkirim'] as int?) ?? 0) > 0,
          ),
        )
        .toList(growable: false);
  }

  /// Closes unanswered `diajukan` requests older than 7 days (`status = 'kedaluwarsa'`)
  /// without changing balances (`K8`). Returns count of expired requests.
  Future<int> expireStaleRequests({DateTime? nowUtc}) async {
    final now = (nowUtc ?? _clock.nowUtc()).toUtc();
    final pending = await _db.getAll(
      "SELECT id, dibuat_pada, status FROM kasbon WHERE status = 'diajukan'",
    );
    var expiredCount = 0;
    for (final row in pending) {
      final action = evaluateKasbonAge(
        createdAtIso: (row['dibuat_pada'] as String?) ?? '',
        nowUtc: now,
        status: KasbonStatus.requested,
      );
      if (action == KasbonAgeAction.expireAfter7Days) {
        await _db.execute(
          '''
          UPDATE kasbon
          SET status = 'kedaluwarsa',
              alasan_jawaban = COALESCE(alasan_jawaban, 'Tidak dijawab dalam 7 hari')
          WHERE id = ?
          ''',
          [row['id']],
        );
        expiredCount++;
      }
    }
    return expiredCount;
  }

  Future<String> _insertAgreementPhotoInTx(
    dynamic tx, {
    String? kasbonId,
    String? ledgerEntryId,
    String? plotId,
    String? tenancyId,
    String? businessId,
    String? memberId,
    required String photoPath,
    required PhotoOrigin origin,
    String? note,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) async {
    final id = _idGenerator.nextId();
    final serverPath = 'foto_kesepakatan/$id.jpg';
    await tx.execute(
      '''
      INSERT INTO foto_kesepakatan
        (id, dibuat_pada, dibuat_oleh, kode_hp, kasbon_id, buku_kas_id,
         lahan_id, garapan_id, bisnis_id, anggota_id, foto_path, foto_asal, catatan)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        id,
        nowIso,
        actorAccountId,
        deviceCode,
        kasbonId,
        ledgerEntryId,
        plotId,
        tenancyId,
        businessId,
        memberId,
        photoPath,
        origin.dbValue,
        note?.trim(),
      ],
    );
    await tx.execute(
      '''
      INSERT INTO antrean_foto
        (id, dibuat_pada, dibuat_oleh, kode_hp,
         tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada)
      VALUES (?, ?, ?, ?, 'foto_kesepakatan', ?, ?, ?, 0, NULL)
      ''',
      [
        _idGenerator.nextId(),
        nowIso,
        actorAccountId,
        deviceCode,
        id,
        photoPath,
        serverPath,
      ],
    );
    return id;
  }

  /// Inserts a `foto_kesepakatan` row and its `antrean_foto` queue entry inside
  /// a caller-owned write transaction.
  Future<String> insertAgreementPhotoInTx(
    SqliteWriteContext tx, {
    String? kasbonId,
    String? ledgerEntryId,
    String? plotId,
    String? tenancyId,
    String? businessId,
    String? memberId,
    required String photoPath,
    required PhotoOrigin origin,
    String? note,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) {
    return _insertAgreementPhotoInTx(
      tx,
      kasbonId: kasbonId,
      ledgerEntryId: ledgerEntryId,
      plotId: plotId,
      tenancyId: tenancyId,
      businessId: businessId,
      memberId: memberId,
      photoPath: photoPath,
      origin: origin,
      note: note,
      actorAccountId: actorAccountId,
      deviceCode: deviceCode,
      nowIso: nowIso,
    );
  }

  Future<KasbonRecord?> _getKasbonById(String id) async {
    final row = await _db.getOptional('SELECT * FROM kasbon WHERE id = ?', [id]);
    return row == null ? null : KasbonRecord.fromRow(row);
  }

  Future<Map<String, dynamic>> _loadTenancyWithOwner(String tenancyId) async {
    final row = await _db.getOptional(
      '''
      SELECT g.id, g.lahan_id, g.penggarap_akun_id, g.status, l.pemilik_akun_id
      FROM garapan g
      INNER JOIN lahan l ON l.id = g.lahan_id
      WHERE g.id = ?
      ''',
      [tenancyId],
    );
    if (row == null) throw StateError('Garapan tidak ditemukan: $tenancyId');
    return row;
  }

  Future<Map<String, dynamic>> _loadPlotKasbonWithOwner(String kasbonId) async {
    final row = await _db.getOptional(
      '''
      SELECT k.*, l.pemilik_akun_id, g.penggarap_akun_id
      FROM kasbon k
      INNER JOIN lahan l ON l.id = k.lahan_id
      INNER JOIN garapan g ON g.id = k.garapan_id
      WHERE k.id = ? AND k.pihak = 'pemilik_lahan'
      ''',
      [kasbonId],
    );
    if (row == null) throw StateError('Kasbon tidak ditemukan: $kasbonId');
    return row;
  }

  String _fmtYmd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

final kasbonRepositoryProvider = Provider<KasbonRepository>((ref) {
  return KasbonRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
