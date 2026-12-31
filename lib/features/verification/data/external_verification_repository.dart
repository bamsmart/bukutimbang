import 'dart:convert';

import 'package:bukutimbang/core/config/server_config.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/verification/domain/external_verification_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

typedef VerificationLinkServerWriter = Future<void> Function(
  ExternalVerificationLink link, {
  required String actorAccountId,
  required String deviceCode,
});

/// Offline-first repository for UC-29 (`Pembenaran nota oleh pengepul luar`).
///
/// Security invariants:
/// - Approving an external collector phone checks `lahan.pemilik_akun_id`
///   against `actorAccountId` so workers (`penggarap`) can NEVER approve a
///   collector number (`UC-29-T1`).
/// - Verification links are NEVER stored in any PowerSync-synced table readable
///   by workers (K2).
class ExternalVerificationRepository {
  static const String auditTableName = 'nota_luar';
  static const String approvedPhoneColumn = 'nomor_pengepul_disetujui';

  final PowerSyncDatabase _db;
  final ExternalVerificationPolicy _policy;
  final Uuid _uuid;
  final DateTime Function() _now;
  final VerificationLinkServerWriter? _persistLinkToServer;

  ExternalVerificationRepository(
    this._db, {
    ExternalVerificationPolicy policy = const ExternalVerificationPolicy(),
    Uuid? uuid,
    DateTime Function()? now,
    Clock clock = const SystemClock(),
    VerificationLinkServerWriter? persistLinkToServer,
  })  : _policy = policy,
        _uuid = uuid ?? const Uuid(),
        _now = now ?? clock.nowUtc,
        _persistLinkToServer = persistLinkToServer;

  /// Returns whether [actorAccountId] is the registered owner of [plotId].
  Future<bool> isPlotOwner({
    required String plotId,
    required String actorAccountId,
  }) async {
    final row = await _db.getOptional(
      'SELECT pemilik_akun_id FROM lahan WHERE id = ?',
      [plotId],
    );
    if (row == null) return false;
    return (row['pemilik_akun_id'] as String?) == actorAccountId;
  }

  /// Marks an external collector's WhatsApp number as "sudah saya hubungi"
  /// by the plot owner (`UC-29-T1`).
  ///
  /// Throws [ExternalVerificationUnauthorizedException] if [actorAccountId]
  /// is NOT the plot owner (e.g., if a worker attempts to self-approve).
  Future<ApprovedCollectorPhone> approveCollectorPhone({
    required String plotId,
    required String collectorName,
    required String whatsappNumber,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final owner = await isPlotOwner(
      plotId: plotId,
      actorAccountId: actorAccountId,
    );
    if (!_policy.canApprovePhone(isPlotOwner: owner)) {
      throw const ExternalVerificationUnauthorizedException(
        'Hanya pemilik lahan yang boleh menyetujui nomor pengepul.',
      );
    }

    final normalized = normalizeCollectorPhone(whatsappNumber);
    if (normalized.isEmpty) {
      throw const ExternalVerificationValidationException(
        'Nomor WhatsApp pengepul wajib diisi.',
      );
    }

    final nowIso = _now().toUtc().toIso8601String();
    final payload = jsonEncode({
      'nomor_normal': normalized,
      'nomor_tampil': whatsappNumber.trim(),
      'nama_pengepul': collectorName.trim(),
    });

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan
          (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, lahan_id,
           tabel, baris_id, kolom, nilai_lama, nilai_baru, alasan)
        VALUES (?, ?, ?, ?, NULL, ?, ?, ?, ?, NULL, ?, ?)
        ''',
        [
          _uuid.v4(),
          nowIso,
          actorAccountId,
          deviceCode,
          plotId,
          auditTableName,
          normalized,
          approvedPhoneColumn,
          payload,
          'Sudah dihubungi pemilik',
        ],
      );
    });

    return ApprovedCollectorPhone(
      plotId: plotId,
      normalizedPhone: normalized,
      displayPhone: whatsappNumber.trim(),
      collectorName: collectorName.trim(),
      approvedByAccountId: actorAccountId,
      approvedAtIso: nowIso,
    );
  }

  /// Lists all collector phone numbers approved by the owner for [plotId].
  Future<List<ApprovedCollectorPhone>> listApprovedPhones(String plotId) async {
    final rows = await _db.getAll(
      '''
      SELECT dibuat_pada, dibuat_oleh, baris_id, nilai_baru
      FROM riwayat_perubahan
      WHERE lahan_id = ?
        AND tabel = ?
        AND kolom = ?
      ORDER BY dibuat_pada DESC
      ''',
      [plotId, auditTableName, approvedPhoneColumn],
    );

    final seen = <String>{};
    final result = <ApprovedCollectorPhone>[];
    for (final r in rows) {
      final rawJson = r['nilai_baru'] as String? ?? '';
      String normalized = (r['baris_id'] as String?) ?? '';
      String display = normalized;
      String name = '';
      try {
        final map = jsonDecode(rawJson) as Map<String, dynamic>;
        normalized = (map['nomor_normal'] as String?) ?? normalized;
        display = (map['nomor_tampil'] as String?) ?? display;
        name = (map['nama_pengepul'] as String?) ?? '';
      } catch (_) {
        // Fallback to raw baris_id if legacy format.
      }
      if (normalized.isEmpty || !seen.add(normalized)) continue;
      result.add(
        ApprovedCollectorPhone(
          plotId: plotId,
          normalizedPhone: normalized,
          displayPhone: display,
          collectorName: name,
          approvedByAccountId: (r['dibuat_oleh'] as String?) ?? '',
          approvedAtIso: (r['dibuat_pada'] as String?) ?? '',
        ),
      );
    }
    return result;
  }

  Future<bool> isPhoneApproved({
    required String plotId,
    required String whatsappNumber,
  }) async {
    final normalized = normalizeCollectorPhone(whatsappNumber);
    if (normalized.isEmpty) return false;
    final list = await listApprovedPhones(plotId);
    return list.any((p) => p.normalizedPhone == normalized);
  }

  /// Lists external paper receipts (`nota_lahan` linked to `nota_luar`) for
  /// [plotId] along with whether each collector phone is approved by the owner.
  Future<List<ExternalReceiptVerificationItem>> listExternalReceipts(
    String plotId,
  ) async {
    final approved = await listApprovedPhones(plotId);
    final approvedSet = approved.map((e) => e.normalizedPhone).toSet();

    final rows = await _db.getAll(
      '''
      SELECT
        nl.id AS nota_lahan_id,
        nl.lahan_id,
        nl.garapan_id,
        nl.tanggal,
        COALESCE(NULLIF(nl.nama_pengepul, ''), lu.nama_pengepul, '') AS nama_pengepul,
        COALESCE(lu.nomor_wa_pengepul, '') AS nomor_wa_pengepul,
        nl.netto_gram,
        nl.harga_per_kg,
        nl.nilai,
        nl.label_sumber
      FROM nota_lahan nl
      INNER JOIN nota_luar lu ON lu.id = nl.nota_luar_id
      WHERE nl.lahan_id = ?
        AND nl.dibatalkan_pada IS NULL
        AND nl.ditolak_penggarap_pada IS NULL
      ORDER BY nl.tanggal DESC, nl.dibuat_pada DESC
      ''',
      [plotId],
    );

    return rows.map((r) {
      final phone = (r['nomor_wa_pengepul'] as String?) ?? '';
      final normalized = normalizeCollectorPhone(phone);
      return ExternalReceiptVerificationItem(
        plotReceiptId: r['nota_lahan_id'] as String,
        plotId: r['lahan_id'] as String,
        tenancyId: (r['garapan_id'] as String?) ?? '',
        dateYmd: (r['tanggal'] as String?) ?? '',
        collectorName: (r['nama_pengepul'] as String?) ?? '',
        collectorWhatsapp: phone,
        nettoGram: (r['netto_gram'] as int?) ?? 0,
        pricePerKg: r['harga_per_kg'] as int?,
        totalRupiah: r['nilai'] as int?,
        sourceLabel:
            (r['label_sumber'] as String?) ?? ExternalVerificationPolicy.sourceLabelSelfRecorded,
        phoneApprovedByOwner:
            normalized.isNotEmpty && approvedSet.contains(normalized),
      );
    }).toList(growable: false);
  }

  /// Prepares a single-use 7-day verification link for the owner to send via
  /// WhatsApp. Enforces owner-only access (K2) and phone approval (`UC-29-T1`).
  ///
  /// The generated link is returned directly to the owner's device memory and
  /// sent only to the server-side `tautan_pembenaran` table (never written to
  /// any worker-synced local table).
  Future<({ExternalVerificationLink link, String rawToken, String verificationUrl})>
      prepareVerificationRequest({
    required String plotId,
    required String plotReceiptId,
    required String collectorPhone,
    required String actorAccountId,
    String deviceCode = '',
    String webBaseUrl = 'https://nota.bukutimbang.id/pembenaran.html',
  }) async {
    final owner = await isPlotOwner(
      plotId: plotId,
      actorAccountId: actorAccountId,
    );
    final approved = await isPhoneApproved(
      plotId: plotId,
      whatsappNumber: collectorPhone,
    );
    final issued = _policy.issueLink(
      linkId: _uuid.v4(),
      plotId: plotId,
      plotReceiptId: plotReceiptId,
      collectorPhone: collectorPhone,
      isPlotOwner: owner,
      phoneIsApproved: approved,
      nowUtc: _now().toUtc(),
      webBaseUrl: webBaseUrl,
    );
    final writer = _persistLinkToServer;
    if (writer != null) {
      await writer(
        issued.link,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
      );
    }
    return issued;
  }

  /// Applies a verification answer locally (e.g. synced result or deterministic
  /// test harness) in a single atomic transaction (`UC-29-T3`):
  /// - `benar`: updates `nota_lahan.label_sumber = 'dibenarkan_pengepul'` (K1).
  /// - `salah`: leaves `nota_lahan.label_sumber = 'dicatat_sendiri'` and
  ///   inserts a `pemeriksaan` record (`jenis = 'sanggahan_pengepul_luar'`).
  Future<VerificationOutcome> applyVerificationAnswerLocal({
    required ExternalVerificationLink link,
    required VerificationResponseInput response,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final nowUtc = _now().toUtc();
    final outcome = _policy.applyAnswer(
      link: link,
      response: response,
      nowUtc: nowUtc,
    );

    final receipt = await _db.getOptional(
      'SELECT id, lahan_id, garapan_id FROM nota_lahan WHERE id = ?',
      [link.plotReceiptId],
    );
    if (receipt == null) {
      throw const ExternalVerificationValidationException(
        'Nota kebun tidak ditemukan.',
      );
    }

    await _db.writeTransaction((tx) async {
      await tx.execute(
        'UPDATE nota_lahan SET label_sumber = ? WHERE id = ?',
        [outcome.resultingSourceLabel, link.plotReceiptId],
      );
      if (outcome.createInspection) {
        await tx.execute(
          '''
          INSERT INTO pemeriksaan
            (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
             nota_lahan_id, kabar_panen_id, jenis, pesan)
          VALUES (?, ?, ?, ?, ?, ?, ?, NULL, ?, ?)
          ''',
          [
            _uuid.v4(),
            nowUtc.toIso8601String(),
            actorAccountId,
            deviceCode,
            receipt['lahan_id'],
            receipt['garapan_id'],
            link.plotReceiptId,
            outcome.inspectionKind,
            outcome.inspectionMessage,
          ],
        );
      }
    });

    return outcome;
  }
}

final externalVerificationRepositoryProvider =
    Provider<ExternalVerificationRepository>((ref) {
  final serverConfig = ref.watch(serverConfigProvider);
  VerificationLinkServerWriter? serverWriter;
  if (serverConfig.hasSupabaseConfig && !serverConfig.useLocalDemoAccount) {
    serverWriter = (link, {required actorAccountId, required deviceCode}) async {
      final client = Supabase.instance.client;
      final trimmedCode = deviceCode.trim();
      if (trimmedCode.isNotEmpty && client.headers['x-kode-hp'] != trimmedCode) {
        client.headers = {...client.headers, 'x-kode-hp': trimmedCode};
      }
      await client.from('tautan_pembenaran').upsert(
        {
          'id': link.id,
          'dibuat_pada': link.createdAtUtc.toUtc().toIso8601String(),
          'dibuat_oleh': actorAccountId,
          'lahan_id': link.plotId,
          'nota_lahan_id': link.plotReceiptId,
          'nomor_wa_pengepul': link.collectorPhone,
          'token_hash': link.tokenHash,
          'kedaluwarsa_pada': link.expiresAtUtc.toUtc().toIso8601String(),
        },
        onConflict: 'id',
      );
    };
  }
  return ExternalVerificationRepository(
    ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    persistLinkToServer: serverWriter,
  );
});
