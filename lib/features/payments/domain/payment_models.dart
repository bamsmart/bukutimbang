import 'dart:math';

import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';

/// Maximum allowed cash rounding per receipt payment (`UC-11`: Rp1.000).
const int maxPaymentRoundingRupiah = 1000;

/// Derived payment status for a receipt following formula R7
/// (`docs/skema-data.md`). Never stored in SQLite/Postgres.
enum ReceiptPaymentStatus {
  unpaid('belum_dibayar'),
  partial('dibayar_sebagian'),
  paid('lunas'),
  overpaid('lebih_bayar');

  final String dbValue;
  const ReceiptPaymentStatus(this.dbValue);
}

/// How to handle overpayment when cash/transfer exceeds the remaining bill
/// (`UC-11`: "jantikan titipan atau utang anggota").
enum OverpaymentAction {
  deposit,
  memberDebt,
}

/// Owner's decision for a suspected duplicate offline payment (`UC-11-T4`).
enum DuplicatePaymentResolution {
  /// Money was genuinely handed out twice -> convert excess into member
  /// `titipan`.
  bothPaidToDeposit,

  /// Recorded twice by mistake -> reverse the duplicate payment group with
  /// `pembalik`.
  recordedTwiceReverse,
}

/// Exception thrown when a payment exceeds the remaining bill and no
/// [OverpaymentAction] was selected.
class OverpaymentDecisionRequiredException implements Exception {
  final int excessRupiah;
  const OverpaymentDecisionRequiredException(this.excessRupiah);

  @override
  String toString() =>
      'OverpaymentDecisionRequiredException(excess=$excessRupiah)';
}

/// Exception thrown when attempting to exceed the R6 debt deduction limit.
class DebtDeductionLimitExceededException implements Exception {
  final int requestedRupiah;
  final int limitRupiah;

  const DebtDeductionLimitExceededException({
    required this.requestedRupiah,
    required this.limitRupiah,
  });

  @override
  String toString() =>
      'DebtDeductionLimitExceededException($requestedRupiah > $limitRupiah)';
}

/// Pure calculation helpers for UC-11 (`R6` and `R7` in `docs/skema-data.md`).
class HitungBayar {
  HitungBayar._();

  /// Formula R6: maximum allowed debt deduction for a receipt.
  ///
  /// Returns the smallest of:
  /// - `sisaUtang` (member's remaining debt balance),
  /// - `sisaTagihan` (receipt's remaining unpaid amount), and
  /// - `totalNilai - jumlahBagianPemilik - sudahPotongUtang` (what is left of
  ///   the worker's portion after earlier, still active deductions; never
  ///   touches the plot owner's share).
  /// Clamped to `>= 0`.
  static int batasPotongUtang({
    required int sisaUtang,
    required int sisaTagihan,
    required int totalNilai,
    int jumlahBagianPemilik = 0,
    int sudahPotongUtang = 0,
  }) {
    final bagianPenggarap = totalNilai - jumlahBagianPemilik - sudahPotongUtang;
    final raw = min(sisaUtang, min(sisaTagihan, bagianPenggarap));
    return raw > 0 ? raw : 0;
  }

  /// Formula R7: derives receipt payment status from `SUM(efek_panen)`
  /// (`sisa`) and whether any active payment entry exists (`adaPembayaran`).
  static ReceiptPaymentStatus statusBayar({
    required int sisa,
    required bool adaPembayaran,
  }) {
    if (!adaPembayaran) {
      return ReceiptPaymentStatus.unpaid;
    }
    if (sisa > 0) {
      return ReceiptPaymentStatus.partial;
    }
    if (sisa == 0) {
      return ReceiptPaymentStatus.paid;
    }
    return ReceiptPaymentStatus.overpaid;
  }

  /// Validates and computes exact ledger line amounts for paying a single
  /// receipt (`UC-11-T2`).
  static SingleReceiptPaymentPlan rencanakanBayarSatuNota({
    required int sisaTagihan,
    required int totalNilai,
    required int sisaUtang,
    required int saldoTitipan,
    int jumlahBagianPemilik = 0,
    int sudahPotongUtang = 0,
    int potongUtang = 0,
    int pakaiTitipan = 0,
    int bayarTunai = 0,
    int pembulatanTurun = 0,
    int pembulatanNaik = 0,
    OverpaymentAction? aksiKelebihan,
  }) {
    if (sisaTagihan <= 0) {
      throw ArgumentError.value(
        sisaTagihan,
        'sisaTagihan',
        'Nota sudah tidak memiliki sisa tagihan',
      );
    }
    if (potongUtang < 0 ||
        pakaiTitipan < 0 ||
        bayarTunai < 0 ||
        pembulatanTurun < 0 ||
        pembulatanNaik < 0) {
      throw ArgumentError('Nominal pembayaran tidak boleh negatif');
    }
    if (pembulatanTurun > 0 && pembulatanNaik > 0) {
      throw ArgumentError(
        'Pembulatan turun dan naik tidak dapat dipakai bersamaan',
      );
    }
    if (pembulatanTurun > maxPaymentRoundingRupiah ||
        pembulatanNaik > maxPaymentRoundingRupiah) {
      throw ArgumentError(
        'Batas pembulatan maksimal Rp$maxPaymentRoundingRupiah',
      );
    }

    final batasUtang = batasPotongUtang(
      sisaUtang: sisaUtang,
      sisaTagihan: sisaTagihan,
      totalNilai: totalNilai,
      jumlahBagianPemilik: jumlahBagianPemilik,
      sudahPotongUtang: sudahPotongUtang,
    );
    if (potongUtang > batasUtang) {
      throw DebtDeductionLimitExceededException(
        requestedRupiah: potongUtang,
        limitRupiah: batasUtang,
      );
    }

    final sisaSetelahUtang = sisaTagihan - potongUtang;
    if (pakaiTitipan > saldoTitipan) {
      throw ArgumentError.value(
        pakaiTitipan,
        'pakaiTitipan',
        'Melebihi saldo titipan tersedia ($saldoTitipan)',
      );
    }
    if (pakaiTitipan > sisaSetelahUtang) {
      throw ArgumentError.value(
        pakaiTitipan,
        'pakaiTitipan',
        'Titipan yang dipakai tidak boleh melebihi sisa tagihan',
      );
    }

    if (potongUtang == 0 &&
        pakaiTitipan == 0 &&
        bayarTunai == 0 &&
        pembulatanTurun == 0 &&
        pembulatanNaik == 0) {
      throw ArgumentError('Masukkan minimal satu nominal pembayaran');
    }

    // Effective remaining bill to be covered by cash/transfer after debt
    // deduction, deposit usage, and rounding.
    final tagihanTunai =
        sisaTagihan -
        potongUtang -
        pakaiTitipan -
        pembulatanTurun +
        pembulatanNaik;

    if (tagihanTunai < 0) {
      throw ArgumentError('Pembulatan turun melebihi sisa tagihan');
    }

    int tunaiUntukNota = bayarTunai;
    int kelebihan = 0;

    if (bayarTunai > tagihanTunai) {
      kelebihan = bayarTunai - tagihanTunai;
      if (aksiKelebihan == null) {
        throw OverpaymentDecisionRequiredException(kelebihan);
      }
      tunaiUntukNota = tagihanTunai;
    }

    final sisaAkhir = tagihanTunai - tunaiUntukNota;

    return SingleReceiptPaymentPlan(
      potongUtang: potongUtang,
      pakaiTitipan: pakaiTitipan,
      tunaiUntukNota: tunaiUntukNota,
      pembulatanTurun: pembulatanTurun,
      pembulatanNaik: pembulatanNaik,
      kelebihan: kelebihan,
      aksiKelebihan: kelebihan > 0 ? aksiKelebihan : null,
      sisaAkhirNota: sisaAkhir,
    );
  }

  /// Allocates a single payment across multiple unpaid receipts, strictly
  /// oldest-first, enforcing R6 per receipt (`UC-11-T5`, K4).
  static MultiReceiptPaymentPlan alokasiBanyakNota({
    required List<MultiReceiptTarget> daftarNota,
    required int jumlahBayarTunai,
    int sisaUtangAwal = 0,
    DebtState keadaanUtang = DebtState.normal,
    Map<String, int> potongUtangPerNota = const {},
    bool potongUtangOtomatis = false,
    int pakaiTitipanTotal = 0,
    int saldoTitipan = 0,
    OverpaymentAction? aksiKelebihan,
  }) {
    if (daftarNota.isEmpty) {
      throw ArgumentError('Pilih minimal satu nota untuk dibayar');
    }
    if (jumlahBayarTunai < 0 || pakaiTitipanTotal < 0) {
      throw ArgumentError('Nominal pembayaran tidak boleh negatif');
    }
    if (pakaiTitipanTotal > saldoTitipan) {
      throw ArgumentError('Titipan melebihi saldo tersedia');
    }

    // Sort strictly oldest-first: session date ASC, then timestamp ASC, then id.
    final sorted = List<MultiReceiptTarget>.from(daftarNota)
      ..sort((a, b) {
        final byDate = a.sessionDateYmd.compareTo(b.sessionDateYmd);
        if (byDate != 0) return byDate;
        final byTime = a.createdOrLockedAt.compareTo(b.createdOrLockedAt);
        if (byTime != 0) return byTime;
        return a.receiptId.compareTo(b.receiptId);
      });

    var runningDebt = sisaUtangAwal > 0 ? sisaUtangAwal : 0;
    var runningDeposit = pakaiTitipanTotal;
    var runningCash = jumlahBayarTunai;
    final items = <MultiReceiptAllocationItem>[];

    for (final target in sorted) {
      if (target.remainingBillRupiah <= 0) continue;

      final r6Limit = batasPotongUtang(
        sisaUtang: runningDebt,
        sisaTagihan: target.remainingBillRupiah,
        totalNilai: target.totalValueRupiah,
        jumlahBagianPemilik: target.ownerSharesTotalRupiah,
        sudahPotongUtang: target.debtAlreadyDeductedRupiah,
      );

      int debtCut;
      if (potongUtangPerNota.containsKey(target.receiptId)) {
        debtCut = potongUtangPerNota[target.receiptId]!;
        if (debtCut < 0) {
          throw ArgumentError('Potong utang tidak boleh negatif');
        }
        if (debtCut > r6Limit) {
          throw DebtDeductionLimitExceededException(
            requestedRupiah: debtCut,
            limitRupiah: r6Limit,
          );
        }
      } else if (potongUtangOtomatis && keadaanUtang == DebtState.normal) {
        debtCut = r6Limit;
      } else {
        debtCut = 0;
      }

      runningDebt -= debtCut;
      var rem = target.remainingBillRupiah - debtCut;

      final depositUsed = min(runningDeposit, rem);
      runningDeposit -= depositUsed;
      rem -= depositUsed;

      final cashUsed = min(runningCash, rem);
      runningCash -= cashUsed;
      rem -= cashUsed;

      if (debtCut > 0 || depositUsed > 0 || cashUsed > 0) {
        items.add(
          MultiReceiptAllocationItem(
            target: target,
            debtDeductionRupiah: debtCut,
            depositUsedRupiah: depositUsed,
            cashAppliedRupiah: cashUsed,
            remainingAfterRupiah: rem,
            r6LimitRupiah: r6Limit,
          ),
        );
      }
    }

    if (items.isEmpty && runningCash == 0) {
      throw ArgumentError('Tidak ada nominal pembayaran yang dapat dicatat');
    }

    if (runningCash > 0 && aksiKelebihan == null) {
      throw OverpaymentDecisionRequiredException(runningCash);
    }

    return MultiReceiptPaymentPlan(
      items: items,
      excessCashRupiah: runningCash,
      excessAction: runningCash > 0 ? aksiKelebihan : null,
    );
  }

  /// Detects suspected duplicate offline payments (`UC-11-T4`).
  ///
  /// Triggered strictly when `remainingBill < 0` AND active (non-reversed)
  /// payment rows for the same `nota_akar_id` originate from two or more
  /// distinct `kode_hp` values.
  static DuplicatePaymentAlert? deteksiBayarGanda({
    required String receiptId,
    required String rootReceiptId,
    required String receiptNumber,
    required String memberId,
    required String memberName,
    required int remainingBillRupiah,
    required List<PaymentGroupSummary> activePaymentGroups,
  }) {
    if (remainingBillRupiah >= 0) return null;

    final distinctDevices = activePaymentGroups
        .map((g) => g.deviceCode.trim().toUpperCase())
        .where((c) => c.isNotEmpty)
        .toSet();

    if (distinctDevices.length < 2) return null;

    return DuplicatePaymentAlert(
      receiptId: receiptId,
      rootReceiptId: rootReceiptId,
      receiptNumber: receiptNumber,
      memberId: memberId,
      memberName: memberName,
      overpaidRupiah: -remainingBillRupiah,
      deviceCodes: distinctDevices.toList()..sort(),
      paymentGroups: activePaymentGroups,
    );
  }
}

/// Validated execution plan for a single receipt payment (`UC-11-T2`).
class SingleReceiptPaymentPlan {
  final int potongUtang;
  final int pakaiTitipan;
  final int tunaiUntukNota;
  final int pembulatanTurun;
  final int pembulatanNaik;
  final int kelebihan;
  final OverpaymentAction? aksiKelebihan;
  final int sisaAkhirNota;

  const SingleReceiptPaymentPlan({
    required this.potongUtang,
    required this.pakaiTitipan,
    required this.tunaiUntukNota,
    required this.pembulatanTurun,
    required this.pembulatanNaik,
    required this.kelebihan,
    required this.aksiKelebihan,
    required this.sisaAkhirNota,
  });

  int get totalTunaiDiserahkan => tunaiUntukNota + kelebihan;
}

/// Candidate unpaid receipt for multi-receipt payment (`UC-11-T5`).
class MultiReceiptTarget {
  final String receiptId;
  final String rootReceiptId;
  final String receiptNumber;
  final String sessionDateYmd;
  final String createdOrLockedAt;
  final int totalValueRupiah;
  final int remainingBillRupiah;
  final int ownerSharesTotalRupiah;
  final int debtAlreadyDeductedRupiah;

  const MultiReceiptTarget({
    required this.receiptId,
    required this.rootReceiptId,
    required this.receiptNumber,
    required this.sessionDateYmd,
    required this.createdOrLockedAt,
    required this.totalValueRupiah,
    required this.remainingBillRupiah,
    this.ownerSharesTotalRupiah = 0,
    this.debtAlreadyDeductedRupiah = 0,
  });
}

/// Per-receipt result inside a [MultiReceiptPaymentPlan].
class MultiReceiptAllocationItem {
  final MultiReceiptTarget target;
  final int debtDeductionRupiah;
  final int depositUsedRupiah;
  final int cashAppliedRupiah;
  final int remainingAfterRupiah;
  final int r6LimitRupiah;

  const MultiReceiptAllocationItem({
    required this.target,
    required this.debtDeductionRupiah,
    required this.depositUsedRupiah,
    required this.cashAppliedRupiah,
    required this.remainingAfterRupiah,
    required this.r6LimitRupiah,
  });

  bool get isFullyPaidAfter => remainingAfterRupiah == 0;
}

/// Full oldest-first allocation plan for paying multiple receipts in one
/// transaction (`UC-11-T5`).
class MultiReceiptPaymentPlan {
  final List<MultiReceiptAllocationItem> items;
  final int excessCashRupiah;
  final OverpaymentAction? excessAction;

  const MultiReceiptPaymentPlan({
    required this.items,
    required this.excessCashRupiah,
    required this.excessAction,
  });
}

/// Summary of one payment action (grouped by `kelompok_bayar_id`, or single
/// row ID for ungrouped entries) on a receipt.
class PaymentGroupSummary {
  final String groupId;
  final String deviceCode;
  final String createdAt;
  final LedgerSource primarySource;
  final int cashOrTransferRupiah;
  final int debtDeductionRupiah;
  final int depositUsedRupiah;
  final int roundingDownRupiah;
  final int roundingUpRupiah;
  final bool isCancelled;
  final String? note;
  final List<String> rowIds;

  const PaymentGroupSummary({
    required this.groupId,
    required this.deviceCode,
    required this.createdAt,
    required this.primarySource,
    required this.cashOrTransferRupiah,
    required this.debtDeductionRupiah,
    required this.depositUsedRupiah,
    required this.roundingDownRupiah,
    required this.roundingUpRupiah,
    required this.isCancelled,
    required this.rowIds,
    this.note,
  });

  int get totalAppliedToReceipt =>
      cashOrTransferRupiah +
      debtDeductionRupiah +
      depositUsedRupiah +
      roundingDownRupiah -
      roundingUpRupiah;
}

/// Alert describing a suspected double payment across two offline devices
/// (`UC-11-T4`).
class DuplicatePaymentAlert {
  final String receiptId;
  final String rootReceiptId;
  final String receiptNumber;
  final String memberId;
  final String memberName;
  final int overpaidRupiah;
  final List<String> deviceCodes;
  final List<PaymentGroupSummary> paymentGroups;

  const DuplicatePaymentAlert({
    required this.receiptId,
    required this.rootReceiptId,
    required this.receiptNumber,
    required this.memberId,
    required this.memberName,
    required this.overpaidRupiah,
    required this.deviceCodes,
    required this.paymentGroups,
  });
}

/// Full payment state for a single receipt read from SQLite.
class ReceiptPaymentSummary {
  final String receiptId;
  final String businessId;
  final String rootReceiptId;
  final String receiptNumber;
  final String memberId;
  final String memberName;
  final DebtState memberDebtState;
  final int totalNettoGram;
  final int? totalValueRupiah;
  final int ownerSharesTotalRupiah;
  final int totalPaidRupiah;
  final int remainingBillRupiah;
  final ReceiptPaymentStatus status;
  final int memberDebtBalanceRupiah;
  final int memberDepositBalanceRupiah;
  final int maxDebtDeductionRupiah;
  final List<PaymentGroupSummary> paymentGroups;
  final DuplicatePaymentAlert? duplicateAlert;

  const ReceiptPaymentSummary({
    required this.receiptId,
    required this.businessId,
    required this.rootReceiptId,
    required this.receiptNumber,
    required this.memberId,
    required this.memberName,
    required this.memberDebtState,
    required this.totalNettoGram,
    required this.totalValueRupiah,
    required this.ownerSharesTotalRupiah,
    required this.totalPaidRupiah,
    required this.remainingBillRupiah,
    required this.status,
    required this.memberDebtBalanceRupiah,
    required this.memberDepositBalanceRupiah,
    required this.maxDebtDeductionRupiah,
    required this.paymentGroups,
    this.duplicateAlert,
  });

  bool get hasDuplicateAlert => duplicateAlert != null;
}
