import 'package:sqlite_async/sqlite_async.dart';

/// Ledger book types matching `buku_kas.buku` in `docs/skema-data.md`.
enum LedgerBook {
  collectorMember('pengepul_anggota'),
  workerOwner('penggarap_pemilik');

  final String dbValue;
  const LedgerBook(this.dbValue);
}

/// Payment/source types matching `buku_kas.sumber` in `docs/skema-data.md`.
enum LedgerSource {
  cash('tunai'),
  transfer('transfer'),
  deposit('titipan'),
  nonCash('bukan_uang');

  final String dbValue;
  const LedgerSource(this.dbValue);
}

/// Ledger entry types matching `buku_kas.jenis` in `docs/skema-data.md`.
enum LedgerEntryType {
  harvestValue('nilai_panen'),
  cashPayment('bayar_tunai'),
  advancePayment('uang_muka'),
  deposit('titipan'),
  useDeposit('pakai_titipan'),
  roundDown('pembulatan_turun'),
  roundUp('pembulatan_naik'),
  payOwner('bayar_pemilik'),
  newDebt('utang_baru'),
  debtDeduction('potong_utang'),
  cashInstallment('cicilan_tunai'),
  ownerShare('bagian_pemilik'),
  remittanceReceived('setoran_diterima'),
  workerBorneCost('biaya_ditanggung_penggarap'),
  reimbursement('penggantian'),
  payReimbursement('bayar_penggantian'),
  loan('pinjaman'),
  payLoan('bayar_pinjaman'),

  /// The owner pays out a share they still held for the worker (`UC-24`).
  payWorkerShare('bayar_bagian_penggarap'),
  reversal('pembalik');

  final String dbValue;
  const LedgerEntryType(this.dbValue);

  static LedgerEntryType fromDbValue(String value) {
    return LedgerEntryType.values.firstWhere(
      (type) => type.dbValue == value,
      orElse: () => throw ArgumentError.value(value, 'value', 'Unknown jenis'),
    );
  }
}

/// The five signed Rupiah effect columns stored on every `buku_kas` row.
class LedgerEffects {
  final int harvestEffect;
  final int debtEffect;
  final int shareEffect;
  final int reimbursementEffect;
  final int loanEffect;

  const LedgerEffects({
    this.harvestEffect = 0,
    this.debtEffect = 0,
    this.shareEffect = 0,
    this.reimbursementEffect = 0,
    this.loanEffect = 0,
  });

  /// Computes the five effect columns for a non-reversal [type] and positive
  /// [amount] according to `docs/skema-data.md`.
  factory LedgerEffects.forType(LedgerEntryType type, int amount) {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'Amount must be positive');
    }

    return switch (type) {
      LedgerEntryType.harvestValue => LedgerEffects(harvestEffect: amount),
      LedgerEntryType.cashPayment => LedgerEffects(harvestEffect: -amount),
      LedgerEntryType.advancePayment => LedgerEffects(harvestEffect: -amount),
      LedgerEntryType.deposit => LedgerEffects(harvestEffect: -amount),
      LedgerEntryType.useDeposit => LedgerEffects(harvestEffect: amount),
      LedgerEntryType.roundDown => LedgerEffects(harvestEffect: -amount),
      LedgerEntryType.roundUp => LedgerEffects(harvestEffect: amount),
      LedgerEntryType.payOwner => LedgerEffects(harvestEffect: -amount),
      LedgerEntryType.newDebt => LedgerEffects(debtEffect: amount),
      LedgerEntryType.debtDeduction => LedgerEffects(
        harvestEffect: -amount,
        debtEffect: -amount,
      ),
      LedgerEntryType.cashInstallment => LedgerEffects(debtEffect: -amount),
      LedgerEntryType.ownerShare => LedgerEffects(shareEffect: amount),
      LedgerEntryType.remittanceReceived => LedgerEffects(shareEffect: -amount),
      LedgerEntryType.workerBorneCost => LedgerEffects(shareEffect: amount),
      LedgerEntryType.reimbursement => LedgerEffects(
        reimbursementEffect: amount,
      ),
      LedgerEntryType.payReimbursement => LedgerEffects(
        reimbursementEffect: -amount,
      ),
      LedgerEntryType.loan => LedgerEffects(loanEffect: amount),
      LedgerEntryType.payLoan => LedgerEffects(loanEffect: -amount),
      LedgerEntryType.payWorkerShare => LedgerEffects(shareEffect: amount),
      LedgerEntryType.reversal => throw ArgumentError(
        'Use LedgerEffects.negated() with the original row for pembalik',
      ),
    };
  }

  /// Negates all five effect columns for a `pembalik` (reversal) entry.
  LedgerEffects negated() {
    return LedgerEffects(
      harvestEffect: -harvestEffect,
      debtEffect: -debtEffect,
      shareEffect: -shareEffect,
      reimbursementEffect: -reimbursementEffect,
      loanEffect: -loanEffect,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LedgerEffects &&
        other.harvestEffect == harvestEffect &&
        other.debtEffect == debtEffect &&
        other.shareEffect == shareEffect &&
        other.reimbursementEffect == reimbursementEffect &&
        other.loanEffect == loanEffect;
  }

  @override
  int get hashCode => Object.hash(
    harvestEffect,
    debtEffect,
    shareEffect,
    reimbursementEffect,
    loanEffect,
  );

  @override
  String toString() =>
      'LedgerEffects(harvest: $harvestEffect, debt: $debtEffect, '
      'share: $shareEffect, reimbursement: $reimbursementEffect, '
      'loan: $loanEffect)';
}

/// Append-only writer for the `buku_kas` table.
///
/// Rows are never updated or deleted; cancellations append a `pembalik` row.
class CashLedger {
  const CashLedger();

  /// Inserts a standard (non-reversal) row into `buku_kas` with effect columns
  /// derived automatically from [type] and [amount].
  Future<LedgerEffects> writeEntry(
    SqliteWriteContext db, {
    required String id,
    required String createdAt,
    required String createdBy,
    required String deviceCode,
    required LedgerBook book,
    required LedgerEntryType type,
    required int amount,
    required LedgerSource source,
    String? businessId,
    String? memberId,
    String? plotId,
    String? tenancyId,
    String? rootReceiptId,
    String? plotReceiptId,
    String? paymentGroupId,
    String? cashAdvanceId,
    String? remittanceId,
    String? dueDate,
    String? photoPath,
    String? note,
  }) async {
    if (type == LedgerEntryType.reversal) {
      throw ArgumentError('Use writeReversal() for pembalik entries');
    }

    final effects = LedgerEffects.forType(type, amount);

    await _insertRow(
      db,
      id: id,
      createdAt: createdAt,
      createdBy: createdBy,
      deviceCode: deviceCode,
      book: book.dbValue,
      businessId: businessId,
      memberId: memberId,
      plotId: plotId,
      tenancyId: tenancyId,
      type: type.dbValue,
      amount: amount,
      effects: effects,
      rootReceiptId: rootReceiptId,
      plotReceiptId: plotReceiptId,
      source: source.dbValue,
      reversesId: null,
      paymentGroupId: paymentGroupId,
      cashAdvanceId: cashAdvanceId,
      remittanceId: remittanceId,
      dueDate: dueDate,
      photoPath: photoPath,
      note: note,
    );

    return effects;
  }

  /// Inserts a `pembalik` row that cancels the existing `buku_kas` row with
  /// [reversesId] by writing the exact negated effects.
  Future<LedgerEffects> writeReversal(
    SqliteWriteContext db, {
    required String id,
    required String createdAt,
    required String createdBy,
    required String deviceCode,
    required String reversesId,
    String? note,
  }) async {
    if (reversesId.isEmpty) {
      throw ArgumentError.value(
        reversesId,
        'reversesId',
        'membalik_id is required for pembalik',
      );
    }

    final original = await db.getOptional(
      'SELECT * FROM buku_kas WHERE id = ?',
      [reversesId],
    );
    if (original == null) {
      throw StateError('Original buku_kas row not found: $reversesId');
    }
    if (original['jenis'] == LedgerEntryType.reversal.dbValue) {
      throw StateError('Cannot reverse a pembalik row: $reversesId');
    }
    final existingReversal = await db.getOptional(
      'SELECT id FROM buku_kas WHERE membalik_id = ? LIMIT 1',
      [reversesId],
    );
    if (existingReversal != null) {
      throw StateError('buku_kas row already reversed: $reversesId');
    }

    final originalEffects = LedgerEffects(
      harvestEffect: (original['efek_panen'] as int?) ?? 0,
      debtEffect: (original['efek_utang'] as int?) ?? 0,
      shareEffect: (original['efek_bagian'] as int?) ?? 0,
      reimbursementEffect: (original['efek_ganti'] as int?) ?? 0,
      loanEffect: (original['efek_pinjam'] as int?) ?? 0,
    );
    final reversedEffects = originalEffects.negated();
    final amount = original['jumlah'] as int;

    await _insertRow(
      db,
      id: id,
      createdAt: createdAt,
      createdBy: createdBy,
      deviceCode: deviceCode,
      book: original['buku'] as String,
      businessId: original['bisnis_id'] as String?,
      memberId: original['anggota_id'] as String?,
      plotId: original['lahan_id'] as String?,
      tenancyId: original['garapan_id'] as String?,
      type: LedgerEntryType.reversal.dbValue,
      amount: amount,
      effects: reversedEffects,
      rootReceiptId: original['nota_akar_id'] as String?,
      plotReceiptId: original['nota_lahan_id'] as String?,
      source: LedgerSource.nonCash.dbValue,
      reversesId: reversesId,
      paymentGroupId: original['kelompok_bayar_id'] as String?,
      cashAdvanceId: original['kasbon_id'] as String?,
      remittanceId: original['setoran_id'] as String?,
      dueDate: original['jatuh_tempo'] as String?,
      photoPath: null,
      note: note,
    );

    return reversedEffects;
  }

  /// Reverses the `pakai_titipan` row paired with [paymentRowId] when that row
  /// is a `bayar_tunai` funded from the member's deposit, so the deposit comes
  /// back together with the reversed payment. Does nothing for other rows.
  ///
  /// The pair carries no `nota_akar_id` on the `pakai_titipan` side, so it is
  /// matched by `kelompok_bayar_id` and `jumlah`.
  Future<bool> reversePairedDepositUse(
    SqliteWriteContext db, {
    required String id,
    required String createdAt,
    required String createdBy,
    required String deviceCode,
    required String paymentRowId,
    String? note,
  }) async {
    final pair = await db.getOptional(
      '''
      SELECT pakai.id
      FROM buku_kas bayar
      JOIN buku_kas pakai
        ON pakai.kelompok_bayar_id = bayar.kelompok_bayar_id
       AND pakai.jumlah = bayar.jumlah
       AND pakai.jenis = 'pakai_titipan'
      WHERE bayar.id = ?
        AND bayar.jenis = 'bayar_tunai'
        AND bayar.sumber = 'titipan'
        AND NOT EXISTS (
          SELECT 1 FROM buku_kas rev WHERE rev.membalik_id = pakai.id
        )
      LIMIT 1
      ''',
      [paymentRowId],
    );
    if (pair == null) return false;
    await writeReversal(
      db,
      id: id,
      createdAt: createdAt,
      createdBy: createdBy,
      deviceCode: deviceCode,
      reversesId: pair['id'] as String,
      note: note,
    );
    return true;
  }

  /// Single source of truth for a member's collector debt balance (`SUM(efek_utang)`).
  Future<int> queryMemberDebtBalance(
    SqliteReadContext db, {
    required String businessId,
    required String memberId,
  }) async {
    final row = await db.get(
      '''
      SELECT COALESCE(SUM(efek_utang), 0) AS saldo_utang
      FROM buku_kas
      WHERE buku = 'pengepul_anggota'
        AND bisnis_id = ?
        AND anggota_id = ?
      ''',
      [businessId, memberId],
    );
    return (row['saldo_utang'] as int?) ?? 0;
  }

  /// Single source of truth for a member's collector deposit (`titipan`) credit,
  /// accounting for `titipan`, `pakai_titipan`, and any `pembalik` rows that
  /// reverse them (`ENH-10`).
  Future<int> queryMemberDepositBalance(
    SqliteReadContext db, {
    required String businessId,
    required String memberId,
  }) async {
    final row = await db.get(
      '''
      SELECT COALESCE(SUM(
        CASE
          WHEN b.jenis IN ('titipan', 'pakai_titipan') THEN -b.efek_panen
          WHEN b.jenis = 'pembalik'
            AND orig.jenis IN ('titipan', 'pakai_titipan') THEN -b.efek_panen
          ELSE 0
        END
      ), 0) AS saldo_titipan
      FROM buku_kas b
      LEFT JOIN buku_kas orig ON orig.id = b.membalik_id
      WHERE b.buku = 'pengepul_anggota'
        AND b.bisnis_id = ?
        AND b.anggota_id = ?
      ''',
      [businessId, memberId],
    );
    final raw = (row['saldo_titipan'] as int?) ?? 0;
    return raw > 0 ? raw : 0;
  }

  Future<void> _insertRow(
    SqliteWriteContext db, {
    required String id,
    required String createdAt,
    required String createdBy,
    required String deviceCode,
    required String book,
    required String? businessId,
    required String? memberId,
    required String? plotId,
    required String? tenancyId,
    required String type,
    required int amount,
    required LedgerEffects effects,
    required String? rootReceiptId,
    required String? plotReceiptId,
    required String source,
    required String? reversesId,
    required String? paymentGroupId,
    required String? cashAdvanceId,
    required String? remittanceId,
    required String? dueDate,
    required String? photoPath,
    required String? note,
  }) {
    return db.execute(
      '''
      INSERT INTO buku_kas (
        id,
        dibuat_pada,
        dibuat_oleh,
        kode_hp,
        buku,
        bisnis_id,
        anggota_id,
        lahan_id,
        garapan_id,
        jenis,
        jumlah,
        efek_panen,
        efek_utang,
        efek_bagian,
        efek_ganti,
        efek_pinjam,
        nota_akar_id,
        nota_lahan_id,
        sumber,
        membalik_id,
        kelompok_bayar_id,
        kasbon_id,
        setoran_id,
        jatuh_tempo,
        foto_path,
        catatan
      ) VALUES (
        ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
      )
      ''',
      [
        id,
        createdAt,
        createdBy,
        deviceCode,
        book,
        businessId,
        memberId,
        plotId,
        tenancyId,
        type,
        amount,
        effects.harvestEffect,
        effects.debtEffect,
        effects.shareEffect,
        effects.reimbursementEffect,
        effects.loanEffect,
        rootReceiptId,
        plotReceiptId,
        source,
        reversesId,
        paymentGroupId,
        cashAdvanceId,
        remittanceId,
        dueDate,
        photoPath,
        note,
      ],
    );
  }
}
