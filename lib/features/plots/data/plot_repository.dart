import 'dart:math';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/photo/photo_queue.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_code.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Local SQLite repository for `lahan`, `garapan`, `aturan_bagi`, `kode_lahan`,
/// `undangan` (`jenis = 'penggarap'`), and `riwayat_perubahan` (`UC-15`).
class PlotRepository {
  final PowerSyncDatabase _db;
  final IdGenerator _idGenerator;
  final Clock _clock;

  const PlotRepository({
    required PowerSyncDatabase db,
    required IdGenerator idGenerator,
    required Clock clock,
  }) : _db = db,
       _idGenerator = idGenerator,
       _clock = clock;

  String _todayYmd() {
    final now = _clock.localToday();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  /// Registers a new plot + initial tenancy + share rule (+ optional plot code
  /// or worker invitation) in ONE atomic transaction (`UC-15-T2`, `T5`, `T7`).
  ///
  /// - `WorkerSetupMode.withApp`: tenancy starts as `menunggu`, owner approves
  ///   `aturan_bagi`, worker approval is NULL, NO `kode_lahan` yet (`K2`), and
  ///   a 7-day single-use `undangan` (`jenis = 'penggarap'`) is created.
  /// - `WorkerSetupMode.self`: tenancy starts as `aktif` with
  ///   `penggarap_akun_id = ownerAccountId`, `bagian_pemilik_bp = 10000` (`K4`),
  ///   both approvals stamped, `kode_lahan` issued immediately, no invite.
  /// - `WorkerSetupMode.noPhone`: tenancy starts as `aktif` with
  ///   `penggarap_akun_id = null`, `cara_setuju_penggarap = 'kertas'`, optional
  ///   `foto_persetujuan_path`, both approvals stamped, `kode_lahan` issued
  ///   immediately, no invite.
  /// - `WageMode.wage`: forces `ownerShareBp = 10000` (`K8`).
  Future<PlotRegistrationResult> registerPlotWithTenancy({
    required String ownerAccountId,
    required String ownerName,
    required String deviceCode,
    required String plotName,
    required PlotCommodity commodity,
    required int areaM2,
    int? plantingYear,
    bool alreadyProducing = true,
    int maxIdleDays = defaultMaxIdleDays,
    int maxRemitDays = defaultMaxRemitDays,
    double? lat,
    double? lng,
    double? collectionLat,
    double? collectionLng,
    required WorkerSetupMode workerSetupMode,
    String? workerName,
    String? knownWorkerAccountId,
    WageMode wageMode = WageMode.shareCrop,
    int? ownerShareBp,
    SharePaymentMethod paymentMethod = SharePaymentMethod.viaWorker,
    String? agreementPhotoPath,
    String? startDateYmd,
    Random? random,
  }) async {
    final cleanPlotName = plotName.trim();
    if (cleanPlotName.isEmpty) {
      throw ArgumentError('Nama kebun wajib diisi');
    }
    if (areaM2 <= 0) {
      throw ArgumentError.value(areaM2, 'areaM2', 'Luas kebun harus > 0 m²');
    }
    if (maxIdleDays <= 0 || maxRemitDays <= 0) {
      throw ArgumentError('Batas hari kosong dan batas hari setor harus > 0');
    }

    // Determine effective owner share bp (`UC-15`: no default when shareCrop + not self!).
    final int effectiveShareBp;
    if (workerSetupMode == WorkerSetupMode.self || wageMode == WageMode.wage) {
      effectiveShareBp = shareFullOwnerBp;
    } else {
      if (ownerShareBp == null || ownerShareBp < 0 || ownerShareBp > 10000) {
        throw ArgumentError('Persentase bagi hasil wajib diisi (0–100%)');
      }
      effectiveShareBp = ownerShareBp;
    }

    final cleanWorkerName = workerSetupMode == WorkerSetupMode.self
        ? ownerName.trim()
        : (workerName?.trim() ?? '');
    if (cleanWorkerName.isEmpty) {
      throw ArgumentError('Nama penggarap wajib diisi');
    }

    final now = _clock.nowIsoUtc();
    final effectiveStartYmd = startDateYmd ?? _todayYmd();
    final plotId = _idGenerator.nextId();
    final tenancyId = _idGenerator.nextId();
    final ruleId = _idGenerator.nextId();

    late Plot plot;
    late Tenancy tenancy;
    late ShareRule rule;
    PlotCode? code;
    String? rawToken;
    String? inviteUrl;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          pemilik_akun_id, nama, komoditas, luas_m2, tahun_tanam,
          sudah_menghasilkan, batas_hari_kosong, batas_hari_setor,
          status, istirahat_sampai, lat, lng, lat_kumpul, lng_kumpul
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?, ?, ?)
        ''',
        [
          plotId,
          now,
          ownerAccountId,
          deviceCode,
          ownerAccountId,
          cleanPlotName,
          commodity.dbValue,
          areaM2,
          plantingYear,
          alreadyProducing ? 1 : 0,
          maxIdleDays,
          maxRemitDays,
          PlotStatus.active.dbValue,
          lat,
          lng,
          collectionLat,
          collectionLng,
        ],
      );

      final isWaiting = workerSetupMode == WorkerSetupMode.withApp;
      final tenancyStatus =
          isWaiting ? TenancyStatus.waiting : TenancyStatus.active;
      final workerAccountId = switch (workerSetupMode) {
        WorkerSetupMode.self => ownerAccountId,
        WorkerSetupMode.noPhone => null,
        // Even if known worker is selected for a new plot, they must still
        // agree to the new plot's share rule before becoming active (`UC-15`).
        WorkerSetupMode.withApp => null,
      };

      await tx.execute(
        '''
        INSERT INTO garapan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, penggarap_akun_id, nama_penggarap, luas_m2,
          cara_upah, cara_bayar, batas_kasbon, mulai,
          diajukan_berhenti_pada, berhenti, status, cara_berhenti
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, NULL, NULL, ?, NULL)
        ''',
        [
          tenancyId,
          now,
          ownerAccountId,
          deviceCode,
          plotId,
          workerAccountId,
          cleanWorkerName,
          areaM2,
          wageMode.dbValue,
          paymentMethod.dbValue,
          effectiveStartYmd,
          tenancyStatus.dbValue,
        ],
      );

      final workerApprovedAt = isWaiting ? null : now;
      final agreementMethod = switch (workerSetupMode) {
        WorkerSetupMode.self => AgreementMethod.app,
        WorkerSetupMode.noPhone => AgreementMethod.paper,
        WorkerSetupMode.withApp => null,
      };
      final cleanPhotoPath =
          agreementPhotoPath?.trim().isEmpty ?? true
              ? null
              : agreementPhotoPath!.trim();

      await tx.execute(
        '''
        INSERT INTO aturan_bagi (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, bagian_pemilik_bp, berlaku_dari,
          disetujui_pemilik_pada, disetujui_penggarap_pada,
          cara_setuju_penggarap, foto_persetujuan_path
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          ruleId,
          now,
          ownerAccountId,
          deviceCode,
          plotId,
          tenancyId,
          effectiveShareBp,
          effectiveStartYmd,
          now,
          workerApprovedAt,
          agreementMethod?.dbValue,
          cleanPhotoPath,
        ],
      );

      if (cleanPhotoPath != null) {
        await queueRecordPhoto(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: ownerAccountId,
          deviceCode: deviceCode,
          table: 'aturan_bagi',
          rowId: ruleId,
          localPath: cleanPhotoPath,
        );
      }

      if (isWaiting) {
        // K2: Do NOT issue kode_lahan before worker agrees. Create invite instead.
        final inv = await _insertWorkerInvitation(
          tx,
          tenancyId: tenancyId,
          actorAccountId: ownerAccountId,
          deviceCode: deviceCode,
          nowIso: now,
          random: random,
        );
        rawToken = inv.rawToken;
        inviteUrl = inv.inviteUrl;
      } else {
        code = await _issueUniquePlotCode(
          tx,
          plotId: plotId,
          tenancyId: tenancyId,
          actorAccountId: ownerAccountId,
          deviceCode: deviceCode,
          nowIso: now,
          random: random,
        );
      }

      // UC-21-T2 (K1): Seed default recurring care schedules per commodity.
      // First date stays NULL so the owner picks the initial seasonal date.
      for (final template in defaultSchedulesForCommodity(commodity)) {
        await tx.execute(
          '''
          INSERT INTO jadwal_kebun (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, pekerjaan, jarak_hari, tanggal_berikutnya,
            perkiraan_biaya, aktif
          ) VALUES (?, ?, ?, ?, ?, ?, ?, NULL, NULL, 1)
          ''',
          [
            _idGenerator.nextId(),
            now,
            ownerAccountId,
            deviceCode,
            plotId,
            template.taskName,
            template.intervalDays,
          ],
        );
      }

      plot = Plot(
        id: plotId,
        ownerAccountId: ownerAccountId,
        name: cleanPlotName,
        commodity: commodity,
        areaM2: areaM2,
        plantingYear: plantingYear,
        alreadyProducing: alreadyProducing,
        maxIdleDays: maxIdleDays,
        maxRemitDays: maxRemitDays,
        status: PlotStatus.active,
        lat: lat,
        lng: lng,
        collectionLat: collectionLat,
        collectionLng: collectionLng,
        createdAt: now,
      );

      tenancy = Tenancy(
        id: tenancyId,
        plotId: plotId,
        workerAccountId: workerAccountId,
        workerName: cleanWorkerName,
        areaM2: areaM2,
        wageMode: wageMode,
        paymentMethod: paymentMethod,
        startDateYmd: effectiveStartYmd,
        status: tenancyStatus,
        createdAt: now,
      );

      rule = ShareRule(
        id: ruleId,
        plotId: plotId,
        tenancyId: tenancyId,
        ownerShareBp: effectiveShareBp,
        effectiveFromYmd: effectiveStartYmd,
        ownerApprovedAt: now,
        workerApprovedAt: workerApprovedAt,
        workerAgreementMethod: agreementMethod,
        agreementPhotoPath: cleanPhotoPath,
        createdAt: now,
      );
    });

    return PlotRegistrationResult(
      plot: plot,
      tenancy: tenancy,
      shareRule: rule,
      plotCode: code,
      inviteRawToken: rawToken,
      inviteUrl: inviteUrl,
    );
  }

  /// Adds another worker tenancy (with its own share rule & code/invite) to an
  /// existing plot ("Beberapa penggarap dalam satu lahan", `UC-15`).
  Future<({Tenancy tenancy, ShareRule shareRule, PlotCode? plotCode, String? inviteRawToken, String? inviteUrl})>
      addTenancyToPlot({
    required String plotId,
    required String ownerAccountId,
    required String deviceCode,
    required WorkerSetupMode workerSetupMode,
    required String workerName,
    int? areaM2,
    WageMode wageMode = WageMode.shareCrop,
    int? ownerShareBp,
    SharePaymentMethod paymentMethod = SharePaymentMethod.viaWorker,
    String? agreementPhotoPath,
    String? startDateYmd,
    String? shareRuleId,
    Random? random,
  }) async {
    final cleanWorkerName = workerName.trim();
    if (cleanWorkerName.isEmpty) {
      throw ArgumentError('Nama penggarap wajib diisi');
    }

    final int effectiveShareBp;
    if (workerSetupMode == WorkerSetupMode.self || wageMode == WageMode.wage) {
      effectiveShareBp = shareFullOwnerBp;
    } else {
      if (ownerShareBp == null || ownerShareBp < 0 || ownerShareBp > 10000) {
        throw ArgumentError('Persentase bagi hasil wajib diisi (0–100%)');
      }
      effectiveShareBp = ownerShareBp;
    }

    final now = _clock.nowIsoUtc();
    final effectiveStartYmd = startDateYmd ?? _todayYmd();
    final tenancyId = _idGenerator.nextId();
    final ruleId = shareRuleId ?? _idGenerator.nextId();
    final isWaiting = workerSetupMode == WorkerSetupMode.withApp;
    final tenancyStatus =
        isWaiting ? TenancyStatus.waiting : TenancyStatus.active;
    final workerAccountId =
        workerSetupMode == WorkerSetupMode.self ? ownerAccountId : null;
    final workerApprovedAt = isWaiting ? null : now;
    final agreementMethod = switch (workerSetupMode) {
      WorkerSetupMode.self => AgreementMethod.app,
      WorkerSetupMode.noPhone => AgreementMethod.paper,
      WorkerSetupMode.withApp => null,
    };
    final cleanPhotoPath =
        agreementPhotoPath?.trim().isEmpty ?? true
            ? null
            : agreementPhotoPath!.trim();

    PlotCode? code;
    String? rawToken;
    String? inviteUrl;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO garapan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, penggarap_akun_id, nama_penggarap, luas_m2,
          cara_upah, cara_bayar, batas_kasbon, mulai,
          diajukan_berhenti_pada, berhenti, status, cara_berhenti
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, NULL, NULL, ?, NULL)
        ''',
        [
          tenancyId,
          now,
          ownerAccountId,
          deviceCode,
          plotId,
          workerAccountId,
          cleanWorkerName,
          areaM2,
          wageMode.dbValue,
          paymentMethod.dbValue,
          effectiveStartYmd,
          tenancyStatus.dbValue,
        ],
      );

      await tx.execute(
        '''
        INSERT INTO aturan_bagi (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, bagian_pemilik_bp, berlaku_dari,
          disetujui_pemilik_pada, disetujui_penggarap_pada,
          cara_setuju_penggarap, foto_persetujuan_path
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          ruleId,
          now,
          ownerAccountId,
          deviceCode,
          plotId,
          tenancyId,
          effectiveShareBp,
          effectiveStartYmd,
          now,
          workerApprovedAt,
          agreementMethod?.dbValue,
          cleanPhotoPath,
        ],
      );

      if (isWaiting) {
        final inv = await _insertWorkerInvitation(
          tx,
          tenancyId: tenancyId,
          actorAccountId: ownerAccountId,
          deviceCode: deviceCode,
          nowIso: now,
          random: random,
        );
        rawToken = inv.rawToken;
        inviteUrl = inv.inviteUrl;
      } else {
        code = await _issueUniquePlotCode(
          tx,
          plotId: plotId,
          tenancyId: tenancyId,
          actorAccountId: ownerAccountId,
          deviceCode: deviceCode,
          nowIso: now,
          random: random,
        );
      }
    });

    return (
      tenancy: Tenancy(
        id: tenancyId,
        plotId: plotId,
        workerAccountId: workerAccountId,
        workerName: cleanWorkerName,
        areaM2: areaM2,
        wageMode: wageMode,
        paymentMethod: paymentMethod,
        startDateYmd: effectiveStartYmd,
        status: tenancyStatus,
        createdAt: now,
      ),
      shareRule: ShareRule(
        id: ruleId,
        plotId: plotId,
        tenancyId: tenancyId,
        ownerShareBp: effectiveShareBp,
        effectiveFromYmd: effectiveStartYmd,
        ownerApprovedAt: now,
        workerApprovedAt: workerApprovedAt,
        workerAgreementMethod: agreementMethod,
        agreementPhotoPath: cleanPhotoPath,
        createdAt: now,
      ),
      plotCode: code,
      inviteRawToken: rawToken,
      inviteUrl: inviteUrl,
    );
  }

  /// Worker agrees to a pending tenancy (`UC-15`, K2, K5):
  /// - Links `penggarap_akun_id` and activates `garapan`
  /// - Marks the initial `aturan_bagi` as approved by worker (`aplikasi`)
  /// - Issues a random `kode_lahan` if none is active yet
  /// - Never touches any other `garapan` rows belonging to the worker (`K5`)
  Future<PlotCode> acceptWorkerTenancy({
    required String tenancyId,
    required String workerAccountId,
    required String deviceCode,
    Random? random,
  }) async {
    final now = _clock.nowIsoUtc();
    late PlotCode issuedCode;

    await _db.writeTransaction((tx) async {
      final row = await tx.getOptional(
        'SELECT id, lahan_id, penggarap_akun_id, status FROM garapan WHERE id = ?',
        [tenancyId],
      );
      if (row == null) {
        throw StateError('Garapan tidak ditemukan: $tenancyId');
      }
      final existingWorker = row['penggarap_akun_id'] as String?;
      if (existingWorker != null &&
          existingWorker.isNotEmpty &&
          existingWorker != workerAccountId) {
        throw StateError('Garapan ini sudah terhubung dengan akun penggarap lain.');
      }
      final plotId = row['lahan_id'] as String;

      await tx.execute(
        '''
        UPDATE garapan
        SET penggarap_akun_id = ?,
            status = 'aktif'
        WHERE id = ?
        ''',
        [workerAccountId, tenancyId],
      );

      await tx.execute(
        '''
        UPDATE aturan_bagi
        SET disetujui_penggarap_pada = COALESCE(disetujui_penggarap_pada, ?),
            cara_setuju_penggarap = COALESCE(cara_setuju_penggarap, 'aplikasi')
        WHERE garapan_id = ?
          AND disetujui_penggarap_pada IS NULL
        ''',
        [now, tenancyId],
      );

      final existingCode = await tx.getOptional(
        '''
        SELECT id, lahan_id, garapan_id, kode, aktif, dimatikan_pada, dibuat_pada
        FROM kode_lahan
        WHERE garapan_id = ? AND aktif = 1
        LIMIT 1
        ''',
        [tenancyId],
      );
      if (existingCode != null) {
        issuedCode = _mapPlotCode(existingCode);
      } else {
        issuedCode = await _issueUniquePlotCode(
          tx,
          plotId: plotId,
          tenancyId: tenancyId,
          actorAccountId: workerAccountId,
          deviceCode: deviceCode,
          nowIso: now,
          random: random,
        );
      }
    });

    return issuedCode;
  }

  /// Worker rejects the invitation (`UC-15`): tenancy remains `menunggu` (no
  /// `kode_lahan` issued) and owner receives a notification in `pemberitahuan`.
  Future<void> rejectWorkerTenancy({
    required String tenancyId,
    required String workerAccountId,
    required String deviceCode,
    String? reason,
  }) async {
    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      final row = await tx.getOptional(
        '''
        SELECT g.id, g.lahan_id, g.nama_penggarap, l.pemilik_akun_id, l.nama AS lahan_nama
        FROM garapan g
        JOIN lahan l ON l.id = g.lahan_id
        WHERE g.id = ?
        ''',
        [tenancyId],
      );
      if (row == null) return;

      final ownerAccountId = row['pemilik_akun_id'] as String;
      final plotName = row['lahan_nama'] as String;
      final workerName = row['nama_penggarap'] as String;
      final body = (reason != null && reason.trim().isNotEmpty)
          ? '$workerName menolak undangan $plotName: ${reason.trim()}'
          : '$workerName menolak undangan $plotName.';

      await tx.execute(
        '''
        INSERT INTO pemberitahuan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          akun_id, jenis, judul, isi, rute, dibaca_pada
        ) VALUES (?, ?, ?, ?, ?, 'undangan_penggarap_ditolak', ?, ?, ?, NULL)
        ''',
        [
          _idGenerator.nextId(),
          now,
          workerAccountId,
          deviceCode,
          ownerAccountId,
          'Undangan penggarap ditolak',
          body,
          '/owner',
        ],
      );
    });
  }

  /// Proposes a new `aturan_bagi` (`UC-15`, K3). Only the proposer's approval
  /// timestamp is stamped; the previous mutually approved rule stays active
  /// until the other party also approves!
  Future<ShareRule> proposeShareRuleChange({
    required String plotId,
    required String tenancyId,
    required int newOwnerShareBp,
    required String effectiveFromYmd,
    required bool proposedByOwner,
    required String actorAccountId,
    required String deviceCode,
    AgreementMethod? paperAgreementMethod,
    String? agreementPhotoPath,
    String? shareRuleId,
  }) async {
    if (newOwnerShareBp < 0 || newOwnerShareBp > 10000) {
      throw RangeError.range(newOwnerShareBp, 0, 10000, 'newOwnerShareBp');
    }

    final now = _clock.nowIsoUtc();
    final ruleId = shareRuleId ?? _idGenerator.nextId();
    final ownerApproved = proposedByOwner ? now : null;
    // If owner records a paper-signed agreement for a worker without phone,
    // both timestamps are stamped with `cara_setuju_penggarap = 'kertas'`.
    final isPaperMutual =
        proposedByOwner && paperAgreementMethod == AgreementMethod.paper;
    final workerApproved =
        (!proposedByOwner || isPaperMutual) ? now : null;
    final method = isPaperMutual
        ? AgreementMethod.paper
        : (!proposedByOwner ? AgreementMethod.app : null);
    final cleanPhoto =
        agreementPhotoPath?.trim().isEmpty ?? true
            ? null
            : agreementPhotoPath!.trim();

    await _db.writeTransaction((tx) async {
      await tx.execute(
      '''
      INSERT INTO aturan_bagi (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, garapan_id, bagian_pemilik_bp, berlaku_dari,
        disetujui_pemilik_pada, disetujui_penggarap_pada,
        cara_setuju_penggarap, foto_persetujuan_path
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        ruleId,
        now,
        actorAccountId,
        deviceCode,
        plotId,
        tenancyId,
        newOwnerShareBp,
        effectiveFromYmd,
        ownerApproved,
        workerApproved,
        method?.dbValue,
        cleanPhoto,
      ],
      );
      if (!isPaperMutual) {
        await _notifyTenancyCounterpart(
          tx,
          tenancyId: tenancyId,
          toOwner: !proposedByOwner,
          type: 'bagi_hasil_diusulkan',
          title: 'Bagi hasil baru diusulkan',
          body: (_, plotName) =>
              'Ada usulan bagi hasil baru untuk $plotName. '
              'Buka aplikasi untuk memeriksanya.',
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          nowIso: now,
        );
      }
    });

    return ShareRule(
      id: ruleId,
      plotId: plotId,
      tenancyId: tenancyId,
      ownerShareBp: newOwnerShareBp,
      effectiveFromYmd: effectiveFromYmd,
      ownerApprovedAt: ownerApproved,
      workerApprovedAt: workerApproved,
      workerAgreementMethod: method,
      agreementPhotoPath: cleanPhoto,
      createdAt: now,
    );
  }

  /// Tells the owner that the worker does not agree yet. The proposal stays
  /// open and the previous rule stays in force (`UC-15`, K3).
  Future<void> declineShareRuleChange({
    required String tenancyId,
    required String workerAccountId,
    required String deviceCode,
  }) => _db.writeTransaction(
    (tx) => _notifyTenancyCounterpart(
      tx,
      tenancyId: tenancyId,
      toOwner: true,
      type: 'bagi_hasil_belum_disetujui',
      title: 'Bagi hasil baru belum disetujui',
      body: (workerName, plotName) =>
          '$workerName belum setuju bagi hasil baru untuk $plotName. '
          'Aturan lama tetap berlaku.',
      actorAccountId: workerAccountId,
      deviceCode: deviceCode,
      nowIso: _clock.nowIsoUtc(),
    ),
  );

  Future<void> _notifyTenancyCounterpart(
    SqliteWriteContext tx, {
    required String tenancyId,
    required bool toOwner,
    required String type,
    required String title,
    required String Function(String workerName, String plotName) body,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) async {
    final row = await tx.getOptional(
      '''
      SELECT g.nama_penggarap, g.penggarap_akun_id, l.pemilik_akun_id, l.nama
      FROM garapan g
      JOIN lahan l ON l.id = g.lahan_id
      WHERE g.id = ?
      ''',
      [tenancyId],
    );
    final recipient =
        row?[toOwner ? 'pemilik_akun_id' : 'penggarap_akun_id'] as String?;
    if (row == null || recipient == null || recipient == actorAccountId) return;
    await tx.execute(
      '''
      INSERT INTO pemberitahuan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        akun_id, jenis, judul, isi, rute, dibaca_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL)
      ''',
      [
        _idGenerator.nextId(),
        nowIso,
        actorAccountId,
        deviceCode,
        recipient,
        type,
        title,
        body(row['nama_penggarap'] as String, row['nama'] as String),
        toOwner ? '/owner' : '/worker',
      ],
    );
  }

  /// Counter-approves a pending `aturan_bagi` by the other party (`UC-15`, K3).
  Future<void> approveShareRuleChange({
    required String shareRuleId,
    required bool approvedByOwner,
    AgreementMethod workerMethod = AgreementMethod.app,
    String? agreementPhotoPath,
  }) async {
    final now = _clock.nowIsoUtc();
    if (approvedByOwner) {
      await _db.execute(
        '''
        UPDATE aturan_bagi
        SET disetujui_pemilik_pada = COALESCE(disetujui_pemilik_pada, ?)
        WHERE id = ?
        ''',
        [now, shareRuleId],
      );
    } else {
      final cleanPhoto =
          agreementPhotoPath?.trim().isEmpty ?? true
              ? null
              : agreementPhotoPath!.trim();
      await _db.execute(
        '''
        UPDATE aturan_bagi
        SET disetujui_penggarap_pada = COALESCE(disetujui_penggarap_pada, ?),
            cara_setuju_penggarap = COALESCE(cara_setuju_penggarap, ?),
            foto_persetujuan_path = COALESCE(?, foto_persetujuan_path)
        WHERE id = ?
        ''',
        [now, workerMethod.dbValue, cleanPhoto, shareRuleId],
      );
    }
  }

  /// Updates plot area in m² starting from [effectiveYearMonth] (`YYYY-MM`)
  /// and records the old/new values in `riwayat_perubahan` so past months'
  /// fair yields remain unchanged (`UC-15-T7`, K9).
  Future<void> updatePlotArea({
    required String plotId,
    required int newAreaM2,
    required String effectiveYearMonth,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (newAreaM2 <= 0) {
      throw ArgumentError.value(newAreaM2, 'newAreaM2', 'Luas harus > 0 m²');
    }
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Alasan perubahan luas wajib diisi');
    }

    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      final row = await tx.getOptional(
        'SELECT luas_m2 FROM lahan WHERE id = ?',
        [plotId],
      );
      if (row == null) throw StateError('Lahan tidak ditemukan: $plotId');
      final oldAreaM2 = row['luas_m2'] as int;

      await tx.execute(
        'UPDATE lahan SET luas_m2 = ? WHERE id = ?',
        [newAreaM2, plotId],
      );

      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, lahan_id, tabel, baris_id, kolom,
          nilai_lama, nilai_baru, alasan
        ) VALUES (?, ?, ?, ?, NULL, ?, 'lahan', ?, 'luas_m2', ?, ?, ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          plotId,
          plotId,
          '$oldAreaM2',
          '$newAreaM2@$effectiveYearMonth',
          cleanReason,
        ],
      );
    });
  }

  /// Reads all historical `luas_m2` changes for [plotId] (`K9`).
  Future<List<AreaChangeRecord>> listPlotAreaChanges(String plotId) async {
    final rows = await _db.getAll(
      '''
      SELECT nilai_lama, nilai_baru, dibuat_pada
      FROM riwayat_perubahan
      WHERE lahan_id = ? AND tabel = 'lahan' AND baris_id = ? AND kolom = 'luas_m2'
      ORDER BY dibuat_pada ASC
      ''',
      [plotId, plotId],
    );
    return rows.map((r) {
      final oldArea = int.tryParse('${r['nilai_lama']}') ?? 0;
      final rawNew = '${r['nilai_baru'] ?? ''}';
      final parts = rawNew.split('@');
      final newArea = int.tryParse(parts.first) ?? oldArea;
      final createdAt = (r['dibuat_pada'] as String?) ?? '';
      final effectiveYm = parts.length > 1
          ? parts[1]
          : (createdAt.length >= 7 ? createdAt.substring(0, 7) : '');
      return AreaChangeRecord(
        oldAreaM2: oldArea,
        newAreaM2: newArea,
        effectiveYearMonth: effectiveYm,
        changedAt: createdAt,
      );
    }).toList(growable: false);
  }

  /// Updates the optional collection / weighing point (`lat_kumpul`,
  /// `lng_kumpul`) so photos taken there aren't flagged as far from the plot
  /// (`UC-15-T7`).
  Future<void> updateCollectionPoint({
    required String plotId,
    required double? collectionLat,
    required double? collectionLng,
  }) async {
    await _db.execute(
      'UPDATE lahan SET lat_kumpul = ?, lng_kumpul = ? WHERE id = ?',
      [collectionLat, collectionLng, plotId],
    );
  }

  /// "Lepaskan akun" (`UC-15-T7`): unlinks `penggarap_akun_id` on the SAME
  /// `garapan` (does NOT create a new `garapan`), logs the change in
  /// `riwayat_perubahan`, and issues a fresh single-use invitation so the
  /// correct account can take over seamlessly.
  ///
  /// Also handles inviting a previously no-phone worker once they get an
  /// account — again on the SAME existing `garapan`!
  Future<({String rawToken, String inviteUrl})> detachWorkerAccountAndReinvite({
    required String tenancyId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
    Random? random,
  }) async {
    final now = _clock.nowIsoUtc();
    late ({String rawToken, String inviteUrl}) invite;

    await _db.writeTransaction((tx) async {
      final row = await tx.getOptional(
        'SELECT lahan_id, penggarap_akun_id FROM garapan WHERE id = ?',
        [tenancyId],
      );
      if (row == null) throw StateError('Garapan tidak ditemukan: $tenancyId');

      final plotId = row['lahan_id'] as String;
      final oldAccountId = row['penggarap_akun_id'] as String?;

      // Clear `penggarap_akun_id` on the SAME garapan row!
      await tx.execute(
        'UPDATE garapan SET penggarap_akun_id = NULL WHERE id = ?',
        [tenancyId],
      );

      // Invalidate any previous unused invitation for this tenancy.
      await tx.execute(
        '''
        UPDATE undangan
        SET kedaluwarsa_pada = ?
        WHERE jenis = 'penggarap'
          AND target_id = ?
          AND diterima_pada IS NULL
        ''',
        [now, tenancyId],
      );

      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, lahan_id, tabel, baris_id, kolom,
          nilai_lama, nilai_baru, alasan
        ) VALUES (?, ?, ?, ?, NULL, ?, 'garapan', ?, 'penggarap_akun_id', ?, NULL, ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          oldAccountId,
          reason.trim().isEmpty ? 'Lepaskan akun penggarap' : reason.trim(),
        ],
      );

      invite = await _insertWorkerInvitation(
        tx,
        tenancyId: tenancyId,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
        random: random,
      );
    });

    return invite;
  }

  /// Lists all plots owned by [ownerAccountId] with their tenancies, share
  /// rules, and active codes. Never mixes in plots owned by others (`K5`).
  Future<List<PlotDetail>> listOwnerPlots(String ownerAccountId) async {
    final plotRows = await _db.getAll(
      '''
      SELECT *
      FROM lahan
      WHERE pemilik_akun_id = ?
      ORDER BY dibuat_pada ASC
      ''',
      [ownerAccountId],
    );

    final todayYmd = _todayYmd();
    final result = <PlotDetail>[];
    for (final pRow in plotRows) {
      final plot = _mapPlot(pRow);
      final tenancyRows = await _db.getAll(
        'SELECT * FROM garapan WHERE lahan_id = ? ORDER BY dibuat_pada ASC',
        [plot.id],
      );
      final tenancies = <TenancyDetail>[];
      for (final tRow in tenancyRows) {
        final tenancy = _mapTenancy(tRow);
        final ruleRows = await _db.getAll(
          'SELECT * FROM aturan_bagi WHERE garapan_id = ? ORDER BY berlaku_dari ASC, dibuat_pada ASC',
          [tenancy.id],
        );
        final rules = ruleRows.map(_mapShareRule).toList(growable: false);
        final activeRule =
            selectActiveShareRule(rules, targetDateYmd: todayYmd);
        final pendingRules = rules.where((r) => !r.isApprovedByBoth).toList();
        final codeRow = await _db.getOptional(
          'SELECT * FROM kode_lahan WHERE garapan_id = ? AND aktif = 1 LIMIT 1',
          [tenancy.id],
        );
        tenancies.add(
          TenancyDetail(
            tenancy: tenancy,
            shareRules: rules,
            activeCode: codeRow == null ? null : _mapPlotCode(codeRow),
            activeRule: activeRule,
            pendingRule: pendingRules.isEmpty ? null : pendingRules.last,
          ),
        );
      }
      result.add(PlotDetail(plot: plot, tenancies: tenancies));
    }
    return result;
  }

  /// Lists all tenancies where [workerAccountId] is the worker (`K5`, dual-role
  /// separation).
  Future<List<WorkerTenancyOverview>> listWorkerTenancies(
    String workerAccountId,
  ) async {
    final rows = await _db.getAll(
      '''
      SELECT g.*
      FROM garapan g
      WHERE g.penggarap_akun_id = ?
      ORDER BY g.dibuat_pada ASC
      ''',
      [workerAccountId],
    );

    final todayYmd = _todayYmd();
    final result = <WorkerTenancyOverview>[];
    for (final tRow in rows) {
      final tenancy = _mapTenancy(tRow);
      final pRow = await _db.getOptional(
        'SELECT * FROM lahan WHERE id = ?',
        [tenancy.plotId],
      );
      if (pRow == null) continue;
      final plot = _mapPlot(pRow);
      final ruleRows = await _db.getAll(
        'SELECT * FROM aturan_bagi WHERE garapan_id = ? ORDER BY berlaku_dari ASC, dibuat_pada ASC',
        [tenancy.id],
      );
      final rules = ruleRows.map(_mapShareRule).toList(growable: false);
      final activeRule = selectActiveShareRule(rules, targetDateYmd: todayYmd);
      final pendingRules = rules.where((r) => !r.isApprovedByBoth).toList();
      final codeRow = await _db.getOptional(
        'SELECT * FROM kode_lahan WHERE garapan_id = ? AND aktif = 1 LIMIT 1',
        [tenancy.id],
      );
      result.add(
        WorkerTenancyOverview(
          plot: plot,
          tenancy: tenancy,
          activeRule: activeRule,
          pendingRule: pendingRules.isEmpty ? null : pendingRules.last,
          activeCode: codeRow == null ? null : _mapPlotCode(codeRow),
        ),
      );
    }
    return result;
  }

  /// Fetches a single tenancy overview by [tenancyId] (used by
  /// `WorkerAgreementScreen` before the worker has agreed).
  Future<WorkerTenancyOverview?> getTenancyOverview(String tenancyId) async {
    final tRow = await _db.getOptional(
      'SELECT * FROM garapan WHERE id = ?',
      [tenancyId],
    );
    if (tRow == null) return null;
    final tenancy = _mapTenancy(tRow);
    final pRow = await _db.getOptional(
      'SELECT * FROM lahan WHERE id = ?',
      [tenancy.plotId],
    );
    if (pRow == null) return null;
    final plot = _mapPlot(pRow);
    final ruleRows = await _db.getAll(
      'SELECT * FROM aturan_bagi WHERE garapan_id = ? ORDER BY berlaku_dari ASC, dibuat_pada ASC',
      [tenancy.id],
    );
    final rules = ruleRows.map(_mapShareRule).toList(growable: false);
    final activeRule =
        selectActiveShareRule(rules, targetDateYmd: _todayYmd());
    final pendingRules = rules.where((r) => !r.isApprovedByBoth).toList();
    final codeRow = await _db.getOptional(
      'SELECT * FROM kode_lahan WHERE garapan_id = ? AND aktif = 1 LIMIT 1',
      [tenancy.id],
    );
    return WorkerTenancyOverview(
      plot: plot,
      tenancy: tenancy,
      activeRule: activeRule,
      pendingRule: pendingRules.isEmpty ? null : pendingRules.last,
      activeCode: codeRow == null ? null : _mapPlotCode(codeRow),
    );
  }

  /// Lists distinct workers previously registered on [ownerAccountId]'s plots
  /// so they can be picked quickly when adding another plot (`UC-15`, K6).
  Future<List<KnownWorkerOption>> listKnownWorkers(String ownerAccountId) async {
    final rows = await _db.getAll(
      '''
      SELECT DISTINCT g.penggarap_akun_id, g.nama_penggarap
      FROM garapan g
      JOIN lahan l ON l.id = g.lahan_id
      WHERE l.pemilik_akun_id = ?
        AND (g.penggarap_akun_id IS NULL OR g.penggarap_akun_id != ?)
      ORDER BY g.nama_penggarap ASC
      ''',
      [ownerAccountId, ownerAccountId],
    );
    return rows
        .map(
          (r) => KnownWorkerOption(
            workerAccountId: r['penggarap_akun_id'] as String?,
            workerName: r['nama_penggarap'] as String,
          ),
        )
        .toList(growable: false);
  }

  /// Looks up an active plot code by [tenancyId] (`K2`).
  Future<PlotCode?> getActivePlotCode(String tenancyId) async {
    final row = await _db.getOptional(
      'SELECT * FROM kode_lahan WHERE garapan_id = ? AND aktif = 1 LIMIT 1',
      [tenancyId],
    );
    return row == null ? null : _mapPlotCode(row);
  }

  Future<({String rawToken, String inviteUrl})> _insertWorkerInvitation(
    SqliteWriteContext tx, {
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
    Random? random,
  }) async {
    final rawToken = generateWorkerInviteToken(random: random);
    final tokenHash = hashWorkerInviteToken(rawToken);
    final expiresAt = _clock
        .nowUtc()
        .add(const Duration(days: 7))
        .toIso8601String();

    await tx.execute(
      '''
      INSERT INTO undangan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        jenis, target_id, token_hash, kedaluwarsa_pada, diterima_pada
      ) VALUES (?, ?, ?, ?, 'penggarap', ?, ?, ?, NULL)
      ''',
      [
        _idGenerator.nextId(),
        nowIso,
        actorAccountId,
        deviceCode,
        tenancyId,
        tokenHash,
        expiresAt,
      ],
    );

    return (
      rawToken: rawToken,
      inviteUrl: buildWorkerInviteUrl(rawToken: rawToken),
    );
  }

  Future<PlotCode> _issueUniquePlotCode(
    SqliteWriteContext tx, {
    required String plotId,
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
    Random? random,
  }) async {
    String candidate = '';
    for (var attempt = 0; attempt < 20; attempt++) {
      candidate = generatePlotCode(length: 8, random: random);
      final clash = await tx.getOptional(
        'SELECT id FROM kode_lahan WHERE kode = ? LIMIT 1',
        [candidate],
      );
      if (clash == null) break;
    }

    final id = _idGenerator.nextId();
    await tx.execute(
      '''
      INSERT INTO kode_lahan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, garapan_id, kode, aktif, dimatikan_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, 1, NULL)
      ''',
      [
        id,
        nowIso,
        actorAccountId,
        deviceCode,
        plotId,
        tenancyId,
        candidate,
      ],
    );

    return PlotCode(
      id: id,
      plotId: plotId,
      tenancyId: tenancyId,
      code: candidate,
      active: true,
      createdAt: nowIso,
    );
  }

  Plot _mapPlot(Map<String, dynamic> r) {
    return Plot(
      id: r['id'] as String,
      ownerAccountId: r['pemilik_akun_id'] as String,
      name: r['nama'] as String,
      commodity: PlotCommodity.fromDbValue(r['komoditas'] as String),
      areaM2: (r['luas_m2'] as int?) ?? 0,
      plantingYear: r['tahun_tanam'] as int?,
      alreadyProducing: ((r['sudah_menghasilkan'] as int?) ?? 1) == 1,
      maxIdleDays: (r['batas_hari_kosong'] as int?) ?? defaultMaxIdleDays,
      maxRemitDays: (r['batas_hari_setor'] as int?) ?? defaultMaxRemitDays,
      status: PlotStatus.fromDbValue(r['status'] as String),
      restingUntilYmd: r['istirahat_sampai'] as String?,
      lat: (r['lat'] as num?)?.toDouble(),
      lng: (r['lng'] as num?)?.toDouble(),
      collectionLat: (r['lat_kumpul'] as num?)?.toDouble(),
      collectionLng: (r['lng_kumpul'] as num?)?.toDouble(),
      createdAt: (r['dibuat_pada'] as String?) ?? '',
    );
  }

  Tenancy _mapTenancy(Map<String, dynamic> r) {
    return Tenancy(
      id: r['id'] as String,
      plotId: r['lahan_id'] as String,
      workerAccountId: r['penggarap_akun_id'] as String?,
      workerName: r['nama_penggarap'] as String,
      areaM2: r['luas_m2'] as int?,
      wageMode: WageMode.fromDbValue(r['cara_upah'] as String),
      paymentMethod: SharePaymentMethod.fromDbValue(r['cara_bayar'] as String),
      maxCashAdvanceRupiah: r['batas_kasbon'] as int?,
      startDateYmd: r['mulai'] as String,
      stopRequestedAt: r['diajukan_berhenti_pada'] as String?,
      stopDateYmd: r['berhenti'] as String?,
      status: TenancyStatus.fromDbValue(r['status'] as String),
      stopReason: r['cara_berhenti'] as String?,
      createdAt: (r['dibuat_pada'] as String?) ?? '',
    );
  }

  ShareRule _mapShareRule(Map<String, dynamic> r) {
    return ShareRule(
      id: r['id'] as String,
      plotId: r['lahan_id'] as String,
      tenancyId: r['garapan_id'] as String,
      ownerShareBp: (r['bagian_pemilik_bp'] as int?) ?? 0,
      effectiveFromYmd: r['berlaku_dari'] as String,
      ownerApprovedAt: r['disetujui_pemilik_pada'] as String?,
      workerApprovedAt: r['disetujui_penggarap_pada'] as String?,
      workerAgreementMethod:
          AgreementMethod.fromDbValue(r['cara_setuju_penggarap'] as String?),
      agreementPhotoPath: r['foto_persetujuan_path'] as String?,
      createdAt: (r['dibuat_pada'] as String?) ?? '',
    );
  }

  PlotCode _mapPlotCode(Map<String, dynamic> r) {
    return PlotCode(
      id: r['id'] as String,
      plotId: r['lahan_id'] as String,
      tenancyId: r['garapan_id'] as String,
      code: r['kode'] as String,
      active: ((r['aktif'] as int?) ?? 0) == 1,
      disabledAt: r['dimatikan_pada'] as String?,
      createdAt: (r['dibuat_pada'] as String?) ?? '',
    );
  }
}

final plotRepositoryProvider = Provider<PlotRepository>((ref) {
  return PlotRepository(
    db: ref.watch(databaseProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
  );
});
