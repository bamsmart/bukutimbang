import 'dart:math';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/debts/domain/debt_models.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Repository for UC-11 (single & multi-receipt payment, overpayment handling,
/// payment cancellation via `pembalik`, and duplicate offline payment
/// detection/resolution). All reads and writes target local SQLite.
class PaymentRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final CashLedger _cashLedger;

  const PaymentRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
    CashLedger cashLedger = const CashLedger(),
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator,
       _cashLedger = cashLedger;

  static const Set<String> _paymentTypes = {
    'bayar_tunai',
    'uang_muka',
    'potong_utang',
    'pembulatan_turun',
    'pembulatan_naik',
    'bayar_pemilik',
  };

  /// Computes a member's current debt balance from `buku_kas`.
  Future<int> getMemberDebtBalance({
    required String businessId,
    required String memberId,
  }) => _queryDebtBalance(_db, businessId: businessId, memberId: memberId);

  Future<int> _queryDebtBalance(
    SqliteReadContext db, {
    required String businessId,
    required String memberId,
  }) => _cashLedger.queryMemberDebtBalance(
    db,
    businessId: businessId,
    memberId: memberId,
  );

  /// Computes a member's current deposit (`titipan`) credit from `buku_kas`,
  /// properly accounting for `titipan`, `pakai_titipan`, AND any `pembalik`
  /// rows that reverse them.
  Future<int> getMemberDepositBalance({
    required String businessId,
    required String memberId,
  }) => _queryDepositBalance(_db, businessId: businessId, memberId: memberId);

  Future<int> _queryDepositBalance(
    SqliteReadContext db, {
    required String businessId,
    required String memberId,
  }) => _cashLedger.queryMemberDepositBalance(
    db,
    businessId: businessId,
    memberId: memberId,
  );

  /// Computes total active `bagian_pemilik` linked to [receiptId] in
  /// `nota_lahan` so R6 never deducts member debt from the plot owner's share.
  Future<int> _queryOwnerSharesForReceipt(
    SqliteReadContext db,
    String receiptId,
  ) async {
    final row = await db.get(
      '''
      SELECT COALESCE(SUM(COALESCE(bagian_pemilik, 0)), 0) AS total_pemilik
      FROM nota_lahan
      WHERE nota_id = ?
        AND dibatalkan_pada IS NULL
      ''',
      [receiptId],
    );
    return (row['total_pemilik'] as int?) ?? 0;
  }

  /// Debt deductions still in force (not reversed) on one receipt, counted
  /// against R6 however many times the receipt is paid.
  Future<int> _queryActiveDebtDeductions(
    SqliteReadContext db, {
    required String businessId,
    required String rootReceiptId,
  }) async {
    final row = await db.get(
      '''
      SELECT COALESCE(SUM(b.jumlah), 0) AS total
      FROM buku_kas b
      WHERE b.buku = 'pengepul_anggota'
        AND b.bisnis_id = ?
        AND b.nota_akar_id = ?
        AND b.jenis = 'potong_utang'
        AND NOT EXISTS (
          SELECT 1 FROM buku_kas rev WHERE rev.membalik_id = b.id
        )
      ''',
      [businessId, rootReceiptId],
    );
    return row['total'] as int;
  }

  /// Loads complete payment summary, R6 debt limit, R7 status, payment history
  /// groups, and any duplicate payment alert for [receiptId].
  Future<ReceiptPaymentSummary?> getReceiptPaymentSummary(
    String receiptId,
  ) async {
    return _loadReceiptPaymentSummary(_db, receiptId);
  }

  Future<ReceiptPaymentSummary?> _loadReceiptPaymentSummary(
    SqliteReadContext db,
    String receiptId,
  ) async {
    final row = await db.getOptional(
      '''
      SELECT n.id, n.bisnis_id, n.anggota_id, n.nomor, n.total_netto_gram,
             n.total_nilai, n.nota_akar_id,
             COALESCE(a.nama, '') AS anggota_nama,
             COALESCE(a.keadaan_utang, 'normal') AS keadaan_utang
      FROM nota n
      LEFT JOIN anggota a ON a.id = n.anggota_id
      WHERE n.id = ?
      ''',
      [receiptId],
    );
    if (row == null) return null;

    final businessId = row['bisnis_id'] as String;
    final memberId = row['anggota_id'] as String;
    final rootReceiptId = row['nota_akar_id'] as String;
    final totalValue = row['total_nilai'] as int?;
    final memberName = (row['anggota_nama'] as String?) ?? '';
    final receiptNumber = (row['nomor'] as String?) ?? '';
    final debtState = DebtState.fromDbValue(
      (row['keadaan_utang'] as String?) ?? 'normal',
    );

    final ownerShares = await _queryOwnerSharesForReceipt(db, receiptId);
    final debtDeducted = await _queryActiveDebtDeductions(
      db,
      businessId: businessId,
      rootReceiptId: rootReceiptId,
    );
    final debtBalance = await _queryDebtBalance(
      db,
      businessId: businessId,
      memberId: memberId,
    );
    final depositBalance = await _queryDepositBalance(
      db,
      businessId: businessId,
      memberId: memberId,
    );

    final ledgerRows = await db.getAll(
      '''
      SELECT id, dibuat_pada, kode_hp, jenis, jumlah, efek_panen, efek_utang,
             sumber, membalik_id, kelompok_bayar_id, catatan
      FROM buku_kas
      WHERE buku = 'pengepul_anggota'
        AND bisnis_id = ?
        AND nota_akar_id = ?
      ORDER BY dibuat_pada ASC
      ''',
      [businessId, rootReceiptId],
    );

    final reversedIds = <String>{};
    var remainingBill = 0;
    for (final r in ledgerRows) {
      remainingBill += (r['efek_panen'] as int?) ?? 0;
      final rev = r['membalik_id'] as String?;
      if (rev != null && rev.isNotEmpty) {
        reversedIds.add(rev);
      }
    }

    // Group payment rows by `kelompok_bayar_id` (falling back to row `id`).
    final grouped = <String, List<Map<String, Object?>>>{};
    for (final r in ledgerRows) {
      final jenis = r['jenis'] as String;
      if (!_paymentTypes.contains(jenis)) continue;
      final groupKey = (r['kelompok_bayar_id'] as String?)?.isNotEmpty == true
          ? r['kelompok_bayar_id'] as String
          : r['id'] as String;
      grouped.putIfAbsent(groupKey, () => []).add(r);
    }

    final paymentGroups = <PaymentGroupSummary>[];
    var totalPaidActive = 0;
    var hasAnyActivePayment = false;

    for (final entry in grouped.entries) {
      final rowsInGroup = entry.value;
      final rowIds = rowsInGroup.map((r) => r['id'] as String).toList();
      final isCancelled = rowIds.every(reversedIds.contains);

      var cashOrTransfer = 0;
      var debtCut = 0;
      var depositUsed = 0;
      var roundDown = 0;
      var roundUp = 0;
      LedgerSource primarySource = LedgerSource.cash;
      String? note;

      for (final r in rowsInGroup) {
        final jenis = r['jenis'] as String;
        final amount = r['jumlah'] as int;
        final sumber = r['sumber'] as String;
        final rNote = r['catatan'] as String?;
        if (note == null && rNote != null && rNote.trim().isNotEmpty) {
          note = rNote.trim();
        }
        if (jenis == 'bayar_tunai' || jenis == 'uang_muka') {
          if (sumber == LedgerSource.deposit.dbValue) {
            depositUsed += amount;
          } else {
            cashOrTransfer += amount;
            primarySource = sumber == LedgerSource.transfer.dbValue
                ? LedgerSource.transfer
                : LedgerSource.cash;
          }
        } else if (jenis == 'potong_utang') {
          debtCut += amount;
        } else if (jenis == 'pembulatan_turun') {
          roundDown += amount;
        } else if (jenis == 'pembulatan_naik') {
          roundUp += amount;
        } else if (jenis == 'bayar_pemilik') {
          cashOrTransfer += amount;
        }
      }

      final summary = PaymentGroupSummary(
        groupId: entry.key,
        deviceCode: (rowsInGroup.first['kode_hp'] as String?) ?? '',
        createdAt: (rowsInGroup.first['dibuat_pada'] as String?) ?? '',
        primarySource: primarySource,
        cashOrTransferRupiah: cashOrTransfer,
        debtDeductionRupiah: debtCut,
        depositUsedRupiah: depositUsed,
        roundingDownRupiah: roundDown,
        roundingUpRupiah: roundUp,
        isCancelled: isCancelled,
        rowIds: rowIds,
        note: note,
      );
      paymentGroups.add(summary);

      if (!isCancelled) {
        hasAnyActivePayment = true;
        totalPaidActive += summary.totalAppliedToReceipt;
      }
    }

    final status = HitungBayar.statusBayar(
      sisa: remainingBill,
      adaPembayaran: hasAnyActivePayment,
    );

    final maxDebtDeduction = totalValue == null
        ? 0
        : HitungBayar.batasPotongUtang(
            sisaUtang: debtBalance,
            sisaTagihan: remainingBill,
            totalNilai: totalValue,
            jumlahBagianPemilik: ownerShares,
            sudahPotongUtang: debtDeducted,
          );

    final activeGroups = paymentGroups
        .where((g) => !g.isCancelled)
        .toList(growable: false);
    final duplicateAlert = HitungBayar.deteksiBayarGanda(
      receiptId: receiptId,
      rootReceiptId: rootReceiptId,
      receiptNumber: receiptNumber,
      memberId: memberId,
      memberName: memberName,
      remainingBillRupiah: remainingBill,
      activePaymentGroups: activeGroups,
    );

    return ReceiptPaymentSummary(
      receiptId: receiptId,
      businessId: businessId,
      rootReceiptId: rootReceiptId,
      receiptNumber: receiptNumber,
      memberId: memberId,
      memberName: memberName,
      memberDebtState: debtState,
      totalNettoGram: (row['total_netto_gram'] as int?) ?? 0,
      totalValueRupiah: totalValue,
      ownerSharesTotalRupiah: ownerShares,
      totalPaidRupiah: totalPaidActive,
      remainingBillRupiah: remainingBill,
      status: status,
      memberDebtBalanceRupiah: debtBalance,
      memberDepositBalanceRupiah: depositBalance,
      maxDebtDeductionRupiah: maxDebtDeduction,
      paymentGroups: paymentGroups,
      duplicateAlert: duplicateAlert,
    );
  }

  /// Pays a single locked receipt in ONE SQLite transaction (`UC-11-T2`,
  /// K1–K3). All resulting `buku_kas` rows share one `kelompok_bayar_id`.
  Future<({String paymentGroupId, SingleReceiptPaymentPlan plan})> payReceipt({
    required String receiptId,
    int debtDeductionRupiah = 0,
    int depositUsedRupiah = 0,
    int cashOrTransferRupiah = 0,
    LedgerSource cashSource = LedgerSource.cash,
    int roundingDownRupiah = 0,
    int roundingUpRupiah = 0,
    OverpaymentAction? overpaymentAction,
    String? receiverOrNote,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    late String groupId;
    late SingleReceiptPaymentPlan plan;

    await _db.writeTransaction((tx) async {
      final summary = await _loadReceiptPaymentSummary(tx, receiptId);
      if (summary == null) {
        throw StateError('Nota tidak ditemukan: $receiptId');
      }
      if (summary.totalValueRupiah == null) {
        throw StateError(
          'Nota masih menunggu harga; gunakan uang muka di UC-12',
        );
      }

      plan = HitungBayar.rencanakanBayarSatuNota(
        sisaTagihan: summary.remainingBillRupiah,
        totalNilai: summary.totalValueRupiah!,
        sisaUtang: summary.memberDebtBalanceRupiah,
        saldoTitipan: summary.memberDepositBalanceRupiah,
        jumlahBagianPemilik: summary.ownerSharesTotalRupiah,
        sudahPotongUtang: await _queryActiveDebtDeductions(
          tx,
          businessId: summary.businessId,
          rootReceiptId: summary.rootReceiptId,
        ),
        potongUtang: debtDeductionRupiah,
        pakaiTitipan: depositUsedRupiah,
        bayarTunai: cashOrTransferRupiah,
        pembulatanTurun: roundingDownRupiah,
        pembulatanNaik: roundingUpRupiah,
        aksiKelebihan: overpaymentAction,
      );

      final now = _clock.nowIsoUtc();
      final cleanNote = receiverOrNote?.trim().isEmpty ?? true
          ? null
          : receiverOrNote!.trim();
      groupId = _idGenerator.nextId();

      if (plan.potongUtang > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.debtDeduction,
          amount: plan.potongUtang,
          source: LedgerSource.nonCash,
          businessId: summary.businessId,
          memberId: summary.memberId,
          rootReceiptId: summary.rootReceiptId,
          paymentGroupId: groupId,
          note: cleanNote,
        );
      }

      if (plan.pakaiTitipan > 0) {
        // Per `docs/skema-data.md`: `pakai_titipan` (efek_panen +) is ALWAYS
        // paired with `bayar_tunai` with `sumber = titipan` (efek_panen -).
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.useDeposit,
          amount: plan.pakaiTitipan,
          source: LedgerSource.deposit,
          businessId: summary.businessId,
          memberId: summary.memberId,
          paymentGroupId: groupId,
          note: cleanNote,
        );
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.cashPayment,
          amount: plan.pakaiTitipan,
          source: LedgerSource.deposit,
          businessId: summary.businessId,
          memberId: summary.memberId,
          rootReceiptId: summary.rootReceiptId,
          paymentGroupId: groupId,
          note: cleanNote,
        );
      }

      if (plan.pembulatanTurun > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.roundDown,
          amount: plan.pembulatanTurun,
          source: LedgerSource.nonCash,
          businessId: summary.businessId,
          memberId: summary.memberId,
          rootReceiptId: summary.rootReceiptId,
          paymentGroupId: groupId,
          note: cleanNote,
        );
      }

      if (plan.pembulatanNaik > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.roundUp,
          amount: plan.pembulatanNaik,
          source: LedgerSource.nonCash,
          businessId: summary.businessId,
          memberId: summary.memberId,
          rootReceiptId: summary.rootReceiptId,
          paymentGroupId: groupId,
          note: cleanNote,
        );
      }

      if (plan.tunaiUntukNota > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.cashPayment,
          amount: plan.tunaiUntukNota,
          source: cashSource,
          businessId: summary.businessId,
          memberId: summary.memberId,
          rootReceiptId: summary.rootReceiptId,
          paymentGroupId: groupId,
          note: cleanNote,
        );
      }

      if (plan.kelebihan > 0) {
        if (plan.aksiKelebihan == OverpaymentAction.deposit) {
          await _cashLedger.writeEntry(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            book: LedgerBook.collectorMember,
            type: LedgerEntryType.deposit,
            amount: plan.kelebihan,
            source: cashSource,
            businessId: summary.businessId,
            memberId: summary.memberId,
            paymentGroupId: groupId,
            note: cleanNote,
          );
        } else {
          await _cashLedger.writeEntry(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            book: LedgerBook.collectorMember,
            type: LedgerEntryType.newDebt,
            amount: plan.kelebihan,
            source: cashSource,
            businessId: summary.businessId,
            memberId: summary.memberId,
            paymentGroupId: groupId,
            note: cleanNote,
          );
        }
      }
    });

    return (paymentGroupId: groupId, plan: plan);
  }

  /// Pays multiple selected unpaid receipts for the same member in ONE SQLite
  /// transaction (`UC-11-T5`, K4), allocating oldest-first and enforcing R6
  /// per receipt. Every row shares one `kelompok_bayar_id`.
  Future<({String paymentGroupId, MultiReceiptPaymentPlan plan})>
  payMultipleReceipts({
    required String businessId,
    required String memberId,
    required List<String> receiptIds,
    required int cashOrTransferRupiah,
    LedgerSource cashSource = LedgerSource.cash,
    Map<String, int> debtDeductionPerReceipt = const {},
    bool autoApplyDebtDeduction = false,
    int depositUsedRupiah = 0,
    OverpaymentAction? overpaymentAction,
    String? receiverOrNote,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    late String groupId;
    late MultiReceiptPaymentPlan plan;

    await _db.writeTransaction((tx) async {
      final memberRow = await tx.getOptional(
        'SELECT COALESCE(keadaan_utang, \'normal\') AS keadaan_utang FROM anggota WHERE id = ?',
        [memberId],
      );
      final debtState = DebtState.fromDbValue(
        (memberRow?['keadaan_utang'] as String?) ?? 'normal',
      );
      final debtBalance = await _queryDebtBalance(
        tx,
        businessId: businessId,
        memberId: memberId,
      );
      final depositBalance = await _queryDepositBalance(
        tx,
        businessId: businessId,
        memberId: memberId,
      );

      final targets = <MultiReceiptTarget>[];
      for (final id in receiptIds) {
        final row = await tx.getOptional(
          '''
          SELECT n.id, n.nomor, n.total_nilai, n.nota_akar_id,
                 COALESCE(n.dikunci_pada, n.dibuat_pada) AS sort_ts,
                 COALESCE(s.tanggal, '') AS sesi_tanggal
          FROM nota n
          LEFT JOIN sesi_timbang s ON s.id = n.sesi_id
          WHERE n.id = ?
            AND n.bisnis_id = ?
            AND n.anggota_id = ?
            AND n.status = 'terkunci'
          ''',
          [id, businessId, memberId],
        );
        if (row == null) continue;
        final totalVal = row['total_nilai'] as int?;
        if (totalVal == null) continue;
        final rootId = row['nota_akar_id'] as String;
        final remRow = await tx.get(
          '''
          SELECT COALESCE(SUM(efek_panen), 0) AS sisa
          FROM buku_kas
          WHERE buku = 'pengepul_anggota'
            AND bisnis_id = ?
            AND nota_akar_id = ?
          ''',
          [businessId, rootId],
        );
        final rem = (remRow['sisa'] as int?) ?? 0;
        if (rem <= 0) continue;

        final ownerShares = await _queryOwnerSharesForReceipt(tx, id);
        targets.add(
          MultiReceiptTarget(
            receiptId: id,
            rootReceiptId: rootId,
            receiptNumber: (row['nomor'] as String?) ?? '',
            sessionDateYmd: (row['sesi_tanggal'] as String?) ?? '',
            createdOrLockedAt: (row['sort_ts'] as String?) ?? '',
            totalValueRupiah: totalVal,
            remainingBillRupiah: rem,
            ownerSharesTotalRupiah: ownerShares,
            debtAlreadyDeductedRupiah: await _queryActiveDebtDeductions(
              tx,
              businessId: businessId,
              rootReceiptId: rootId,
            ),
          ),
        );
      }

      plan = HitungBayar.alokasiBanyakNota(
        daftarNota: targets,
        jumlahBayarTunai: cashOrTransferRupiah,
        sisaUtangAwal: debtBalance,
        keadaanUtang: debtState,
        potongUtangPerNota: debtDeductionPerReceipt,
        potongUtangOtomatis: autoApplyDebtDeduction,
        pakaiTitipanTotal: depositUsedRupiah,
        saldoTitipan: depositBalance,
        aksiKelebihan: overpaymentAction,
      );

      final now = _clock.nowIsoUtc();
      final cleanNote = receiverOrNote?.trim().isEmpty ?? true
          ? null
          : receiverOrNote!.trim();
      groupId = _idGenerator.nextId();

      for (final item in plan.items) {
        if (item.debtDeductionRupiah > 0) {
          await _cashLedger.writeEntry(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            book: LedgerBook.collectorMember,
            type: LedgerEntryType.debtDeduction,
            amount: item.debtDeductionRupiah,
            source: LedgerSource.nonCash,
            businessId: businessId,
            memberId: memberId,
            rootReceiptId: item.target.rootReceiptId,
            paymentGroupId: groupId,
            note: cleanNote,
          );
        }

        if (item.depositUsedRupiah > 0) {
          await _cashLedger.writeEntry(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            book: LedgerBook.collectorMember,
            type: LedgerEntryType.useDeposit,
            amount: item.depositUsedRupiah,
            source: LedgerSource.deposit,
            businessId: businessId,
            memberId: memberId,
            paymentGroupId: groupId,
            note: cleanNote,
          );
          await _cashLedger.writeEntry(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            book: LedgerBook.collectorMember,
            type: LedgerEntryType.cashPayment,
            amount: item.depositUsedRupiah,
            source: LedgerSource.deposit,
            businessId: businessId,
            memberId: memberId,
            rootReceiptId: item.target.rootReceiptId,
            paymentGroupId: groupId,
            note: cleanNote,
          );
        }

        if (item.cashAppliedRupiah > 0) {
          await _cashLedger.writeEntry(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            book: LedgerBook.collectorMember,
            type: LedgerEntryType.cashPayment,
            amount: item.cashAppliedRupiah,
            source: cashSource,
            businessId: businessId,
            memberId: memberId,
            rootReceiptId: item.target.rootReceiptId,
            paymentGroupId: groupId,
            note: cleanNote,
          );
        }
      }

      if (plan.excessCashRupiah > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: plan.excessAction == OverpaymentAction.deposit
              ? LedgerEntryType.deposit
              : LedgerEntryType.newDebt,
          amount: plan.excessCashRupiah,
          source: cashSource,
          businessId: businessId,
          memberId: memberId,
          paymentGroupId: groupId,
          note: cleanNote,
        );
      }
    });

    return (paymentGroupId: groupId, plan: plan);
  }

  /// Cancels an entire payment group (`kelompok_bayar_id`) or single payment
  /// row by appending `pembalik` rows for EVERY row in that group in ONE
  /// transaction (`UC-11-T6`, K5).
  ///
  /// Throws [AlreadyReversedException] if the payment was already cancelled.
  Future<int> cancelPaymentGroup({
    required String businessId,
    required String paymentGroupOrRowId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Alasan pembatalan pembayaran wajib diisi');
    }

    var reversedCount = 0;

    await _db.writeTransaction((tx) async {
      var rows = await tx.getAll(
        '''
        SELECT id, jenis
        FROM buku_kas
        WHERE bisnis_id = ?
          AND buku = 'pengepul_anggota'
          AND kelompok_bayar_id = ?
          AND jenis != 'pembalik'
        ORDER BY dibuat_pada ASC
        ''',
        [businessId, paymentGroupOrRowId],
      );

      if (rows.isEmpty) {
        rows = await tx.getAll(
          '''
          SELECT id, jenis
          FROM buku_kas
          WHERE bisnis_id = ?
            AND buku = 'pengepul_anggota'
            AND id = ?
            AND jenis != 'pembalik'
          ''',
          [businessId, paymentGroupOrRowId],
        );
      }

      if (rows.isEmpty) {
        throw StateError('Pembayaran tidak ditemukan: $paymentGroupOrRowId');
      }

      final activeRows = await tx.getAll(
        '''
        SELECT b.id
        FROM buku_kas b
        WHERE b.bisnis_id = ?
          AND b.buku = 'pengepul_anggota'
          AND (b.kelompok_bayar_id = ? OR b.id = ?)
          AND b.jenis != 'pembalik'
          AND NOT EXISTS (
            SELECT 1 FROM buku_kas rev
            WHERE rev.membalik_id = b.id
          )
        ''',
        [businessId, paymentGroupOrRowId, paymentGroupOrRowId],
      );
      final toReverse = activeRows.map((r) => r['id'] as String).toList();

      if (toReverse.isEmpty) {
        throw AlreadyReversedException(paymentGroupOrRowId);
      }

      final now = _clock.nowIsoUtc();
      for (final targetId in toReverse) {
        await _cashLedger.writeReversal(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          reversesId: targetId,
          note: cleanReason,
        );
        reversedCount++;
      }
    });

    return reversedCount;
  }

  /// Resolves a suspected duplicate offline payment (`UC-11-T4`):
  /// - [DuplicatePaymentResolution.recordedTwiceReverse]: reverses all rows of
  ///   [targetPaymentGroupId] with `pembalik`.
  /// - [DuplicatePaymentResolution.bothPaidToDeposit]: reverses the duplicate
  ///   cash payment on the receipt, re-applies any remaining bill needed so the
  ///   receipt settles cleanly to `lunas` (0), and records the genuine extra
  ///   money as member `titipan` (`nota_akar_id = null`), all in one transaction.
  Future<void> resolveDuplicatePayment({
    required String businessId,
    required String receiptId,
    required String targetPaymentGroupId,
    required DuplicatePaymentResolution resolution,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanReason = reason.trim().isEmpty
        ? (resolution == DuplicatePaymentResolution.bothPaidToDeposit
            ? 'Memang dibayar dua kali — kelebihan jadi titipan'
            : 'Tercatat dua kali — dibatalkan')
        : reason.trim();

    if (resolution == DuplicatePaymentResolution.recordedTwiceReverse) {
      await cancelPaymentGroup(
        businessId: businessId,
        paymentGroupOrRowId: targetPaymentGroupId,
        reason: cleanReason,
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
      );
      return;
    }

    await _db.writeTransaction((tx) async {
      final summary = await _loadReceiptPaymentSummary(tx, receiptId);
      if (summary == null) {
        throw StateError('Nota tidak ditemukan: $receiptId');
      }

      // Only the rows that paid this receipt. The rest of the group (another
      // receipt, or an excess already kept as titipan/utang) stays as it is.
      final activeRows = await tx.getAll(
        '''
        SELECT b.id, b.jenis, b.jumlah, b.sumber
        FROM buku_kas b
        WHERE b.bisnis_id = ?
          AND b.buku = 'pengepul_anggota'
          AND b.nota_akar_id = ?
          AND (b.kelompok_bayar_id = ? OR b.id = ?)
          AND b.jenis NOT IN ('pembalik', 'nilai_panen')
          AND NOT EXISTS (
            SELECT 1 FROM buku_kas rev
            WHERE rev.membalik_id = b.id
          )
        ''',
        [
          businessId,
          summary.rootReceiptId,
          targetPaymentGroupId,
          targetPaymentGroupId,
        ],
      );
      if (activeRows.isEmpty) {
        throw AlreadyReversedException(targetPaymentGroupId);
      }

      final now = _clock.nowIsoUtc();
      var totalReversedCash = 0;
      LedgerSource cashSource = LedgerSource.cash;

      for (final r in activeRows) {
        final id = r['id'] as String;
        final jenis = r['jenis'] as String;
        final amount = r['jumlah'] as int;
        final sumber = r['sumber'] as String;
        if ((jenis == 'bayar_tunai' || jenis == 'uang_muka') &&
            sumber != LedgerSource.deposit.dbValue) {
          totalReversedCash += amount;
          if (sumber == LedgerSource.transfer.dbValue) {
            cashSource = LedgerSource.transfer;
          }
        }
        await _cashLedger.writeReversal(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          reversesId: id,
          note: cleanReason,
        );
        await _cashLedger.reversePairedDepositUse(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          paymentRowId: id,
          note: cleanReason,
        );
      }

      // Recompute receipt remaining bill after reversing the duplicate group.
      final remRow = await tx.get(
        '''
        SELECT COALESCE(SUM(efek_panen), 0) AS sisa
        FROM buku_kas
        WHERE buku = 'pengepul_anggota'
          AND bisnis_id = ?
          AND nota_akar_id = ?
        ''',
        [businessId, summary.rootReceiptId],
      );
      final remainingAfterRev = (remRow['sisa'] as int?) ?? 0;
      final neededForReceipt = remainingAfterRev > 0
          ? min(totalReversedCash, remainingAfterRev)
          : 0;
      final excessForDeposit = totalReversedCash - neededForReceipt;
      final newGroupId = _idGenerator.nextId();

      if (neededForReceipt > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.cashPayment,
          amount: neededForReceipt,
          source: cashSource,
          businessId: businessId,
          memberId: summary.memberId,
          rootReceiptId: summary.rootReceiptId,
          paymentGroupId: newGroupId,
          note: cleanReason,
        );
      }

      if (excessForDeposit > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.deposit,
          amount: excessForDeposit,
          source: cashSource,
          businessId: businessId,
          memberId: summary.memberId,
          paymentGroupId: newGroupId,
          note: cleanReason,
        );
      }
    });
  }

  /// Resolves an overpaid receipt (`sisa < 0`, e.g. UC-12 K2 when advance
  /// payment exceeded final priced total) by moving the excess into either
  /// `titipan` or `utang_baru`, bringing the receipt back to `lunas` (0).
  Future<void> resolveOverpaidReceipt({
    required String businessId,
    required String receiptId,
    required OverpaymentAction action,
    String? note,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    await _db.writeTransaction((tx) async {
      final summary = await _loadReceiptPaymentSummary(tx, receiptId);
      if (summary == null) {
        throw StateError('Nota tidak ditemukan: $receiptId');
      }
      if (summary.remainingBillRupiah >= 0) {
        throw StateError('Nota tidak memiliki kelebihan bayar');
      }

      final excess = -summary.remainingBillRupiah;
      final now = _clock.nowIsoUtc();
      final groupId = _idGenerator.nextId();
      final cleanNote = note?.trim().isEmpty ?? true ? null : note!.trim();

      // Credit back the receipt's negative sisa so the receipt settles to 0
      // (lunas), and move the exact excess to member `titipan` or `utang_baru`.
      // Using `pakai_titipan` on nota_akar_id? No — keep `titipan` clean:
      // Find the latest active advance/cash payment row on this receipt, or
      // reverse and split it cleanly so every ledger rule in skema-data.md
      // holds strictly!
      final activePay = await tx.getAll(
        '''
        SELECT b.id, b.jenis, b.jumlah, b.sumber
        FROM buku_kas b
        WHERE b.bisnis_id = ?
          AND b.buku = 'pengepul_anggota'
          AND b.nota_akar_id = ?
          AND b.jenis IN ('uang_muka', 'bayar_tunai')
          AND b.sumber != 'titipan'
          AND NOT EXISTS (
            SELECT 1 FROM buku_kas rev
            WHERE rev.membalik_id = b.id
          )
        ORDER BY b.dibuat_pada DESC
        ''',
        [businessId, summary.rootReceiptId],
      );

      var remainingToSplit = excess;
      var cashExcessMoved = 0;
      LedgerSource source = LedgerSource.cash;

      for (final row in activePay) {
        if (remainingToSplit <= 0) break;
        final rowId = row['id'] as String;
        final rowAmount = row['jumlah'] as int;
        final rowJenis = LedgerEntryType.fromDbValue(row['jenis'] as String);
        source = (row['sumber'] as String) == LedgerSource.transfer.dbValue
            ? LedgerSource.transfer
            : LedgerSource.cash;

        await _cashLedger.writeReversal(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          reversesId: rowId,
          note: cleanNote ?? 'Penyesuaian kelebihan bayar',
        );

        final keepOnReceipt = rowAmount > remainingToSplit
            ? rowAmount - remainingToSplit
            : 0;
        final movedToExcess = rowAmount - keepOnReceipt;
        remainingToSplit -= movedToExcess;
        cashExcessMoved += movedToExcess;

        if (keepOnReceipt > 0) {
          await _cashLedger.writeEntry(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            book: LedgerBook.collectorMember,
            type: rowJenis,
            amount: keepOnReceipt,
            source: source,
            businessId: businessId,
            memberId: summary.memberId,
            rootReceiptId: summary.rootReceiptId,
            paymentGroupId: groupId,
            note: cleanNote,
          );
        }
      }

      // Payments taken from the member's deposit go back to the deposit, no
      // matter which [action] was picked: no new money left the collector.
      if (remainingToSplit > 0) {
        final depositPays = await tx.getAll(
          '''
          SELECT b.id, b.jumlah
          FROM buku_kas b
          WHERE b.bisnis_id = ?
            AND b.buku = 'pengepul_anggota'
            AND b.nota_akar_id = ?
            AND b.jenis = 'bayar_tunai'
            AND b.sumber = 'titipan'
            AND NOT EXISTS (
              SELECT 1 FROM buku_kas rev
              WHERE rev.membalik_id = b.id
            )
          ORDER BY b.dibuat_pada DESC
          ''',
          [businessId, summary.rootReceiptId],
        );

        for (final row in depositPays) {
          if (remainingToSplit <= 0) break;
          final rowId = row['id'] as String;
          final rowAmount = row['jumlah'] as int;
          final reason = cleanNote ?? 'Kembalikan titipan berlebih';

          await _cashLedger.writeReversal(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            reversesId: rowId,
            note: reason,
          );
          await _cashLedger.reversePairedDepositUse(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            paymentRowId: rowId,
            note: reason,
          );

          final keepOnReceipt = max(0, rowAmount - remainingToSplit);
          remainingToSplit -= rowAmount - keepOnReceipt;
          if (keepOnReceipt == 0) continue;
          for (final type in [
            LedgerEntryType.useDeposit,
            LedgerEntryType.cashPayment,
          ]) {
            await _cashLedger.writeEntry(
              tx,
              id: _idGenerator.nextId(),
              createdAt: now,
              createdBy: actorAccountId,
              deviceCode: deviceCode,
              book: LedgerBook.collectorMember,
              type: type,
              amount: keepOnReceipt,
              source: LedgerSource.deposit,
              businessId: businessId,
              memberId: summary.memberId,
              rootReceiptId: type == LedgerEntryType.cashPayment
                  ? summary.rootReceiptId
                  : null,
              paymentGroupId: groupId,
              note: cleanNote,
            );
          }
        }
      }

      // If overpayment remains after cash/advance rows (e.g. `potong_utang`
      // exceeded the post-correction receipt value), reverse active
      // `potong_utang` rows to restore the member's debt balance (`ENH-10`).
      if (remainingToSplit > 0) {
        final activeDebtCuts = await tx.getAll(
          '''
          SELECT b.id, b.jumlah
          FROM buku_kas b
          WHERE b.bisnis_id = ?
            AND b.buku = 'pengepul_anggota'
            AND b.nota_akar_id = ?
            AND b.jenis = 'potong_utang'
            AND NOT EXISTS (
              SELECT 1 FROM buku_kas rev
              WHERE rev.membalik_id = b.id
            )
          ORDER BY b.dibuat_pada DESC
          ''',
          [businessId, summary.rootReceiptId],
        );

        for (final row in activeDebtCuts) {
          if (remainingToSplit <= 0) break;
          final rowId = row['id'] as String;
          final rowAmount = row['jumlah'] as int;

          await _cashLedger.writeReversal(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            reversesId: rowId,
            note: cleanNote ?? 'Kembalikan potong utang berlebih',
          );

          final keepOnReceipt = rowAmount > remainingToSplit
              ? rowAmount - remainingToSplit
              : 0;
          final restoredDebt = rowAmount - keepOnReceipt;
          remainingToSplit -= restoredDebt;

          if (keepOnReceipt > 0) {
            await _cashLedger.writeEntry(
              tx,
              id: _idGenerator.nextId(),
              createdAt: now,
              createdBy: actorAccountId,
              deviceCode: deviceCode,
              book: LedgerBook.collectorMember,
              type: LedgerEntryType.debtDeduction,
              amount: keepOnReceipt,
              source: LedgerSource.nonCash,
              businessId: businessId,
              memberId: summary.memberId,
              rootReceiptId: summary.rootReceiptId,
              paymentGroupId: groupId,
              note: cleanNote,
            );
          }
        }
      }

      if (remainingToSplit > 0) {
        throw StateError(
          'Kelebihan bayar ($excess) tidak dapat sepenuhnya dipecah dari pembayaran tunai/uang muka atau potong utang (sisa $remainingToSplit).',
        );
      }

      if (cashExcessMoved > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.collectorMember,
          type: action == OverpaymentAction.deposit
              ? LedgerEntryType.deposit
              : LedgerEntryType.newDebt,
          amount: cashExcessMoved,
          source: source,
          businessId: businessId,
          memberId: summary.memberId,
          paymentGroupId: groupId,
          note: cleanNote ?? 'Kelebihan bayar nota ${summary.receiptNumber}',
        );
      }
    });
  }

  /// Lists all receipts in [businessId] currently flagged as suspected double
  /// payments across two offline devices (`UC-11-T4`).
  Future<List<DuplicatePaymentAlert>> listDuplicatePaymentAlerts(
    String businessId,
  ) async {
    final rows = await _db.getAll(
      '''
      SELECT n.id
      FROM nota n
      WHERE n.bisnis_id = ?
        AND n.status = 'terkunci'
      ''',
      [businessId],
    );

    final alerts = <DuplicatePaymentAlert>[];
    for (final row in rows) {
      final summary = await _loadReceiptPaymentSummary(_db, row['id'] as String);
      if (summary?.duplicateAlert != null) {
        alerts.add(summary!.duplicateAlert!);
      }
    }
    return alerts;
  }

  /// Lists all unpaid locked receipts for [memberId], strictly oldest-first
  /// (`UC-11-T5`).
  Future<List<MultiReceiptTarget>> listMemberUnpaidReceipts({
    required String businessId,
    required String memberId,
  }) async {
    final rows = await _db.getAll(
      '''
      SELECT n.id, n.nomor, n.total_nilai, n.nota_akar_id,
             COALESCE(n.dikunci_pada, n.dibuat_pada) AS sort_ts,
             COALESCE(s.tanggal, '') AS sesi_tanggal
      FROM nota n
      LEFT JOIN sesi_timbang s ON s.id = n.sesi_id
      WHERE n.bisnis_id = ?
        AND n.anggota_id = ?
        AND n.status = 'terkunci'
        AND n.total_nilai IS NOT NULL
      ORDER BY s.tanggal ASC, sort_ts ASC
      ''',
      [businessId, memberId],
    );

    final targets = <MultiReceiptTarget>[];
    for (final row in rows) {
      final receiptId = row['id'] as String;
      final rootId = row['nota_akar_id'] as String;
      final remRow = await _db.get(
        '''
        SELECT COALESCE(SUM(efek_panen), 0) AS sisa
        FROM buku_kas
        WHERE buku = 'pengepul_anggota'
          AND bisnis_id = ?
          AND nota_akar_id = ?
        ''',
        [businessId, rootId],
      );
      final rem = (remRow['sisa'] as int?) ?? 0;
      if (rem <= 0) continue;

      final ownerShares = await _queryOwnerSharesForReceipt(_db, receiptId);
      targets.add(
        MultiReceiptTarget(
          receiptId: receiptId,
          rootReceiptId: rootId,
          receiptNumber: (row['nomor'] as String?) ?? '',
          sessionDateYmd: (row['sesi_tanggal'] as String?) ?? '',
          createdOrLockedAt: (row['sort_ts'] as String?) ?? '',
          totalValueRupiah: row['total_nilai'] as int,
          remainingBillRupiah: rem,
          ownerSharesTotalRupiah: ownerShares,
          debtAlreadyDeductedRupiah: await _queryActiveDebtDeductions(
            _db,
            businessId: businessId,
            rootReceiptId: rootId,
          ),
        ),
      );
    }
    return targets;
  }
}

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  return PaymentRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
