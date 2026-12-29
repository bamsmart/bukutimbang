import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/debts/domain/debt_models.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Repository for UC-10 (`buku_kas` debt entries, `foto_kesepakatan`, and
/// `anggota.keadaan_utang` / `ahli_waris`).
///
/// Accounting invariants (`docs/skema-data.md`, `AGENTS.md`):
/// - Balance is ALWAYS computed via SQL `SUM(efek_utang)` — never stored.
/// - `buku_kas` is strictly append-only; cancellations insert a `pembalik` row.
/// - A single row can NEVER be reversed twice.
/// - Follow-up agreement photos append to `foto_kesepakatan` without touching
///   `buku_kas`.
class DebtRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final CashLedger _cashLedger;

  const DebtRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
    CashLedger cashLedger = const CashLedger(),
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator,
       _cashLedger = cashLedger;

  /// Computes a member's current debt balance directly via SQL `SUM(efek_utang)`
  /// (`UC-10-T1`). Never stored as a separate balance column.
  Future<int> getDebtBalance({
    required String businessId,
    required String memberId,
  }) => _cashLedger.queryMemberDebtBalance(
    _db,
    businessId: businessId,
    memberId: memberId,
  );

  /// Computes a member's current deposit (`titipan`) credit from `buku_kas`.
  Future<int> getDepositBalance({
    required String businessId,
    required String memberId,
  }) => _cashLedger.queryMemberDepositBalance(
    _db,
    businessId: businessId,
    memberId: memberId,
  );

  /// Lists all debt-related `buku_kas` rows (including reversals and linked
  /// `foto_kesepakatan` rows) for [memberId], ordered newest-first (`UC-10-T1`,
  /// `K2`, `K5`).
  Future<List<DebtEntry>> listDebtHistory({
    required String businessId,
    required String memberId,
  }) async {
    final rows = await _db.getAll(
      '''
      SELECT id, bisnis_id, anggota_id, jenis, jumlah,
             efek_utang, efek_panen, sumber, dibuat_pada,
             jatuh_tempo, catatan, membalik_id, foto_path
      FROM buku_kas
      WHERE buku = 'pengepul_anggota'
        AND bisnis_id = ?
        AND anggota_id = ?
        AND (
          efek_utang != 0
          OR jenis IN ('utang_baru', 'cicilan_tunai', 'potong_utang')
          OR (jenis = 'pembalik' AND efek_utang != 0)
        )
      ORDER BY dibuat_pada DESC, id DESC
      ''',
      [businessId, memberId],
    );

    final reversedIds = <String>{};
    for (final r in rows) {
      final rev = r['membalik_id'] as String?;
      if (rev != null && rev.isNotEmpty) {
        reversedIds.add(rev);
      }
    }

    final photoRows = await _db.getAll(
      '''
      SELECT id, buku_kas_id, bisnis_id, anggota_id,
             foto_path, foto_asal, catatan, dibuat_pada
      FROM foto_kesepakatan
      WHERE bisnis_id = ?
        AND anggota_id = ?
        AND buku_kas_id IS NOT NULL
      ORDER BY dibuat_pada ASC
      ''',
      [businessId, memberId],
    );

    final photosByEntryId = <String, List<AgreementPhoto>>{};
    for (final pr in photoRows) {
      final entryId = pr['buku_kas_id'] as String;
      photosByEntryId.putIfAbsent(entryId, () => []).add(
        AgreementPhoto(
          id: pr['id'] as String,
          ledgerEntryId: entryId,
          businessId: (pr['bisnis_id'] as String?) ?? businessId,
          memberId: (pr['anggota_id'] as String?) ?? memberId,
          photoPath: pr['foto_path'] as String,
          photoSource: AgreementPhotoSource.fromDbValue(
            (pr['foto_asal'] as String?) ?? 'kamera',
          ),
          note: pr['catatan'] as String?,
          createdAt: (pr['dibuat_pada'] as String?) ?? '',
        ),
      );
    }

    return rows.map((row) {
      final id = row['id'] as String;
      return DebtEntry(
        id: id,
        businessId: (row['bisnis_id'] as String?) ?? businessId,
        memberId: (row['anggota_id'] as String?) ?? memberId,
        type: LedgerEntryType.fromDbValue(row['jenis'] as String),
        amountRupiah: row['jumlah'] as int,
        debtEffectRupiah: (row['efek_utang'] as int?) ?? 0,
        harvestEffectRupiah: (row['efek_panen'] as int?) ?? 0,
        source: _parseSource((row['sumber'] as String?) ?? 'tunai'),
        createdAt: (row['dibuat_pada'] as String?) ?? '',
        dueDateYmd: row['jatuh_tempo'] as String?,
        note: row['catatan'] as String?,
        reversesId: row['membalik_id'] as String?,
        isReversed: reversedIds.contains(id),
        legacyPhotoPath: row['foto_path'] as String?,
        agreementPhotos: List.unmodifiable(photosByEntryId[id] ?? const []),
      );
    }).toList(growable: false);
  }

  /// Records a new debt (`utang_baru`) — or historical opening balance
  /// (`isOpeningBalance = true`, note contains `"saldo awal"`) — together with
  /// an optional offline agreement photo in ONE transaction (`UC-10-T1`, `T4`,
  /// `T6`).
  Future<DebtEntry> recordNewDebt({
    required String businessId,
    required String memberId,
    required int amountRupiah,
    LedgerSource source = LedgerSource.cash,
    String? dueDateYmd,
    String? note,
    bool isOpeningBalance = false,
    String? localPhotoPath,
    AgreementPhotoSource photoSource = AgreementPhotoSource.camera,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (amountRupiah <= 0) {
      throw ArgumentError.value(
        amountRupiah,
        'amountRupiah',
        'Jumlah utang harus lebih dari 0',
      );
    }

    final entryId = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final formattedNote = formatNewDebtNote(
      isOpeningBalance: isOpeningBalance,
      rawNote: note,
    );
    final cleanDue = dueDateYmd?.trim().isEmpty ?? true
        ? null
        : dueDateYmd!.trim();
    final effectiveSource = isOpeningBalance ? LedgerSource.nonCash : source;

    String? photoId;
    String? serverPhotoPath;
    if (localPhotoPath != null && localPhotoPath.trim().isNotEmpty) {
      photoId = _idGenerator.nextId();
      serverPhotoPath = 'foto_kesepakatan/$businessId/$photoId.jpg';
    }

    await _db.writeTransaction((tx) async {
      await _cashLedger.writeEntry(
        tx,
        id: entryId,
        createdAt: now,
        createdBy: actorAccountId,
        deviceCode: deviceCode,
        book: LedgerBook.collectorMember,
        type: LedgerEntryType.newDebt,
        amount: amountRupiah,
        source: effectiveSource,
        businessId: businessId,
        memberId: memberId,
        dueDate: cleanDue,
        photoPath: serverPhotoPath,
        note: formattedNote,
      );

      if (photoId != null && serverPhotoPath != null) {
        await tx.execute(
          '''
          INSERT INTO foto_kesepakatan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            kasbon_id, buku_kas_id, lahan_id, garapan_id,
            bisnis_id, anggota_id, foto_path, foto_asal, catatan
          ) VALUES (?, ?, ?, ?, NULL, ?, NULL, NULL, ?, ?, ?, ?, ?)
          ''',
          [
            photoId,
            now,
            actorAccountId,
            deviceCode,
            entryId,
            businessId,
            memberId,
            serverPhotoPath,
            photoSource.dbValue,
            formattedNote,
          ],
        );

        await tx.execute(
          '''
          INSERT INTO antrean_foto (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
          ) VALUES (?, ?, ?, ?, 'foto_kesepakatan', ?, ?, ?, 0, NULL)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            photoId,
            localPhotoPath!.trim(),
            serverPhotoPath,
          ],
        );
      }
    });

    final photos = photoId != null && serverPhotoPath != null
        ? [
            AgreementPhoto(
              id: photoId,
              ledgerEntryId: entryId,
              businessId: businessId,
              memberId: memberId,
              photoPath: serverPhotoPath,
              photoSource: photoSource,
              note: formattedNote,
              createdAt: now,
            ),
          ]
        : const <AgreementPhoto>[];

    return DebtEntry(
      id: entryId,
      businessId: businessId,
      memberId: memberId,
      type: LedgerEntryType.newDebt,
      amountRupiah: amountRupiah,
      debtEffectRupiah: amountRupiah,
      harvestEffectRupiah: 0,
      source: effectiveSource,
      createdAt: now,
      dueDateYmd: cleanDue,
      note: formattedNote,
      isReversed: false,
      legacyPhotoPath: serverPhotoPath,
      agreementPhotos: photos,
    );
  }

  /// Records a cash/transfer debt installment (`cicilan_tunai`) in a single
  /// transaction (`UC-10-T1`, `T2`, `K1`).
  ///
  /// When [paymentAmountRupiah] exceeds the current SQL debt balance:
  /// - Throws [InstallmentExceedsDebtException] when [excessAction] is `reject`.
  /// - Writes `cicilan_tunai` for the debt portion AND `titipan` for the excess
  ///   in the same transaction when [excessAction] is `storeAsDeposit`.
  Future<({DebtEntry? installmentEntry, InstallmentAllocation allocation})>
  recordInstallment({
    required String businessId,
    required String memberId,
    required int paymentAmountRupiah,
    LedgerSource source = LedgerSource.cash,
    InstallmentExcessAction excessAction = InstallmentExcessAction.reject,
    String? note,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    late InstallmentAllocation allocation;
    DebtEntry? createdInstallment;
    final cleanNote = note?.trim().isEmpty ?? true ? null : note!.trim();
    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      final balRow = await tx.get(
        '''
        SELECT COALESCE(SUM(efek_utang), 0) AS saldo_utang
        FROM buku_kas
        WHERE buku = 'pengepul_anggota'
          AND bisnis_id = ?
          AND anggota_id = ?
        ''',
        [businessId, memberId],
      );
      final currentBalance = (balRow['saldo_utang'] as int?) ?? 0;

      allocation = allocateInstallmentPayment(
        currentDebtBalance: currentBalance,
        paymentAmount: paymentAmountRupiah,
        excessAction: excessAction,
      );

      final groupId = allocation.hasExcessDeposit
          ? _idGenerator.nextId()
          : null;

      if (allocation.debtPortionRupiah > 0) {
        final instId = _idGenerator.nextId();
        await _cashLedger.writeEntry(
          tx,
          id: instId,
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.cashInstallment,
          amount: allocation.debtPortionRupiah,
          source: source,
          businessId: businessId,
          memberId: memberId,
          paymentGroupId: groupId,
          note: cleanNote,
        );
        createdInstallment = DebtEntry(
          id: instId,
          businessId: businessId,
          memberId: memberId,
          type: LedgerEntryType.cashInstallment,
          amountRupiah: allocation.debtPortionRupiah,
          debtEffectRupiah: -allocation.debtPortionRupiah,
          harvestEffectRupiah: 0,
          source: source,
          createdAt: now,
          note: cleanNote,
          isReversed: false,
        );
      }

      if (allocation.depositPortionRupiah > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.deposit,
          amount: allocation.depositPortionRupiah,
          source: source,
          businessId: businessId,
          memberId: memberId,
          paymentGroupId: groupId,
          note: cleanNote ?? 'Kelebihan cicilan jadi titipan',
        );
      }
    });

    return (
      installmentEntry: createdInstallment,
      allocation: allocation,
    );
  }

  /// Reverses an existing `buku_kas` debt entry by appending a `pembalik` row
  /// (`UC-10-T3`, `K2`).
  ///
  /// Enforces inside a single transaction that:
  /// - [reason] is non-empty.
  /// - The target entry is NOT itself a `pembalik`.
  /// - No `pembalik` row with `membalik_id = entryId` already exists (cannot
  ///   reverse the same row twice).
  Future<DebtEntry> reverseDebtEntry({
    required String entryId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError.value(reason, 'reason', 'Alasan pembatalan wajib diisi');
    }

    late DebtEntry reversalEntry;
    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      final original = await tx.getOptional(
        '''
        SELECT id, bisnis_id, anggota_id, jenis, jumlah, efek_utang, efek_panen
        FROM buku_kas
        WHERE id = ?
        ''',
        [entryId],
      );
      if (original == null) {
        throw StateError('Baris buku_kas tidak ditemukan: $entryId');
      }

      final origType = LedgerEntryType.fromDbValue(original['jenis'] as String);
      final existingRev = await tx.getOptional(
        'SELECT id FROM buku_kas WHERE membalik_id = ? LIMIT 1',
        [entryId],
      );
      final reversedSet = existingRev != null ? {entryId} : <String>{};

      if (!canReverseLedgerEntry(
        entryId: entryId,
        type: origType,
        alreadyReversedIds: reversedSet,
      )) {
        throw AlreadyReversedException(entryId);
      }

      final reversalId = _idGenerator.nextId();
      final effects = await _cashLedger.writeReversal(
        tx,
        id: reversalId,
        createdAt: now,
        createdBy: actorAccountId,
        deviceCode: deviceCode,
        reversesId: entryId,
        note: cleanReason,
      );

      reversalEntry = DebtEntry(
        id: reversalId,
        businessId: (original['bisnis_id'] as String?) ?? '',
        memberId: (original['anggota_id'] as String?) ?? '',
        type: LedgerEntryType.reversal,
        amountRupiah: original['jumlah'] as int,
        debtEffectRupiah: effects.debtEffect,
        harvestEffectRupiah: effects.harvestEffect,
        source: LedgerSource.nonCash,
        createdAt: now,
        note: cleanReason,
        reversesId: entryId,
        isReversed: false,
      );
    });

    return reversalEntry;
  }

  /// Appends a follow-up agreement photo to `foto_kesepakatan` + `antrean_foto`
  /// in one transaction (`UC-10-T6`, K5).
  ///
  /// NEVER modifies `buku_kas`, guaranteeing the recorded debt amount cannot
  /// change when a photo is added later.
  Future<AgreementPhoto> attachAgreementPhoto({
    required String businessId,
    required String memberId,
    required String ledgerEntryId,
    required String localPhotoPath,
    AgreementPhotoSource photoSource = AgreementPhotoSource.camera,
    String? note,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanPath = localPhotoPath.trim();
    if (cleanPath.isEmpty) {
      throw ArgumentError.value(
        localPhotoPath,
        'localPhotoPath',
        'Path foto wajib diisi',
      );
    }

    final existing = await _db.getOptional(
      'SELECT id FROM buku_kas WHERE id = ? AND bisnis_id = ? AND anggota_id = ?',
      [ledgerEntryId, businessId, memberId],
    );
    if (existing == null) {
      throw StateError('Catatan utang tidak ditemukan: $ledgerEntryId');
    }

    final photoId = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final serverPath = 'foto_kesepakatan/$businessId/$photoId.jpg';
    final cleanNote = note?.trim().isEmpty ?? true ? null : note!.trim();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO foto_kesepakatan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          kasbon_id, buku_kas_id, lahan_id, garapan_id,
          bisnis_id, anggota_id, foto_path, foto_asal, catatan
        ) VALUES (?, ?, ?, ?, NULL, ?, NULL, NULL, ?, ?, ?, ?, ?)
        ''',
        [
          photoId,
          now,
          actorAccountId,
          deviceCode,
          ledgerEntryId,
          businessId,
          memberId,
          serverPath,
          photoSource.dbValue,
          cleanNote,
        ],
      );

      await tx.execute(
        '''
        INSERT INTO antrean_foto (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
        ) VALUES (?, ?, ?, ?, 'foto_kesepakatan', ?, ?, ?, 0, NULL)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          photoId,
          cleanPath,
          serverPath,
        ],
      );
    });

    return AgreementPhoto(
      id: photoId,
      ledgerEntryId: ledgerEntryId,
      businessId: businessId,
      memberId: memberId,
      photoPath: serverPath,
      photoSource: photoSource,
      note: cleanNote,
      createdAt: now,
    );
  }

  /// Updates `anggota.keadaan_utang` (`normal`, `dipersoalkan`, `dibekukan`)
  /// and optional `ahli_waris` (required when `dibekukan`), writing an audit
  /// entry to `riwayat_perubahan` in ONE transaction (`UC-10-T4`).
  Future<void> updateMemberDebtState({
    required String businessId,
    required String memberId,
    required DebtState newState,
    String? heirName,
    String? reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanHeir = heirName?.trim().isEmpty ?? true ? null : heirName!.trim();
    if (newState == DebtState.frozen && cleanHeir == null) {
      throw ArgumentError('Nama ahli waris wajib diisi saat membekukan utang');
    }

    final now = _clock.nowIsoUtc();
    final cleanReason = reason?.trim().isEmpty ?? true ? null : reason!.trim();

    await _db.writeTransaction((tx) async {
      final row = await tx.getOptional(
        'SELECT keadaan_utang, ahli_waris FROM anggota WHERE id = ? AND bisnis_id = ?',
        [memberId, businessId],
      );
      if (row == null) {
        throw StateError('Anggota tidak ditemukan: $memberId');
      }
      final oldState = (row['keadaan_utang'] as String?) ?? 'normal';
      final oldHeir = row['ahli_waris'] as String?;
      final nextHeir = newState == DebtState.frozen ? cleanHeir : oldHeir;

      await tx.execute(
        '''
        UPDATE anggota
        SET keadaan_utang = ?, ahli_waris = ?
        WHERE id = ? AND bisnis_id = ?
        ''',
        [newState.dbValue, nextHeir, memberId, businessId],
      );

      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, lahan_id, tabel, baris_id, kolom,
          nilai_lama, nilai_baru, alasan
        ) VALUES (?, ?, ?, ?, ?, NULL, 'anggota', ?, 'keadaan_utang', ?, ?, ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          businessId,
          memberId,
          oldState,
          newState.dbValue,
          cleanReason,
        ],
      );

      if (nextHeir != oldHeir) {
        await tx.execute(
          '''
          INSERT INTO riwayat_perubahan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, lahan_id, tabel, baris_id, kolom,
            nilai_lama, nilai_baru, alasan
          ) VALUES (?, ?, ?, ?, ?, NULL, 'anggota', ?, 'ahli_waris', ?, ?, ?)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            businessId,
            memberId,
            oldHeir,
            nextHeir,
            cleanReason,
          ],
        );
      }
    });
  }

  LedgerSource _parseSource(String dbValue) {
    return LedgerSource.values.firstWhere(
      (s) => s.dbValue == dbValue,
      orElse: () => LedgerSource.cash,
    );
  }
}

final debtRepositoryProvider = Provider<DebtRepository>((ref) {
  return DebtRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
