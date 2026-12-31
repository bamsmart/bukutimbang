import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/kasbon/data/kasbon_repository.dart';
import 'package:bukutimbang/features/kasbon/domain/kasbon_models.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Thrown when a member with `dipersoalkan` or `dibekukan` debt state tries to
/// request a new collector kasbon (`UC-34` K2).
class DebtStateBlockedKasbonException implements Exception {
  final DebtState debtState;
  const DebtStateBlockedKasbonException(this.debtState);

  @override
  String toString() =>
      'Permintaan kasbon ditolak karena keadaan utang: ${debtState.dbValue}.';
}

/// Collector-side view item for one member kasbon request (`UC-34-T1`).
class CollectorKasbonItem {
  final KasbonRecord record;
  final String memberName;
  final DebtState debtState;
  final int currentDebtBalanceRupiah;
  final String? nearestDueDateYmd;
  final int receiptTotal3MonthsRupiah;
  final List<AgreementPhotoRecord> photos;

  const CollectorKasbonItem({
    required this.record,
    required this.memberName,
    required this.debtState,
    required this.currentDebtBalanceRupiah,
    this.nearestDueDateYmd,
    required this.receiptTotal3MonthsRupiah,
    this.photos = const [],
  });
}

/// Offline-first repository for UC-34 (`Anggota mengajukan kasbon ke pengepul`).
///
/// Key guarantees:
/// - Reuses `KasbonStateMachine` & append-only `foto_kesepakatan` from UC-33.
/// - Blocks new requests when `anggota.keadaan_utang` is `dipersoalkan` or
///   `dibekukan` (K2).
/// - `buku_kas(utang_baru)` is ONLY written in one atomic transaction when the
///   member confirms `"Uang diterima"` (`kasbon.status = 'diterima'`, K1, T1).
/// - Zero interest, penalty, or mandatory selling exclusivity fields.
class CollectorKasbonRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final CashLedger _cashLedger;
  final KasbonRepository _kasbonRepo;

  const CollectorKasbonRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
    required KasbonRepository kasbonRepository,
    CashLedger cashLedger = const CashLedger(),
  })  : _db = db,
        _clock = clock,
        _idGenerator = idGenerator,
        _kasbonRepo = kasbonRepository,
        _cashLedger = cashLedger;

  /// Computes a member's current debt balance (`SUM(efek_utang)` in `buku_kas`).
  Future<int> getMemberDebtBalance({
    required String businessId,
    required String memberId,
  }) async {
    final row = await _db.get(
      '''
      SELECT COALESCE(SUM(efek_utang), 0) AS saldo
      FROM buku_kas
      WHERE buku = 'pengepul_anggota'
        AND bisnis_id = ?
        AND anggota_id = ?
      ''',
      [businessId, memberId],
    );
    return (row['saldo'] as int?) ?? 0;
  }

  /// Lists all collector-side kasbon requests for [businessId], enriched with
  /// current debt balance, nearest due date, 3-month receipt total, and photos.
  Future<List<CollectorKasbonItem>> listCollectorKasbonRequests(
    String businessId,
  ) async {
    final rows = await _db.getAll(
      '''
      SELECT k.*, a.nama AS nama_anggota, a.keadaan_utang
      FROM kasbon k
      INNER JOIN anggota a ON a.id = k.anggota_id
      WHERE k.pihak = 'pengepul' AND k.bisnis_id = ?
      ORDER BY k.dibuat_pada DESC
      ''',
      [businessId],
    );

    final now = _clock.nowUtc();
    final cutoff3mIso = DateTime.utc(now.year, now.month - 3, now.day)
        .toIso8601String();

    final items = <CollectorKasbonItem>[];
    for (final row in rows) {
      final rec = KasbonRecord.fromRow(row);
      final memberId = rec.memberId!;
      final debtBalance = await getMemberDebtBalance(
        businessId: businessId,
        memberId: memberId,
      );

      final dueRow = await _db.getOptional(
        '''
        SELECT MIN(jatuh_tempo) AS terdekat
        FROM buku_kas
        WHERE buku = 'pengepul_anggota'
          AND bisnis_id = ?
          AND anggota_id = ?
          AND efek_utang > 0
          AND jatuh_tempo IS NOT NULL
          AND id NOT IN (
            SELECT membalik_id FROM buku_kas WHERE membalik_id IS NOT NULL
          )
        ''',
        [businessId, memberId],
      );

      final salesRow = await _db.get(
        '''
        SELECT COALESCE(SUM(total_nilai), 0) AS total
        FROM nota
        WHERE bisnis_id = ?
          AND anggota_id = ?
          AND status = 'terkunci'
          AND dibuat_pada >= ?
          AND id NOT IN (
            SELECT mengoreksi_nota_id FROM nota
            WHERE mengoreksi_nota_id IS NOT NULL
          )
        ''',
        [businessId, memberId, cutoff3mIso],
      );

      final photos = await _kasbonRepo.listAgreementPhotos(kasbonId: rec.id);

      items.add(
        CollectorKasbonItem(
          record: rec,
          memberName: (row['nama_anggota'] as String?) ?? '',
          debtState: DebtState.fromDbValue(
            (row['keadaan_utang'] as String?) ?? 'normal',
          ),
          currentDebtBalanceRupiah: debtBalance,
          nearestDueDateYmd:
              debtBalance > 0 ? (dueRow?['terdekat'] as String?) : null,
          receiptTotal3MonthsRupiah: (salesRow['total'] as int?) ?? 0,
          photos: photos,
        ),
      );
    }

    return items;
  }

  /// Member submits a kasbon request to a collector (`UC-34`, K2).
  /// Rejects with [DebtStateBlockedKasbonException] if member's debt is
  /// `dipersoalkan` or `dibekukan`.
  Future<KasbonRecord> submitMemberKasbonRequest({
    required String businessId,
    required String memberId,
    required int amountRupiah,
    required String purpose,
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

    final member = await _db.getOptional(
      '''
      SELECT a.id, a.akun_id, a.aktif, a.keadaan_utang, b.pemilik_akun_id
      FROM anggota a
      INNER JOIN bisnis b ON b.id = a.bisnis_id
      WHERE a.id = ? AND a.bisnis_id = ?
      ''',
      [memberId, businessId],
    );
    if (member == null || ((member['aktif'] as int?) ?? 1) != 1) {
      throw StateError('Anggota tidak aktif.');
    }
    if (member['akun_id'] != actorAccountId) {
      throw const KasbonPermissionException(
        'Hanya anggota yang sudah masuk yang dapat mengajukan kasbon.',
      );
    }

    final debtState = DebtState.fromDbValue(
      (member['keadaan_utang'] as String?) ?? 'normal',
    );
    if (debtState == DebtState.disputed || debtState == DebtState.frozen) {
      throw DebtStateBlockedKasbonException(debtState); // K2
    }

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final ownerId = member['pemilik_akun_id'] as String;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO kasbon
          (id, dibuat_pada, dibuat_oleh, kode_hp, pihak, bisnis_id, anggota_id,
           diajukan_oleh, saldo_awal, jumlah_diminta, keperluan, jatuh_tempo,
           status, cara_setuju)
        VALUES (?, ?, ?, ?, 'pengepul', ?, ?, 'peminjam', 0, ?, ?, ?, 'diajukan', 'aplikasi')
        ''',
        [
          id,
          now,
          actorAccountId,
          deviceCode,
          businessId,
          memberId,
          amountRupiah,
          cleanPurpose,
          dueDateYmd,
        ],
      );

      // Lock-screen safe notification: NO Rupiah amount!
      await tx.execute(
        '''
        INSERT INTO pemberitahuan
          (id, dibuat_pada, dibuat_oleh, kode_hp, akun_id, jenis, judul, isi, rute)
        VALUES (?, ?, ?, ?, ?, 'kasbon_anggota_diajukan', ?, ?, ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          ownerId,
          'Permintaan kasbon anggota',
          'Ada permintaan kasbon baru dari anggota. Ketuk untuk memeriksa.',
          '/collector/kasbon/$businessId',
        ],
      );
    });

    final row = await _db.get('SELECT * FROM kasbon WHERE id = ?', [id]);
    return KasbonRecord.fromRow(row);
  }

  /// Collector answers a member's kasbon request: approve full, approve partial
  /// (`K1`), or reject with mandatory reason.
  Future<KasbonRecord> answerCollectorKasbon({
    required String kasbonId,
    required bool approve,
    int? approvedAmountRupiah,
    String? reason,
    required String actorAccountId,
  }) async {
    final row = await _loadCollectorKasbonWithOwner(kasbonId);
    final isCollectorOwner = row['pemilik_akun_id'] == actorAccountId;
    final currentStatus = KasbonStatus.fromDb(row['status'] as String);
    final target = approve ? KasbonStatus.approved : KasbonStatus.rejected;

    KasbonStateMachine.assertTransition(
      from: currentStatus,
      to: target,
      actor: isCollectorOwner ? KasbonActorRole.lender : KasbonActorRole.borrower,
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

    await _db.execute(
      '''
      UPDATE kasbon
      SET status = ?, jumlah_disetujui = ?, dijawab_pada = ?, alasan_jawaban = ?
      WHERE id = ?
      ''',
      [
        target.dbValue,
        finalApproved,
        _clock.nowIsoUtc(),
        cleanReason,
        kasbonId,
      ],
    );

    final updated = await _db.get('SELECT * FROM kasbon WHERE id = ?', [kasbonId]);
    return KasbonRecord.fromRow(updated);
  }

  /// Collector marks approved kasbon as handed over (`Sudah diserahkan`).
  /// Optional agreement photo (`foto_kesepakatan`). Does NOT write `utang_baru` yet!
  Future<KasbonRecord> markHandedOver({
    required String kasbonId,
    required String actorAccountId,
    required String deviceCode,
    String? agreementPhotoPath,
    PhotoOrigin agreementPhotoOrigin = PhotoOrigin.camera,
  }) async {
    final row = await _loadCollectorKasbonWithOwner(kasbonId);
    final isCollectorOwner = row['pemilik_akun_id'] == actorAccountId;
    final currentStatus = KasbonStatus.fromDb(row['status'] as String);

    KasbonStateMachine.assertTransition(
      from: currentStatus,
      to: KasbonStatus.handedOver,
      actor: isCollectorOwner ? KasbonActorRole.lender : KasbonActorRole.borrower,
    );

    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE kasbon
        SET status = 'diserahkan', diserahkan_pada = ?
        WHERE id = ?
        ''',
        [now, kasbonId],
      );

      if (agreementPhotoPath != null && agreementPhotoPath.trim().isNotEmpty) {
        await _kasbonRepo.insertAgreementPhotoInTx(
          tx,
          kasbonId: kasbonId,
          businessId: row['bisnis_id'] as String,
          memberId: row['anggota_id'] as String,
          photoPath: agreementPhotoPath.trim(),
          origin: agreementPhotoOrigin,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          nowIso: now,
        );
      }
    });

    final updated = await _db.get('SELECT * FROM kasbon WHERE id = ?', [kasbonId]);
    return KasbonRecord.fromRow(updated);
  }

  /// Member confirms `"Uang diterima"` (`UC-34-T1`, K1):
  /// Atomically sets `kasbon.status = 'diterima'` AND writes
  /// `buku_kas(buku = 'pengepul_anggota', jenis = 'utang_baru', efek_utang = +amount)`.
  Future<KasbonRecord> confirmMemberReceived({
    required String kasbonId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final row = await _loadCollectorKasbonWithOwner(kasbonId);
    final isMember = row['member_akun_id'] == actorAccountId;
    final currentStatus = KasbonStatus.fromDb(row['status'] as String);

    KasbonStateMachine.assertTransition(
      from: currentStatus,
      to: KasbonStatus.received,
      actor: isMember ? KasbonActorRole.borrower : KasbonActorRole.lender,
    );

    final amount =
        (row['jumlah_disetujui'] as int?) ?? (row['jumlah_diminta'] as int);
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
        book: LedgerBook.collectorMember,
        type: LedgerEntryType.newDebt,
        amount: amount,
        source: LedgerSource.cash,
        businessId: row['bisnis_id'] as String,
        memberId: row['anggota_id'] as String,
        cashAdvanceId: kasbonId,
        dueDate: row['jatuh_tempo'] as String?,
        note: row['keperluan'] as String?,
      );
    });

    final updated = await _db.get('SELECT * FROM kasbon WHERE id = ?', [kasbonId]);
    return KasbonRecord.fromRow(updated);
  }

  /// Member reports money not received (`Belum diterima` -> `berselisih`).
  /// Debt balance does NOT change.
  Future<KasbonRecord> markMemberDisputed({
    required String kasbonId,
    required String reason,
    required String actorAccountId,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Keterangan wajib diisi.');
    }
    final row = await _loadCollectorKasbonWithOwner(kasbonId);
    final isMember = row['member_akun_id'] == actorAccountId;
    final currentStatus = KasbonStatus.fromDb(row['status'] as String);

    KasbonStateMachine.assertTransition(
      from: currentStatus,
      to: KasbonStatus.disputed,
      actor: isMember ? KasbonActorRole.borrower : KasbonActorRole.lender,
    );

    await _db.execute(
      '''
      UPDATE kasbon
      SET status = 'berselisih', alasan_jawaban = ?
      WHERE id = ?
      ''',
      [cleanReason, kasbonId],
    );
    final updated = await _db.get('SELECT * FROM kasbon WHERE id = ?', [kasbonId]);
    return KasbonRecord.fromRow(updated);
  }

  Future<Map<String, dynamic>> _loadCollectorKasbonWithOwner(
    String kasbonId,
  ) async {
    final row = await _db.getOptional(
      '''
      SELECT k.*, b.pemilik_akun_id, a.akun_id AS member_akun_id
      FROM kasbon k
      INNER JOIN bisnis b ON b.id = k.bisnis_id
      INNER JOIN anggota a ON a.id = k.anggota_id
      WHERE k.id = ? AND k.pihak = 'pengepul'
      ''',
      [kasbonId],
    );
    if (row == null) throw StateError('Kasbon anggota tidak ditemukan.');
    return row;
  }
}

final collectorKasbonRepositoryProvider =
    Provider<CollectorKasbonRepository>((ref) {
  return CollectorKasbonRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    kasbonRepository: ref.watch(kasbonRepositoryProvider),
  );
});
