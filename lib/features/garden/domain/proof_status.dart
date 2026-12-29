/// R13 proof status for a `nota_lahan` row (`docs/skema-data.md`, `UC-18-T1`).
/// Calculated dynamically — NEVER stored as a column.
enum ProofStatus {
  needsInspection('perlu_diperiksa'),
  pricePending('menunggu_harga'),
  verified('terverifikasi'),
  sufficientProof('cukup_bukti');

  final String dbValue;
  const ProofStatus(this.dbValue);
}

/// Open/closed inspection entry used by R13 calculation.
class InspectionFlagInput {
  final String type;
  final String? explainedAt;
  final String? explanationRejectedAt;

  const InspectionFlagInput({
    required this.type,
    this.explainedAt,
    this.explanationRejectedAt,
  });

  /// Open when never explained OR when owner rejected the explanation (`UC-18-T11`).
  bool get isOpen =>
      explainedAt == null ||
      explainedAt!.trim().isEmpty ||
      (explanationRejectedAt != null && explanationRejectedAt!.trim().isNotEmpty);
}

/// Result of R13 proof status evaluation (`UC-18-T1`).
class ProofStatusResult {
  final ProofStatus status;
  final bool isPhotoStillUploading;
  final bool shouldCreateUnuploadedPhotoCheck;
  final int remainingOwnerShareRupiah;
  final int overpaymentRupiah;

  const ProofStatusResult({
    required this.status,
    required this.isPhotoStillUploading,
    required this.shouldCreateUnuploadedPhotoCheck,
    required this.remainingOwnerShareRupiah,
    required this.overpaymentRupiah,
  });
}

/// Grace period before an unuploaded photo creates a `pemeriksaan` (`docs/skema-data.md` R13).
const int kPhotoUploadGraceDays = 7;

/// Computes R13 status for one `nota_lahan` in exact precedence order:
/// 1. **Perlu diperiksa**: no proof (not `dari_pengepul` AND `foto_path` empty),
///    OR any open `pemeriksaan` (unexplained or explanation rejected),
///    OR unuploaded photo overdue >= 7 days.
/// 2. **Menunggu harga**: `valueRupiah == null`.
/// 3. **Terverifikasi**: wage-only tenancy (`isWageOnly == true`), OR confirmed
///    remittance for this receipt (excluding `untuk_pinjaman`) >= `ownerShareRupiah`.
/// 4. **Cukup bukti**: otherwise.
ProofStatusResult calculateProofStatus({
  required String sourceLabel,
  required String? photoPath,
  bool isPhotoUploadedToServer = true,
  int photoAgeDays = 0,
  required List<InspectionFlagInput> checks,
  required int? valueRupiah,
  required int? ownerShareRupiah,
  required int confirmedRemittedForReceiptRupiah,
  bool isWageOnly = false,
}) {
  final isFromCollector = sourceLabel == 'dari_pengepul';
  final hasPhotoPath = photoPath != null && photoPath.trim().isEmpty == false;
  final photoUploading = hasPhotoPath && !isPhotoUploadedToServer;
  final overdueUpload = photoUploading && photoAgeDays >= kPhotoUploadGraceDays;

  final share = ownerShareRupiah ?? 0;
  final remaining = share > confirmedRemittedForReceiptRupiah
      ? share - confirmedRemittedForReceiptRupiah
      : 0;
  final overpayment = confirmedRemittedForReceiptRupiah > share
      ? confirmedRemittedForReceiptRupiah - share
      : 0;

  final hasNoProof = !isFromCollector && !hasPhotoPath;
  final hasOpenCheck = checks.any((c) => c.isOpen);

  // 1. Perlu diperiksa
  if (hasNoProof || hasOpenCheck || overdueUpload) {
    return ProofStatusResult(
      status: ProofStatus.needsInspection,
      isPhotoStillUploading: photoUploading,
      shouldCreateUnuploadedPhotoCheck: overdueUpload,
      remainingOwnerShareRupiah: remaining,
      overpaymentRupiah: overpayment,
    );
  }

  // 2. Menunggu harga
  if (valueRupiah == null) {
    return ProofStatusResult(
      status: ProofStatus.pricePending,
      isPhotoStillUploading: photoUploading,
      shouldCreateUnuploadedPhotoCheck: false,
      remainingOwnerShareRupiah: 0,
      overpaymentRupiah: 0,
    );
  }

  // 3. Terverifikasi (wage-only or confirmed remittance >= owner share)
  if (isWageOnly || confirmedRemittedForReceiptRupiah >= share) {
    return ProofStatusResult(
      status: ProofStatus.verified,
      isPhotoStillUploading: photoUploading,
      shouldCreateUnuploadedPhotoCheck: false,
      remainingOwnerShareRupiah: 0,
      overpaymentRupiah: overpayment,
    );
  }

  // 4. Cukup bukti
  return ProofStatusResult(
    status: ProofStatus.sufficientProof,
    isPhotoStillUploading: photoUploading,
    shouldCreateUnuploadedPhotoCheck: false,
    remainingOwnerShareRupiah: remaining,
    overpaymentRupiah: 0,
  );
}
