/// Role of an account within a collector business (`peran_pengguna.peran`).
enum BusinessRole {
  owner('pemilik_bisnis'),
  staff('petugas'),
  none('');

  final String dbValue;
  const BusinessRole(this.dbValue);

  bool get isOwner => this == BusinessRole.owner;
  bool get isStaff => this == BusinessRole.staff;
  bool get hasAccess => this != BusinessRole.none;

  static BusinessRole fromDbValue(String? value) {
    return switch (value) {
      'pemilik_bisnis' => BusinessRole.owner,
      'petugas' => BusinessRole.staff,
      _ => BusinessRole.none,
    };
  }
}

/// Menu visibility matrix enforced on the collector UI for [BusinessRole].
///
/// Matches `docs/usecase/UC-26-petugas-timbang.md`:
/// - Staff only sees: Timbang (weighing), Nota (receipts), Anggota (members).
/// - Staff does NOT see: Harga (prices), Potongan (deduction rules),
///   Penjualan & Laba (factory sales), Pengaturan Bisnis, Petugas.
class StaffMenuPermissions {
  final bool canWeigh;
  final bool canViewReceipts;
  final bool canManageMembers;
  final bool canManagePrices;
  final bool canManageDeductions;
  final bool canViewProfitAndSales;
  final bool canManageBusinessSettings;
  final bool canManageStaff;

  const StaffMenuPermissions({
    required this.canWeigh,
    required this.canViewReceipts,
    required this.canManageMembers,
    required this.canManagePrices,
    required this.canManageDeductions,
    required this.canViewProfitAndSales,
    required this.canManageBusinessSettings,
    required this.canManageStaff,
  });

  factory StaffMenuPermissions.forRole(BusinessRole role) {
    return switch (role) {
      BusinessRole.owner => const StaffMenuPermissions(
        canWeigh: true,
        canViewReceipts: true,
        canManageMembers: true,
        canManagePrices: true,
        canManageDeductions: true,
        canViewProfitAndSales: true,
        canManageBusinessSettings: true,
        canManageStaff: true,
      ),
      BusinessRole.staff => const StaffMenuPermissions(
        canWeigh: true,
        canViewReceipts: true,
        canManageMembers: true,
        canManagePrices: false,
        canManageDeductions: false,
        canViewProfitAndSales: false,
        canManageBusinessSettings: false,
        canManageStaff: false,
      ),
      BusinessRole.none => const StaffMenuPermissions(
        canWeigh: false,
        canViewReceipts: false,
        canManageMembers: false,
        canManagePrices: false,
        canManageDeductions: false,
        canViewProfitAndSales: false,
        canManageBusinessSettings: false,
        canManageStaff: false,
      ),
    };
  }
}

/// An active weighing staff member recorded in `peran_pengguna`.
class StaffMember {
  final String roleRowId;
  final String businessId;
  final String accountId;
  final String name;
  final String? whatsappNumber;
  final String joinedAt;

  const StaffMember({
    required this.roleRowId,
    required this.businessId,
    required this.accountId,
    required this.name,
    this.whatsappNumber,
    required this.joinedAt,
  });
}

/// A pending staff invitation recorded in `undangan` (`jenis = 'petugas'`).
class PendingStaffInvite {
  final String invitationId;
  final String businessId;
  final String inviteeName;
  final String? whatsappNumber;
  final String expiresAt;
  final String createdAt;

  const PendingStaffInvite({
    required this.invitationId,
    required this.businessId,
    required this.inviteeName,
    this.whatsappNumber,
    required this.expiresAt,
    required this.createdAt,
  });

  bool isExpiredAt(DateTime nowUtc) {
    final expiry = DateTime.parse(expiresAt).toUtc();
    return !nowUtc.isBefore(expiry);
  }
}

/// Scale calibration record (`tera timbangan`) entered by the collector.
///
/// Per UC-26 rules: validity end date ([validUntilYmd]) is ALWAYS entered by
/// the collector — the app must never invent or guess the calibration duration.
class ScaleCalibration {
  final String businessId;
  final String? calibratedOnYmd;
  final String? validUntilYmd;
  final int reminderDaysBefore;
  final String? note;

  const ScaleCalibration({
    required this.businessId,
    this.calibratedOnYmd,
    this.validUntilYmd,
    this.reminderDaysBefore = 30,
    this.note,
  });

  bool get isConfigured =>
      validUntilYmd != null && validUntilYmd!.trim().isNotEmpty;
}

/// Status of scale calibration relative to a reference date.
enum ScaleCalibrationStatus {
  notConfigured,
  valid,
  expiringSoon,
  expired,
}

class ScaleCalibrationEvaluation {
  final ScaleCalibrationStatus status;
  final int? daysRemaining;

  const ScaleCalibrationEvaluation({
    required this.status,
    this.daysRemaining,
  });

  bool get needsReminder =>
      status == ScaleCalibrationStatus.expiringSoon ||
      status == ScaleCalibrationStatus.expired;
}

/// Per-staff correction & cancellation metrics for UC-26-T4.
class StaffCorrectionStats {
  final String staffAccountId;
  final String staffName;
  final int totalReceipts;
  final int correctedReceipts;
  final int cancelledReceipts;

  /// Ratio of `(correctedReceipts + cancelledReceipts) / totalReceipts`
  /// expressed in basis points (100% = 10000), rounded half-up.
  final int issueRateBp;

  const StaffCorrectionStats({
    required this.staffAccountId,
    required this.staffName,
    required this.totalReceipts,
    required this.correctedReceipts,
    required this.cancelledReceipts,
    required this.issueRateBp,
  });

  int get totalIssues => correctedReceipts + cancelledReceipts;
}
