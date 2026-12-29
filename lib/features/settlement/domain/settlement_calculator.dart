import 'package:bukutimbang/features/plots/domain/plot_models.dart';

/// Pure **R14** final settlement result (`HitungPenyelesaian`, `UC-24-T2`,
/// `docs/contoh-hitungan.json#R14_penyelesaian`).
class FinalSettlementCalculation {
  /// Negated `SUM(efek_bagian)`: positive means owner holds worker's share.
  final int remainingShareRupiah;

  /// `SUM(efek_ganti)`: positive means owner owes worker reimbursement.
  final int reimbursementRupiah;

  /// Agreed portion of loan (`SUM(efek_pinjam)`) deducted in settlement.
  final int loanDeductionRupiah;

  /// `remainingShareRupiah + reimbursementRupiah - loanDeductionRupiah`.
  /// - Positive: owner pays worker.
  /// - Negative: worker pays owner.
  final int ownerPaysRupiah;

  /// Optional unpaid monthly diligence bonus (UC-32) shown alongside WITHOUT
  /// changing the R14 calculation (`UC-24`).
  final int separateUnpaidBonusRupiah;

  const FinalSettlementCalculation({
    required this.remainingShareRupiah,
    required this.reimbursementRupiah,
    required this.loanDeductionRupiah,
    required this.ownerPaysRupiah,
    this.separateUnpaidBonusRupiah = 0,
  });

  bool get workerMustPayOwner => ownerPaysRupiah < 0;
  int get absolutePaymentRupiah => ownerPaysRupiah.abs();
}

/// Formula **R14** (`docs/skema-data.md` & `docs/contoh-hitungan.json#R14_penyelesaian`):
/// `dibayar_pemilik = sisa_bagian + penggantian - potong_pinjaman`
///
/// - Example 1 (`K1`): `665000 + 150000 - 200000 = 615000` (owner pays worker).
/// - Example 2: `100000 + 0 - 250000 = -150000` (worker pays owner Rp150.000).
/// - Collector debt is NEVER included (`UC-24`).
/// - Unpaid bonus (`UC-32`) is tracked in [separateUnpaidBonusRupiah] and NEVER
///   alters `ownerPaysRupiah`.
FinalSettlementCalculation calculateFinalSettlementR14({
  required int remainingShareRupiah,
  required int reimbursementRupiah,
  required int loanDeductionRupiah,
  int separateUnpaidBonusRupiah = 0,
}) {
  if (loanDeductionRupiah < 0) {
    throw ArgumentError.value(
      loanDeductionRupiah,
      'loanDeductionRupiah',
      'Potongan pinjaman tidak boleh negatif',
    );
  }
  final ownerPays =
      remainingShareRupiah + reimbursementRupiah - loanDeductionRupiah;
  return FinalSettlementCalculation(
    remainingShareRupiah: remainingShareRupiah,
    reimbursementRupiah: reimbursementRupiah,
    loanDeductionRupiah: loanDeductionRupiah,
    ownerPaysRupiah: ownerPays,
    separateUnpaidBonusRupiah: separateUnpaidBonusRupiah,
  );
}

/// Converts raw `SUM(efek_bagian)` into R14 `sisa_bagian` (`-SUM(efek_bagian)`).
int remainingShareFromLedgerSum(int sumEfekBagian) => -sumEfekBagian;

/// Stored `penyelesaian` row (`UC-24`).
class SettlementRecord {
  final String id;
  final String plotId;
  final String tenancyId;
  final int remainingShareRupiah;
  final int reimbursementRupiah;
  final int totalLoanRupiah;
  final int loanDeductionRupiah;
  final int ownerPaysRupiah;
  final String? ownerApprovedAt;
  final String? workerApprovedAt;
  final AgreementMethod? ownerApprovalMethod;
  final AgreementMethod? workerApprovalMethod;
  final String? representativeName;
  final String? approvalPhotoPath;
  final String? objectionNote;
  final String createdAt;

  const SettlementRecord({
    required this.id,
    required this.plotId,
    required this.tenancyId,
    required this.remainingShareRupiah,
    required this.reimbursementRupiah,
    required this.totalLoanRupiah,
    required this.loanDeductionRupiah,
    required this.ownerPaysRupiah,
    this.ownerApprovedAt,
    this.workerApprovedAt,
    this.ownerApprovalMethod,
    this.workerApprovalMethod,
    this.representativeName,
    this.approvalPhotoPath,
    this.objectionNote,
    required this.createdAt,
  });

  bool get isOwnerApproved =>
      ownerApprovedAt != null && ownerApprovedAt!.isNotEmpty;

  bool get isWorkerApproved =>
      workerApprovedAt != null && workerApprovedAt!.isNotEmpty;

  /// Both owner and worker MUST approve before tenancy becomes `selesai` (`UC-24-T3`).
  bool get isApprovedByBoth => isOwnerApproved && isWorkerApproved;

  /// True if either party approved on paper (no account / deceased, `UC-24-T8`).
  bool get hasPaperApproval =>
      ownerApprovalMethod == AgreementMethod.paper ||
      workerApprovalMethod == AgreementMethod.paper;
}

/// Stored `barang_kebun` row (`UC-24-T3`).
class PlotItemRecord {
  final String id;
  final String plotId;
  final String tenancyId;
  final String name;
  final String? returnedAt;
  final String createdAt;

  const PlotItemRecord({
    required this.id,
    required this.plotId,
    required this.tenancyId,
    required this.name,
    this.returnedAt,
    required this.createdAt,
  });

  bool get isReturned => returnedAt != null && returnedAt!.isNotEmpty;
}
