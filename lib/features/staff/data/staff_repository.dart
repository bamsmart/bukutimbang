import 'dart:convert';
import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/staff/domain/staff_models.dart';
import 'package:bukutimbang/features/staff/domain/staff_reports.dart';
import 'package:bukutimbang/features/staff/domain/staff_security.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:powersync/powersync.dart';

/// Repository for weighing staff (`peran_pengguna`), staff invitations
/// (`undangan` with `jenis = 'petugas'`), staff correction reports, device
/// 7-day offline sync freshness (`perangkat`), and scale calibration
/// (`tera_timbangan` logged in `riwayat_perubahan` for `bisnis`).
class StaffRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final StaffOfflineGuard _offlineGuard;
  final StaffCorrectionCalculator _correctionCalculator;
  final ScaleCalibrationEvaluator _calibrationEvaluator;

  const StaffRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
    StaffOfflineGuard offlineGuard = const StaffOfflineGuard(),
    StaffCorrectionCalculator correctionCalculator =
        const StaffCorrectionCalculator(),
    ScaleCalibrationEvaluator calibrationEvaluator =
        const ScaleCalibrationEvaluator(),
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator,
       _offlineGuard = offlineGuard,
       _correctionCalculator = correctionCalculator,
       _calibrationEvaluator = calibrationEvaluator;

  /// Resolves the active role of [accountId] within [businessId].
  Future<BusinessRole> resolveRoleForBusiness({
    required String businessId,
    required String accountId,
  }) async {
    final ownerRow = await _db.getOptional(
      'SELECT id FROM bisnis WHERE id = ? AND pemilik_akun_id = ?',
      [businessId, accountId],
    );
    if (ownerRow != null) return BusinessRole.owner;

    final roleRow = await _db.getOptional(
      '''
      SELECT peran FROM peran_pengguna
      WHERE bisnis_id = ? AND akun_id = ?
      LIMIT 1
      ''',
      [businessId, accountId],
    );
    return BusinessRole.fromDbValue(roleRow?['peran'] as String?);
  }

  /// Creates a 7-day single-use staff invitation (`jenis = 'petugas'`) and
  /// logs invitee metadata in `riwayat_perubahan` in a single transaction.
  Future<CreatedInvitation> createStaffInvitation({
    required String businessId,
    required String inviteeName,
    String? whatsappNumber,
    required String actorAccountId,
    required String deviceCode,
    String baseWebUrl = defaultWebNotaBaseUrl,
  }) async {
    final cleanName = inviteeName.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(inviteeName, 'inviteeName', 'Name required');
    }
    final cleanWa = normalizeWhatsappNumber(whatsappNumber);

    final rawToken = generateInvitationToken();
    final tokenHash = hashInvitationToken(rawToken);
    final nowUtc = _clock.nowUtc();
    final nowIso = nowUtc.toIso8601String();
    final expiresIso = nowUtc.add(invitationValidityDuration).toIso8601String();
    final inviteId = _idGenerator.nextId();
    final auditId = _idGenerator.nextId();

    final metadataJson = jsonEncode({
      'invitation_id': inviteId,
      'nama': cleanName,
      'nomor_wa': cleanWa,
    });

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO undangan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          jenis, target_id, token_hash, kedaluwarsa_pada, diterima_pada
        ) VALUES (?, ?, ?, ?, 'petugas', ?, ?, ?, NULL)
        ''',
        [
          inviteId,
          nowIso,
          actorAccountId,
          deviceCode,
          businessId,
          tokenHash,
          expiresIso,
        ],
      );

      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, lahan_id, tabel, baris_id, kolom,
          nilai_lama, nilai_baru, alasan
        ) VALUES (?, ?, ?, ?, ?, NULL, 'peran_pengguna', ?, 'undangan_petugas', NULL, ?, NULL)
        ''',
        [
          auditId,
          nowIso,
          actorAccountId,
          deviceCode,
          businessId,
          inviteId,
          metadataJson,
        ],
      );
    });

    final record = InvitationRecord(
      id: inviteId,
      kind: InvitationKind.staff,
      targetId: businessId,
      tokenHash: tokenHash,
      expiresAt: expiresIso,
    );

    return CreatedInvitation(
      record: record,
      rawToken: rawToken,
      inviteUrl: buildInvitationUrl(baseWebUrl: baseWebUrl, rawToken: rawToken),
    );
  }

  /// Registers an active staff member directly in local SQLite (used when
  /// accepting an invite or during offline tests/sync).
  Future<StaffMember> addActiveStaff({
    required String businessId,
    required String staffAccountId,
    required String staffName,
    String? whatsappNumber,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final nowIso = _clock.nowIsoUtc();
    final roleId = _idGenerator.nextId();
    final cleanName = staffName.trim();
    final cleanWa = normalizeWhatsappNumber(whatsappNumber);

    await _db.writeTransaction((tx) async {
      // Ensure account display name exists locally if not yet synced.
      final existingAcc = await tx.getOptional(
        'SELECT id FROM akun WHERE id = ?',
        [staffAccountId],
      );
      if (existingAcc == null) {
        await tx.execute(
          '''
          INSERT INTO akun (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            nama, nomor_wa, kontak_pemulihan,
            persetujuan_versi, persetujuan_pada, dihapus_pada
          ) VALUES (?, ?, ?, ?, ?, ?, NULL, NULL, NULL, NULL)
          ''',
          [
            staffAccountId,
            nowIso,
            actorAccountId,
            deviceCode,
            cleanName,
            cleanWa,
          ],
        );
      }

      await tx.execute(
        '''
        INSERT INTO peran_pengguna (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, akun_id, peran
        ) VALUES (?, ?, ?, ?, ?, ?, 'petugas')
        ''',
        [
          roleId,
          nowIso,
          actorAccountId,
          deviceCode,
          businessId,
          staffAccountId,
        ],
      );
    });

    return StaffMember(
      roleRowId: roleId,
      businessId: businessId,
      accountId: staffAccountId,
      name: cleanName,
      whatsappNumber: cleanWa,
      joinedAt: nowIso,
    );
  }

  /// Lists all active staff members (`peran = 'petugas'`) for [businessId].
  Future<List<StaffMember>> listActiveStaff(String businessId) async {
    final rows = await _db.getAll(
      '''
      SELECT pp.id, pp.bisnis_id, pp.akun_id, pp.dibuat_pada,
             COALESCE(a.nama, pp.akun_id) AS nama,
             a.nomor_wa
      FROM peran_pengguna pp
      LEFT JOIN akun a ON a.id = pp.akun_id
      WHERE pp.bisnis_id = ? AND pp.peran = 'petugas'
      ORDER BY LOWER(COALESCE(a.nama, pp.akun_id)) ASC
      ''',
      [businessId],
    );

    return [
      for (final row in rows)
        StaffMember(
          roleRowId: row['id'] as String,
          businessId: row['bisnis_id'] as String,
          accountId: row['akun_id'] as String,
          name: row['nama'] as String,
          whatsappNumber: row['nomor_wa'] as String?,
          joinedAt: row['dibuat_pada'] as String,
        ),
    ];
  }

  /// Lists pending (unaccepted, non-expired) staff invitations for [businessId].
  Future<List<PendingStaffInvite>> listPendingInvitations(
    String businessId,
  ) async {
    final nowUtc = _clock.nowUtc();
    final rows = await _db.getAll(
      '''
      SELECT u.id, u.target_id, u.kedaluwarsa_pada, u.dibuat_pada,
             r.nilai_baru
      FROM undangan u
      LEFT JOIN riwayat_perubahan r
        ON r.tabel = 'peran_pengguna'
       AND r.baris_id = u.id
       AND r.kolom = 'undangan_petugas'
      WHERE u.jenis = 'petugas'
        AND u.target_id = ?
        AND u.diterima_pada IS NULL
      ORDER BY u.dibuat_pada DESC
      ''',
      [businessId],
    );

    final result = <PendingStaffInvite>[];
    for (final row in rows) {
      final expiresAt = row['kedaluwarsa_pada'] as String;
      final invite = PendingStaffInvite(
        invitationId: row['id'] as String,
        businessId: row['target_id'] as String,
        inviteeName: _extractInviteField(row['nilai_baru'] as String?, 'nama') ??
            '-',
        whatsappNumber: _extractInviteField(
          row['nilai_baru'] as String?,
          'nomor_wa',
        ),
        expiresAt: expiresAt,
        createdAt: row['dibuat_pada'] as String,
      );
      if (!invite.isExpiredAt(nowUtc)) {
        result.add(invite);
      }
    }
    return result;
  }

  /// Revokes a staff member's access by deleting their `peran_pengguna` row
  /// and logging the revocation in `riwayat_perubahan` in one transaction.
  ///
  /// When the staff member's device connects, PowerSync & RLS immediately
  /// revoke their access (`UC-26-T2`).
  Future<void> revokeStaff({
    required String businessId,
    required String staffAccountId,
    required String actorAccountId,
    required String deviceCode,
    String? reason,
  }) async {
    final nowIso = _clock.nowIsoUtc();
    final auditId = _idGenerator.nextId();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        DELETE FROM peran_pengguna
        WHERE bisnis_id = ? AND akun_id = ? AND peran = 'petugas'
        ''',
        [businessId, staffAccountId],
      );

      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, lahan_id, tabel, baris_id, kolom,
          nilai_lama, nilai_baru, alasan
        ) VALUES (?, ?, ?, ?, ?, NULL, 'peran_pengguna', ?, 'dihentikan', 'petugas', 'dihentikan', ?)
        ''',
        [
          auditId,
          nowIso,
          actorAccountId,
          deviceCode,
          businessId,
          staffAccountId,
          normalizeOptionalText(reason),
        ],
      );
    });
  }

  /// Returns a map of `accountId -> displayName` for every owner and staff
  /// member associated with [businessId] so every receipt can display the
  /// weighing officer's name (`UC-26` Alur utama #3).
  Future<Map<String, String>> loadStaffNamesByAccountId(
    String businessId,
  ) async {
    final rows = await _db.getAll(
      '''
      SELECT DISTINCT a.id, a.nama
      FROM akun a
      WHERE a.id IN (
        SELECT pemilik_akun_id FROM bisnis WHERE id = ?
        UNION
        SELECT akun_id FROM peran_pengguna WHERE bisnis_id = ?
        UNION
        SELECT dibuat_oleh FROM nota WHERE bisnis_id = ?
      )
      ''',
      [businessId, businessId, businessId],
    );

    return {
      for (final row in rows)
        row['id'] as String: (row['nama'] as String?) ?? (row['id'] as String),
    };
  }

  /// Checks whether [accountId] on [deviceCode] is still within the 7-day
  /// offline window (`UC-26-T3`, K2).
  Future<StaffOfflineCheckResult> checkOfflineWeighingAllowed({
    required String accountId,
    required String deviceCode,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT terakhir_tersambung
      FROM perangkat
      WHERE akun_id = ? AND kode_hp = ? AND dikeluarkan_pada IS NULL
      ORDER BY dibuat_pada DESC
      LIMIT 1
      ''',
      [accountId, deviceCode],
    );

    final rawSynced = row?['terakhir_tersambung'] as String?;
    final lastSyncedUtc = rawSynced != null && rawSynced.isNotEmpty
        ? DateTime.tryParse(rawSynced)?.toUtc()
        : null;

    return _offlineGuard.evaluate(
      lastSyncedUtc: lastSyncedUtc,
      nowUtc: _clock.nowUtc(),
    );
  }

  /// Updates `perangkat.terakhir_tersambung` after a successful sync.
  Future<void> recordDeviceConnected({
    required String accountId,
    required String deviceCode,
  }) async {
    final nowIso = _clock.nowIsoUtc();
    await _db.execute(
      '''
      UPDATE perangkat
      SET terakhir_tersambung = ?
      WHERE akun_id = ? AND kode_hp = ? AND dikeluarkan_pada IS NULL
      ''',
      [nowIso, accountId, deviceCode],
    );
  }

  /// Loads per-staff correction & cancellation report for [businessId]
  /// (`UC-26-T4`).
  Future<List<StaffCorrectionStats>> loadCorrectionReport(
    String businessId,
  ) async {
    final names = await loadStaffNamesByAccountId(businessId);
    final rows = await _db.getAll(
      '''
      SELECT id, dibuat_oleh, status, mengoreksi_nota_id
      FROM nota
      WHERE bisnis_id = ?
      ''',
      [businessId],
    );

    final receipts = [
      for (final row in rows)
        StaffReceiptRecord(
          receiptId: row['id'] as String,
          createdByAccountId: row['dibuat_oleh'] as String,
          status: row['status'] as String,
          correctsReceiptId: row['mengoreksi_nota_id'] as String?,
        ),
    ];

    return _correctionCalculator.calculate(
      receipts: receipts,
      staffNamesByAccountId: names,
    );
  }

  /// Saves scale calibration dates (`tera_timbangan`) entered by the collector.
  Future<ScaleCalibration> saveScaleCalibration({
    required String businessId,
    required String? calibratedOnYmd,
    required String validUntilYmd,
    int reminderDaysBefore = 30,
    String? note,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (validUntilYmd.trim().isEmpty) {
      throw ArgumentError.value(
        validUntilYmd,
        'validUntilYmd',
        'Validity end date must be entered by collector',
      );
    }
    if (reminderDaysBefore < 0) {
      throw ArgumentError.value(
        reminderDaysBefore,
        'reminderDaysBefore',
        'Reminder days cannot be negative',
      );
    }

    final previous = await loadScaleCalibration(businessId);
    final nowIso = _clock.nowIsoUtc();
    final auditId = _idGenerator.nextId();

    final payload = jsonEncode({
      'tanggal_tera': normalizeOptionalText(calibratedOnYmd),
      'berlaku_sampai': validUntilYmd.trim(),
      'pengingat_hari': reminderDaysBefore,
      'catatan': normalizeOptionalText(note),
    });

    final oldPayload = previous == null
        ? null
        : jsonEncode({
            'tanggal_tera': previous.calibratedOnYmd,
            'berlaku_sampai': previous.validUntilYmd,
            'pengingat_hari': previous.reminderDaysBefore,
            'catatan': previous.note,
          });

    await _db.execute(
      '''
      INSERT INTO riwayat_perubahan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        bisnis_id, lahan_id, tabel, baris_id, kolom,
        nilai_lama, nilai_baru, alasan
      ) VALUES (?, ?, ?, ?, ?, NULL, 'bisnis', ?, 'tera_timbangan', ?, ?, ?)
      ''',
      [
        auditId,
        nowIso,
        actorAccountId,
        deviceCode,
        businessId,
        businessId,
        oldPayload,
        payload,
        normalizeOptionalText(note),
      ],
    );

    return ScaleCalibration(
      businessId: businessId,
      calibratedOnYmd: normalizeOptionalText(calibratedOnYmd),
      validUntilYmd: validUntilYmd.trim(),
      reminderDaysBefore: reminderDaysBefore,
      note: normalizeOptionalText(note),
    );
  }

  /// Loads the most recent scale calibration record for [businessId].
  Future<ScaleCalibration?> loadScaleCalibration(String businessId) async {
    final row = await _db.getOptional(
      '''
      SELECT nilai_baru
      FROM riwayat_perubahan
      WHERE bisnis_id = ? AND tabel = 'bisnis' AND baris_id = ? AND kolom = 'tera_timbangan'
      ORDER BY dibuat_pada DESC
      LIMIT 1
      ''',
      [businessId, businessId],
    );
    final raw = row?['nilai_baru'] as String?;
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return ScaleCalibration(
        businessId: businessId,
        calibratedOnYmd: decoded['tanggal_tera'] as String?,
        validUntilYmd: decoded['berlaku_sampai'] as String?,
        reminderDaysBefore: (decoded['pengingat_hari'] as int?) ?? 30,
        note: decoded['catatan'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  /// Evaluates current calibration status against today's date from [Clock].
  Future<ScaleCalibrationEvaluation> evaluateScaleCalibration(
    String businessId,
  ) async {
    final calibration = await loadScaleCalibration(businessId);
    final now = _clock.localToday();
    final todayYmd =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    return _calibrationEvaluator.evaluate(
      calibration: calibration,
      todayYmd: todayYmd,
    );
  }

  String? _extractInviteField(String? jsonString, String key) {
    if (jsonString == null || jsonString.isEmpty) return null;
    try {
      final map = jsonDecode(jsonString) as Map<String, dynamic>;
      final val = map[key];
      return val is String && val.trim().isNotEmpty ? val : null;
    } catch (_) {
      return null;
    }
  }
}

final staffRepositoryProvider = Provider<StaffRepository>((ref) {
  return StaffRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});

final devicePinStoreProvider = Provider<DevicePinStore>((ref) {
  return FileDevicePinStore(() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, 'bukutimbang_device_pins.json'));
  });
});
