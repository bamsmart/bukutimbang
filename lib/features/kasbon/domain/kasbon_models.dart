/// Named constants for UC-33 & UC-34 kasbon policies.
class KasbonConfig {
  static const int reminderAfterDays = 2;
  static const int expireAfterDays = 7;
  static const int recentShareAverageMonths = 3;

  const KasbonConfig._();
}

/// Counterparty of a kasbon (`kasbon.pihak` in `docs/skema-data.md`).
enum KasbonParty {
  plotOwner('pemilik_lahan'),
  collector('pengepul');

  final String dbValue;
  const KasbonParty(this.dbValue);

  static KasbonParty fromDb(String raw) {
    return KasbonParty.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => KasbonParty.plotOwner,
    );
  }
}

/// Who initiated the kasbon record (`kasbon.diajukan_oleh`).
enum KasbonRequester {
  borrower('peminjam'),
  lender('pemberi');

  final String dbValue;
  const KasbonRequester(this.dbValue);

  static KasbonRequester fromDb(String raw) {
    return KasbonRequester.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => KasbonRequester.borrower,
    );
  }
}

/// Lifecycle status matching `kasbon.status` in `docs/skema-data.md`.
enum KasbonStatus {
  requested('diajukan'),
  approved('disetujui'),
  rejected('ditolak'),
  cancelled('dibatalkan'),
  expired('kedaluwarsa'),
  handedOver('diserahkan'),
  disputed('berselisih'),
  received('diterima');

  final String dbValue;
  const KasbonStatus(this.dbValue);

  static KasbonStatus fromDb(String raw) {
    return KasbonStatus.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => KasbonStatus.requested,
    );
  }
}

/// How agreement was recorded (`kasbon.cara_setuju`).
enum AgreementMethod {
  app('aplikasi'),
  paper('kertas');

  final String dbValue;
  const AgreementMethod(this.dbValue);

  static AgreementMethod fromDb(String? raw) {
    return AgreementMethod.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => AgreementMethod.app,
    );
  }
}

/// Source of an attached agreement photo (`foto_kesepakatan.foto_asal`).
enum PhotoOrigin {
  camera('kamera'),
  gallery('galeri');

  final String dbValue;
  const PhotoOrigin(this.dbValue);

  static PhotoOrigin fromDb(String? raw) {
    return PhotoOrigin.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => PhotoOrigin.camera,
    );
  }
}

/// Role performing a kasbon state transition.
enum KasbonActorRole {
  borrower,
  lender,
  system,
}

/// Thrown when an actor attempts a disallowed kasbon action (e.g. worker trying
/// to approve their own kasbon request, `UC-33-T3`).
class KasbonPermissionException implements Exception {
  final String message;
  const KasbonPermissionException(this.message);

  @override
  String toString() => message;
}

/// Thrown when an invalid kasbon status transition is attempted (`UC-33-T1`).
class InvalidKasbonTransitionException implements Exception {
  final KasbonStatus from;
  final KasbonStatus to;
  const InvalidKasbonTransitionException(this.from, this.to);

  @override
  String toString() =>
      'Perpindahan status kasbon tidak sah: ${from.dbValue} -> ${to.dbValue}';
}

/// Thrown when a remittance attempts to pay more loan installment than the
/// remaining kasbon balance (`UC-33` K5).
class LoanPaymentExceedsBalanceException implements Exception {
  final int requestedAmount;
  final int remainingBalance;

  const LoanPaymentExceedsBalanceException({
    required this.requestedAmount,
    required this.remainingBalance,
  });

  @override
  String toString() =>
      'Cicilan ($requestedAmount) melebihi sisa kasbon ($remainingBalance).';
}

/// Pure state machine governing `kasbon.status` transitions for both UC-33 and UC-34.
class KasbonStateMachine {
  static const Map<KasbonStatus, Set<KasbonStatus>> _allowed = {
    KasbonStatus.requested: {
      KasbonStatus.approved,
      KasbonStatus.rejected,
      KasbonStatus.cancelled,
      KasbonStatus.expired,
    },
    KasbonStatus.approved: {
      KasbonStatus.handedOver,
      KasbonStatus.cancelled,
    },
    KasbonStatus.handedOver: {
      KasbonStatus.received,
      KasbonStatus.disputed,
      KasbonStatus.cancelled,
    },
    KasbonStatus.disputed: {
      KasbonStatus.received,
      KasbonStatus.cancelled,
    },
    KasbonStatus.received: {
      KasbonStatus.cancelled, // only via reversal (`pembalik`) with reason
    },
    KasbonStatus.rejected: {},
    KasbonStatus.cancelled: {},
    KasbonStatus.expired: {},
  };

  /// Returns whether moving from [from] to [to] is structurally valid.
  static bool canTransition(KasbonStatus from, KasbonStatus to) {
    return _allowed[from]?.contains(to) ?? false;
  }

  /// Validates both structural transition and actor role permission (`UC-33-T1`, `T3`):
  /// - Only `lender` may approve, reject, or mark handed over.
  /// - Only `borrower` may confirm `received` ("Uang diterima") or `disputed`
  ///   ("Belum diterima").
  /// - Only `system` may mark `expired` after 7 days.
  static void assertTransition({
    required KasbonStatus from,
    required KasbonStatus to,
    required KasbonActorRole actor,
  }) {
    if (!canTransition(from, to)) {
      throw InvalidKasbonTransitionException(from, to);
    }
    switch (to) {
      case KasbonStatus.approved:
      case KasbonStatus.rejected:
      case KasbonStatus.handedOver:
        if (actor != KasbonActorRole.lender) {
          throw const KasbonPermissionException(
            'Hanya pemberi kasbon yang boleh menyetujui, menolak, atau menyerahkan uang.',
          );
        }
      case KasbonStatus.received:
      case KasbonStatus.disputed:
        if (actor != KasbonActorRole.borrower) {
          throw const KasbonPermissionException(
            'Hanya peminjam yang boleh menyatakan uang diterima atau belum diterima.',
          );
        }
      case KasbonStatus.expired:
        if (actor != KasbonActorRole.system) {
          throw const KasbonPermissionException(
            'Penutupan otomatis 7 hari hanya dilakukan sistem.',
          );
        }
      case KasbonStatus.cancelled:
        // Borrower may cancel own pending request; lender may cancel with reversal.
        if (from == KasbonStatus.received && actor != KasbonActorRole.lender) {
          throw const KasbonPermissionException(
            'Pembatalan kasbon yang sudah diterima harus dilakukan pemberi dengan pembalik.',
          );
        }
      case KasbonStatus.requested:
        throw InvalidKasbonTransitionException(from, to);
    }
  }
}

/// Pure **R17** (`TawaranCicilan`) calculation (`UC-33-T1`, `K4`):
/// `min(cicilan, sisa_kasbon, bagian_penggarap)`, clamped `>= 0`.
///
/// Never deducts automatically; the worker can always change the offered amount
/// down to 0.
int calculateInstallmentOfferR17({
  required int agreedInstallmentRupiah,
  required int remainingKasbonRupiah,
  required int workerShareRupiah,
}) {
  if (agreedInstallmentRupiah <= 0 ||
      remainingKasbonRupiah <= 0 ||
      workerShareRupiah <= 0) {
    return 0;
  }
  var offer = agreedInstallmentRupiah;
  if (remainingKasbonRupiah < offer) offer = remainingKasbonRupiah;
  if (workerShareRupiah < offer) offer = workerShareRupiah;
  return offer;
}

/// Validates that a loan installment payment does not exceed remaining kasbon
/// (`UC-33` K5).
void validateLoanInstallmentPayment({
  required int forLoanAmountRupiah,
  required int remainingKasbonRupiah,
}) {
  if (forLoanAmountRupiah < 0) {
    throw ArgumentError('Cicilan kasbon tidak boleh negatif.');
  }
  if (forLoanAmountRupiah > remainingKasbonRupiah) {
    throw LoanPaymentExceedsBalanceException(
      requestedAmount: forLoanAmountRupiah,
      remainingBalance: remainingKasbonRupiah,
    );
  }
}

/// Returns true if requesting [requestedAmountRupiah] would push the balance
/// above [limitRupiah]. Requests over limit are STILL allowed with a badge.
bool isOverKasbonLimit({
  required int remainingKasbonRupiah,
  required int requestedAmountRupiah,
  int? limitRupiah,
}) {
  if (limitRupiah == null || limitRupiah <= 0) return false;
  return (remainingKasbonRupiah + requestedAmountRupiah) > limitRupiah;
}

/// Age-based daily action for an unanswered kasbon request (`K8`).
enum KasbonAgeAction {
  none,
  sendDay2Reminder,
  expireAfter7Days,
}

/// Evaluates whether a pending `diajukan` request needs a day-2 reminder or
/// day-7 automatic closure (`UC-33-T6`, `K8`).
KasbonAgeAction evaluateKasbonAge({
  required String createdAtIso,
  required DateTime nowUtc,
  required KasbonStatus status,
}) {
  if (status != KasbonStatus.requested) return KasbonAgeAction.none;
  final created = DateTime.tryParse(createdAtIso)?.toUtc();
  if (created == null) return KasbonAgeAction.none;
  final ageDays = nowUtc.toUtc().difference(created).inDays;
  if (ageDays >= KasbonConfig.expireAfterDays) {
    return KasbonAgeAction.expireAfter7Days;
  }
  if (ageDays >= KasbonConfig.reminderAfterDays) {
    return KasbonAgeAction.sendDay2Reminder;
  }
  return KasbonAgeAction.none;
}

/// One row from `kasbon`.
class KasbonRecord {
  final String id;
  final KasbonParty party;
  final String? plotId;
  final String? tenancyId;
  final String? businessId;
  final String? memberId;
  final KasbonRequester requestedBy;
  final bool isOpeningBalance;
  final int requestedAmountRupiah;
  final int? approvedAmountRupiah;
  final String? purpose;
  final int? installmentRupiah;
  final String? dueDateYmd;
  final KasbonStatus status;
  final String createdAt;
  final String createdBy;
  final String? answeredAt;
  final String? answerReason;
  final String? handedOverAt;
  final String? receivedAt;
  final String? proofPath;
  final AgreementMethod agreementMethod;

  const KasbonRecord({
    required this.id,
    required this.party,
    this.plotId,
    this.tenancyId,
    this.businessId,
    this.memberId,
    required this.requestedBy,
    required this.isOpeningBalance,
    required this.requestedAmountRupiah,
    this.approvedAmountRupiah,
    this.purpose,
    this.installmentRupiah,
    this.dueDateYmd,
    required this.status,
    required this.createdAt,
    required this.createdBy,
    this.answeredAt,
    this.answerReason,
    this.handedOverAt,
    this.receivedAt,
    this.proofPath,
    required this.agreementMethod,
  });

  int get effectiveAmountRupiah => approvedAmountRupiah ?? requestedAmountRupiah;

  factory KasbonRecord.fromRow(Map<String, dynamic> row) {
    return KasbonRecord(
      id: row['id'] as String,
      party: KasbonParty.fromDb((row['pihak'] as String?) ?? 'pemilik_lahan'),
      plotId: row['lahan_id'] as String?,
      tenancyId: row['garapan_id'] as String?,
      businessId: row['bisnis_id'] as String?,
      memberId: row['anggota_id'] as String?,
      requestedBy: KasbonRequester.fromDb(
        (row['diajukan_oleh'] as String?) ?? 'peminjam',
      ),
      isOpeningBalance: ((row['saldo_awal'] as int?) ?? 0) == 1,
      requestedAmountRupiah: (row['jumlah_diminta'] as int?) ?? 0,
      approvedAmountRupiah: row['jumlah_disetujui'] as int?,
      purpose: row['keperluan'] as String?,
      installmentRupiah: row['cicilan'] as int?,
      dueDateYmd: row['jatuh_tempo'] as String?,
      status: KasbonStatus.fromDb((row['status'] as String?) ?? 'diajukan'),
      createdAt: (row['dibuat_pada'] as String?) ?? '',
      createdBy: (row['dibuat_oleh'] as String?) ?? '',
      answeredAt: row['dijawab_pada'] as String?,
      answerReason: row['alasan_jawaban'] as String?,
      handedOverAt: row['diserahkan_pada'] as String?,
      receivedAt: row['diterima_pada'] as String?,
      proofPath: row['bukti_path'] as String?,
      agreementMethod: AgreementMethod.fromDb(row['cara_setuju'] as String?),
    );
  }
}

/// Append-only agreement photo row (`foto_kesepakatan`), shared across
/// UC-10, UC-33, and UC-34 (`UC-33-T7`, K9, K10).
class AgreementPhotoRecord {
  final String id;
  final String? kasbonId;
  final String? ledgerEntryId;
  final String? plotId;
  final String? tenancyId;
  final String? businessId;
  final String? memberId;
  final String photoPath;
  final PhotoOrigin origin;
  final String? note;
  final String createdAt;
  final String createdBy;
  final String? senderDisplayName;
  final bool isPendingUpload;

  const AgreementPhotoRecord({
    required this.id,
    this.kasbonId,
    this.ledgerEntryId,
    this.plotId,
    this.tenancyId,
    this.businessId,
    this.memberId,
    required this.photoPath,
    required this.origin,
    this.note,
    required this.createdAt,
    required this.createdBy,
    this.senderDisplayName,
    this.isPendingUpload = false,
  });
}

/// Summary view model for UC-33 plot kasbon screens.
class PlotKasbonSummary {
  final String plotId;
  final String plotName;
  final String tenancyId;
  final String workerName;
  final bool workerHasAccount;
  final bool tenancyIsActive;
  final int remainingBalanceRupiah;
  final int? limitRupiah;
  final int averageWorkerShare3MonthsRupiah;
  final List<KasbonRecord> requests;
  final Map<String, List<AgreementPhotoRecord>> photosByKasbonId;

  const PlotKasbonSummary({
    required this.plotId,
    required this.plotName,
    required this.tenancyId,
    required this.workerName,
    required this.workerHasAccount,
    required this.tenancyIsActive,
    required this.remainingBalanceRupiah,
    this.limitRupiah,
    required this.averageWorkerShare3MonthsRupiah,
    required this.requests,
    this.photosByKasbonId = const {},
  });
}
