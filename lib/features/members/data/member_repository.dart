import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Repository for `anggota` (members) and related local queries.
///
/// All reads and writes go through the on-device PowerSync SQLite database so
/// member management works fully offline.
class MemberRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;

  const MemberRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator;

  /// Creates a new member in `anggota`.
  ///
  /// [whatsappNumber] may be `null` or blank (K1: members without WA/phone can
  /// still be saved and weighed immediately).
  Future<Member> createMember({
    required String businessId,
    required String name,
    String? nickname,
    String? whatsappNumber,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final validation = validateMemberInput(name: name, nickname: nickname);
    if (!validation.isValid) {
      throw ArgumentError.value(name, 'name', 'Member name cannot be empty');
    }

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final cleanName = name.trim();
    final cleanNickname = normalizeOptionalText(nickname);
    final cleanWa = normalizeWhatsappNumber(whatsappNumber);

    await _db.execute(
      '''
      INSERT INTO anggota (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        bisnis_id, nama, julukan, nomor_wa, akun_id,
        status_undangan, keadaan_utang, ahli_waris, aktif
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULL, 'belum_diundang', 'normal', NULL, 1)
      ''',
      [
        id,
        now,
        actorAccountId,
        deviceCode,
        businessId,
        cleanName,
        cleanNickname,
        cleanWa,
      ],
    );

    return Member(
      id: id,
      businessId: businessId,
      name: cleanName,
      nickname: cleanNickname,
      whatsappNumber: cleanWa,
      invitationStatus: InvitationStatus.notInvited,
      debtState: DebtState.normal,
      isActive: true,
      createdAt: now,
    );
  }

  /// Fetches a single member by [memberId], or `null` if not found.
  Future<Member?> getById(String memberId) async {
    final row = await _db.getOptional(
      '''
      SELECT id, bisnis_id, nama, julukan, nomor_wa, akun_id,
             status_undangan, keadaan_utang, ahli_waris, aktif, dibuat_pada
      FROM anggota
      WHERE id = ?
      ''',
      [memberId],
    );
    if (row == null) return null;
    return _mapRow(row);
  }

  /// Lists members belonging to [businessId], optionally filtered to active
  /// members only and/or matching a search [query] on name, nickname, or
  /// WhatsApp number.
  Future<List<Member>> listMembers({
    required String businessId,
    bool activeOnly = false,
    String? query,
  }) async {
    final activeClause = activeOnly ? 'AND aktif = 1' : '';
    final cleanQuery = query?.trim() ?? '';

    final List<Map<String, Object?>> rows;
    if (cleanQuery.isEmpty) {
      rows = await _db.getAll(
        '''
        SELECT id, bisnis_id, nama, julukan, nomor_wa, akun_id,
               status_undangan, keadaan_utang, ahli_waris, aktif, dibuat_pada
        FROM anggota
        WHERE bisnis_id = ? $activeClause
        ORDER BY LOWER(nama) ASC, LOWER(COALESCE(julukan, '')) ASC, dibuat_pada ASC
        ''',
        [businessId],
      );
    } else {
      final likePattern = '%${cleanQuery.toLowerCase()}%';
      final queryDigits = extractPhoneDigits(cleanQuery);
      final digitPattern = queryDigits.isEmpty ? null : '%$queryDigits%';

      rows = await _db.getAll(
        '''
        SELECT id, bisnis_id, nama, julukan, nomor_wa, akun_id,
               status_undangan, keadaan_utang, ahli_waris, aktif, dibuat_pada
        FROM anggota
        WHERE bisnis_id = ? $activeClause
          AND (
            LOWER(nama) LIKE ?
            OR LOWER(COALESCE(julukan, '')) LIKE ?
            OR LOWER(COALESCE(nomor_wa, '')) LIKE ?
            ${digitPattern != null ? "OR COALESCE(nomor_wa, '') LIKE ?" : ''}
          )
        ORDER BY LOWER(nama) ASC, LOWER(COALESCE(julukan, '')) ASC, dibuat_pada ASC
        ''',
        [
          businessId,
          likePattern,
          likePattern,
          likePattern,
          ?digitPattern,
        ],
      );
    }

    return rows.map(_mapRow).toList(growable: false);
  }

  /// Lists only active members for the weighing picker (K1).
  Future<List<Member>> listForWeighingPicker({
    required String businessId,
    String? query,
  }) {
    return listMembers(
      businessId: businessId,
      activeOnly: true,
      query: query,
    );
  }

  /// Finds existing members in [businessId] whose normalized name matches
  /// [name] (case-insensitive, trimmed, and whitespace-collapsed).
  ///
  /// Pass [excludeMemberId] when editing an existing member so it does not
  /// collide with itself.
  Future<DuplicateNameCheck> findDuplicateNames({
    required String businessId,
    required String name,
    String? excludeMemberId,
  }) async {
    final targetNormalized = normalizeMemberName(name);
    if (targetNormalized.isEmpty) {
      return const DuplicateNameCheck([]);
    }

    final rows = await _db.getAll(
      '''
      SELECT id, bisnis_id, nama, julukan, nomor_wa, akun_id,
             status_undangan, keadaan_utang, ahli_waris, aktif, dibuat_pada
      FROM anggota
      WHERE bisnis_id = ?
      ORDER BY LOWER(COALESCE(julukan, '')) ASC, dibuat_pada ASC
      ''',
      [businessId],
    );

    final matches = rows
        .map(_mapRow)
        .where(
          (member) =>
              member.id != excludeMemberId &&
              normalizeMemberName(member.name) == targetNormalized,
        )
        .toList(growable: false);

    return DuplicateNameCheck(matches);
  }

  /// Updates member details (`nama`, `julukan`, `nomor_wa`) in a single
  /// transaction.
  ///
  /// When `nomor_wa` changes, any pending (unaccepted) `undangan` for this
  /// member is expired immediately, and `status_undangan` resets from
  /// `diundang` to `belum_diundang` while preserving all member data.
  Future<Member> updateMember({
    required String memberId,
    required String businessId,
    String? name,
    String? nickname,
    bool clearNickname = false,
    String? whatsappNumber,
    bool clearWhatsappNumber = false,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final existing = await getById(memberId);
    if (existing == null || existing.businessId != businessId) {
      throw StateError('Member $memberId not found in business $businessId');
    }

    final nextName = name != null ? name.trim() : existing.name;
    if (nextName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Member name cannot be empty');
    }

    final nextNickname = clearNickname
        ? null
        : (nickname != null ? normalizeOptionalText(nickname) : existing.nickname);

    final nextWhatsapp = clearWhatsappNumber
        ? null
        : (whatsappNumber != null
              ? normalizeWhatsappNumber(whatsappNumber)
              : existing.whatsappNumber);

    final phoneChanged = nextWhatsapp != existing.whatsappNumber;
    final nextInvitationStatus =
        phoneChanged && existing.invitationStatus == InvitationStatus.invited
            ? InvitationStatus.notInvited
            : existing.invitationStatus;

    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE anggota
        SET nama = ?, julukan = ?, nomor_wa = ?, status_undangan = ?
        WHERE id = ? AND bisnis_id = ?
        ''',
        [
          nextName,
          nextNickname,
          nextWhatsapp,
          nextInvitationStatus.dbValue,
          memberId,
          businessId,
        ],
      );

      if (phoneChanged) {
        // Expire any pending invitations so old links cannot be used.
        await tx.execute(
          '''
          UPDATE undangan
          SET kedaluwarsa_pada = ?
          WHERE jenis = 'anggota'
            AND target_id = ?
            AND diterima_pada IS NULL
            AND kedaluwarsa_pada > ?
          ''',
          [now, memberId, now],
        );

        await tx.execute(
          '''
          INSERT INTO riwayat_perubahan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru
          ) VALUES (?, ?, ?, ?, ?, 'anggota', ?, 'nomor_wa', ?, ?)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            businessId,
            memberId,
            existing.whatsappNumber,
            nextWhatsapp,
          ],
        );
      }

      if (nextName != existing.name) {
        await tx.execute(
          '''
          INSERT INTO riwayat_perubahan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru
          ) VALUES (?, ?, ?, ?, ?, 'anggota', ?, 'nama', ?, ?)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            businessId,
            memberId,
            existing.name,
            nextName,
          ],
        );
      }
    });

    return Member(
      id: existing.id,
      businessId: existing.businessId,
      name: nextName,
      nickname: nextNickname,
      whatsappNumber: nextWhatsapp,
      accountId: existing.accountId,
      invitationStatus: nextInvitationStatus,
      debtState: existing.debtState,
      heir: existing.heir,
      isActive: existing.isActive,
      createdAt: existing.createdAt,
    );
  }

  /// Creates a single-use 7-day invitation for [memberId] in one transaction.
  ///
  /// Only the SHA-256 hash of the token is written to `undangan.token_hash`;
  /// the raw token is returned transiently inside [CreatedInvitation] for
  /// sharing via WhatsApp. Works offline.
  Future<CreatedInvitation> createMemberInvitation({
    required String memberId,
    required String businessId,
    required String actorAccountId,
    required String deviceCode,
    String baseWebUrl = defaultWebNotaBaseUrl,
    String? rawTokenForTest,
  }) async {
    final existing = await getById(memberId);
    if (existing == null || existing.businessId != businessId) {
      throw StateError('Member $memberId not found in business $businessId');
    }

    final nowUtc = _clock.nowUtc();
    final nowIso = nowUtc.toIso8601String();
    final expiresAtIso = nowUtc
        .add(invitationValidityDuration)
        .toIso8601String();

    final rawToken = rawTokenForTest ?? generateInvitationToken();
    final tokenHash = hashInvitationToken(rawToken);
    final invitationId = _idGenerator.nextId();

    await _db.writeTransaction((tx) async {
      // Expire previous pending invitations for this member.
      await tx.execute(
        '''
        UPDATE undangan
        SET kedaluwarsa_pada = ?
        WHERE jenis = 'anggota'
          AND target_id = ?
          AND diterima_pada IS NULL
          AND kedaluwarsa_pada > ?
        ''',
        [nowIso, memberId, nowIso],
      );

      await tx.execute(
        '''
        INSERT INTO undangan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          jenis, target_id, token_hash, kedaluwarsa_pada, diterima_pada
        ) VALUES (?, ?, ?, ?, 'anggota', ?, ?, ?, NULL)
        ''',
        [
          invitationId,
          nowIso,
          actorAccountId,
          deviceCode,
          memberId,
          tokenHash,
          expiresAtIso,
        ],
      );

      if (existing.invitationStatus == InvitationStatus.notInvited) {
        await tx.execute(
          '''
          UPDATE anggota
          SET status_undangan = 'diundang'
          WHERE id = ? AND bisnis_id = ?
          ''',
          [memberId, businessId],
        );
      }
    });

    final record = InvitationRecord(
      id: invitationId,
      kind: InvitationKind.member,
      targetId: memberId,
      tokenHash: tokenHash,
      expiresAt: expiresAtIso,
    );

    return CreatedInvitation(
      record: record,
      rawToken: rawToken,
      inviteUrl: buildInvitationUrl(
        baseWebUrl: baseWebUrl,
        rawToken: rawToken,
      ),
    );
  }

  /// Computes a member's live debt, deposit (`titipan`), and unpaid harvest
  /// balances directly from `buku_kas` (`buku = 'pengepul_anggota'`).
  Future<MemberBalanceSummary> getMemberBalanceSummary({
    required String businessId,
    required String memberId,
  }) async {
    final totalsRow = await _db.get(
      '''
      SELECT
        COALESCE(SUM(efek_utang), 0) AS debt_sum,
        COALESCE(SUM(efek_panen), 0) AS harvest_sum
      FROM buku_kas
      WHERE buku = 'pengepul_anggota'
        AND bisnis_id = ?
        AND anggota_id = ?
      ''',
      [businessId, memberId],
    );

    final receiptRows = await _db.getAll(
      '''
      SELECT nota_akar_id, COALESCE(SUM(efek_panen), 0) AS remaining
      FROM buku_kas
      WHERE buku = 'pengepul_anggota'
        AND bisnis_id = ?
        AND anggota_id = ?
        AND nota_akar_id IS NOT NULL
      GROUP BY nota_akar_id
      ''',
      [businessId, memberId],
    );

    final debtSum = (totalsRow['debt_sum'] as int?) ?? 0;
    final totalHarvestSum = (totalsRow['harvest_sum'] as int?) ?? 0;

    var unpaidHarvestRupiah = 0;
    var unpaidReceiptCount = 0;
    for (final row in receiptRows) {
      final remaining = (row['remaining'] as int?) ?? 0;
      if (remaining > 0) {
        unpaidHarvestRupiah += remaining;
        unpaidReceiptCount++;
      }
    }

    final depositDelta = -(totalHarvestSum - unpaidHarvestRupiah);
    return MemberBalanceSummary(
      debtRupiah: debtSum > 0 ? debtSum : 0,
      depositRupiah: depositDelta > 0 ? depositDelta : 0,
      unpaidHarvestRupiah: unpaidHarvestRupiah,
      unpaidReceiptCount: unpaidReceiptCount,
    );
  }

  /// Lists all members in [businessId] with remaining debt (`SUM(efek_utang) > 0`),
  /// including deactivated members (K5).
  Future<List<MemberDebtSummary>> listMembersWithDebt({
    required String businessId,
  }) async {
    final rows = await _db.getAll(
      '''
      SELECT a.id, a.bisnis_id, a.nama, a.julukan, a.nomor_wa, a.akun_id,
             a.status_undangan, a.keadaan_utang, a.ahli_waris, a.aktif,
             a.dibuat_pada,
             COALESCE(SUM(bk.efek_utang), 0) AS debt_rupiah
      FROM anggota a
      JOIN buku_kas bk
        ON bk.anggota_id = a.id
       AND bk.bisnis_id = a.bisnis_id
       AND bk.buku = 'pengepul_anggota'
      WHERE a.bisnis_id = ?
      GROUP BY a.id
      HAVING COALESCE(SUM(bk.efek_utang), 0) > 0
      ORDER BY debt_rupiah DESC, LOWER(a.nama) ASC
      ''',
      [businessId],
    );

    return rows
        .map(
          (row) => MemberDebtSummary(
            member: _mapRow(row),
            debtRupiah: (row['debt_rupiah'] as int?) ?? 0,
          ),
        )
        .toList(growable: false);
  }

  /// Returns the display name of a linked `akun`, if available locally.
  Future<String?> getLinkedAccountName(String accountId) async {
    final row = await _db.getOptional(
      'SELECT nama FROM akun WHERE id = ?',
      [accountId],
    );
    return row?['nama'] as String?;
  }

  /// Unlinks the Google account from [memberId] so the wrong/old account loses
  /// server-side access (K4 & UC-05-T7), resets status to `belum_diundang`,
  /// expires any pending invitations, and preserves all receipts & balances.
  Future<Member> unlinkAccount({
    required String memberId,
    required String businessId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final existing = await getById(memberId);
    if (existing == null || existing.businessId != businessId) {
      throw StateError('Member $memberId not found in business $businessId');
    }

    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE anggota
        SET akun_id = NULL, status_undangan = 'belum_diundang'
        WHERE id = ? AND bisnis_id = ?
        ''',
        [memberId, businessId],
      );

      await tx.execute(
        '''
        UPDATE undangan
        SET kedaluwarsa_pada = ?
        WHERE jenis = 'anggota'
          AND target_id = ?
          AND diterima_pada IS NULL
          AND kedaluwarsa_pada > ?
        ''',
        [now, memberId, now],
      );

      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru
        ) VALUES (?, ?, ?, ?, ?, 'anggota', ?, 'akun_id', ?, NULL)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          businessId,
          memberId,
          existing.accountId,
        ],
      );
    });

    return Member(
      id: existing.id,
      businessId: existing.businessId,
      name: existing.name,
      nickname: existing.nickname,
      whatsappNumber: existing.whatsappNumber,
      accountId: null,
      invitationStatus: InvitationStatus.notInvited,
      debtState: existing.debtState,
      heir: existing.heir,
      isActive: existing.isActive,
      createdAt: existing.createdAt,
    );
  }

  /// Deactivates [memberId] (`aktif = 0`) without altering any `buku_kas`
  /// balance or `nota` history (K5 & UC-05-T7).
  Future<Member> deactivateMember({
    required String memberId,
    required String businessId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final existing = await getById(memberId);
    if (existing == null || existing.businessId != businessId) {
      throw StateError('Member $memberId not found in business $businessId');
    }

    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE anggota
        SET aktif = 0
        WHERE id = ? AND bisnis_id = ?
        ''',
        [memberId, businessId],
      );

      await tx.execute(
        '''
        UPDATE undangan
        SET kedaluwarsa_pada = ?
        WHERE jenis = 'anggota'
          AND target_id = ?
          AND diterima_pada IS NULL
          AND kedaluwarsa_pada > ?
        ''',
        [now, memberId, now],
      );

      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru
        ) VALUES (?, ?, ?, ?, ?, 'anggota', ?, 'aktif', '1', '0')
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          businessId,
          memberId,
        ],
      );
    });

    return Member(
      id: existing.id,
      businessId: existing.businessId,
      name: existing.name,
      nickname: existing.nickname,
      whatsappNumber: existing.whatsappNumber,
      accountId: existing.accountId,
      invitationStatus: existing.invitationStatus,
      debtState: existing.debtState,
      heir: existing.heir,
      isActive: false,
      createdAt: existing.createdAt,
    );
  }

  Member _mapRow(Map<String, Object?> row) {
    return Member(
      id: row['id'] as String,
      businessId: row['bisnis_id'] as String,
      name: row['nama'] as String,
      nickname: row['julukan'] as String?,
      whatsappNumber: row['nomor_wa'] as String?,
      accountId: row['akun_id'] as String?,
      invitationStatus: InvitationStatus.fromDbValue(
        (row['status_undangan'] as String?) ?? 'belum_diundang',
      ),
      debtState: DebtState.fromDbValue(
        (row['keadaan_utang'] as String?) ?? 'normal',
      ),
      heir: row['ahli_waris'] as String?,
      isActive: ((row['aktif'] as int?) ?? 0) == 1,
      createdAt: (row['dibuat_pada'] as String?) ?? '',
    );
  }
}

final memberRepositoryProvider = Provider<MemberRepository>((ref) {
  return MemberRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
