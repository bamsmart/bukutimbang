import 'dart:math';

import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';

/// How to handle an installment payment that exceeds the member's current debt
/// balance (`UC-10`: "Ditolak, atau kelebihannya dijadikan titipan").
enum InstallmentExcessAction {
  reject,
  storeAsDeposit,
}

/// Source of an agreement photo stored in `foto_kesepakatan.foto_asal`.
enum AgreementPhotoSource {
  camera('kamera'),
  gallery('galeri');

  final String dbValue;
  const AgreementPhotoSource(this.dbValue);

  static AgreementPhotoSource fromDbValue(String value) {
    return AgreementPhotoSource.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () =>
          throw ArgumentError.value(value, 'value', 'Unknown foto_asal'),
    );
  }
}

/// Domain model for a row in `foto_kesepakatan` attached to a debt `buku_kas`
/// row (`UC-10-T6`, K5).
class AgreementPhoto {
  final String id;
  final String ledgerEntryId;
  final String businessId;
  final String memberId;
  final String photoPath;
  final AgreementPhotoSource photoSource;
  final String? note;
  final String createdAt;

  const AgreementPhoto({
    required this.id,
    required this.ledgerEntryId,
    required this.businessId,
    required this.memberId,
    required this.photoPath,
    required this.photoSource,
    required this.createdAt,
    this.note,
  });
}

/// Domain model for a debt-related row in `buku_kas` (`buku = 'pengepul_anggota'`).
class DebtEntry {
  final String id;
  final String businessId;
  final String memberId;
  final LedgerEntryType type;
  final int amountRupiah;
  final int debtEffectRupiah;
  final int harvestEffectRupiah;
  final LedgerSource source;
  final String createdAt;
  final String? dueDateYmd;
  final String? note;
  final String? reversesId;
  final bool isReversed;
  final String? legacyPhotoPath;
  final List<AgreementPhoto> agreementPhotos;

  const DebtEntry({
    required this.id,
    required this.businessId,
    required this.memberId,
    required this.type,
    required this.amountRupiah,
    required this.debtEffectRupiah,
    required this.harvestEffectRupiah,
    required this.source,
    required this.createdAt,
    required this.isReversed,
    this.dueDateYmd,
    this.note,
    this.reversesId,
    this.legacyPhotoPath,
    this.agreementPhotos = const [],
  });

  bool get isOpeningBalance =>
      type == LedgerEntryType.newDebt &&
      (note?.toLowerCase().contains('saldo awal') ?? false);

  bool get isReversal => type == LedgerEntryType.reversal;

  bool get canBeReversed => !isReversal && !isReversed;

  bool get hasAgreementPhotos =>
      agreementPhotos.isNotEmpty ||
      (legacyPhotoPath != null && legacyPhotoPath!.isNotEmpty);
}

/// Result of splitting a cash installment payment against the current debt
/// balance (`UC-10`).
class InstallmentAllocation {
  final int debtPortionRupiah;
  final int depositPortionRupiah;

  const InstallmentAllocation({
    required this.debtPortionRupiah,
    required this.depositPortionRupiah,
  });

  int get totalPaidRupiah => debtPortionRupiah + depositPortionRupiah;
  bool get hasExcessDeposit => depositPortionRupiah > 0;
}

/// Exception thrown when an installment exceeds current debt and excess is
/// configured to be rejected (`UC-10-T2`).
class InstallmentExceedsDebtException implements Exception {
  final int paymentAmount;
  final int currentDebtBalance;

  const InstallmentExceedsDebtException({
    required this.paymentAmount,
    required this.currentDebtBalance,
  });

  @override
  String toString() =>
      'InstallmentExceedsDebtException(paid=$paymentAmount > debt=$currentDebtBalance)';
}

/// Exception thrown when trying to reverse an entry that is already reversed
/// or is itself a reversal (`UC-10-T3`).
class AlreadyReversedException implements Exception {
  final String entryId;
  const AlreadyReversedException(this.entryId);

  @override
  String toString() => 'AlreadyReversedException($entryId)';
}

/// Normalizes a note for a new debt entry. When [isOpeningBalance] is true,
/// ensures the note contains `"saldo awal"` (`UC-10-T4`).
String? formatNewDebtNote({
  required bool isOpeningBalance,
  String? rawNote,
}) {
  final clean = rawNote?.trim() ?? '';
  if (!isOpeningBalance) {
    return clean.isEmpty ? null : clean;
  }
  if (clean.isEmpty) return 'saldo awal';
  if (clean.toLowerCase().contains('saldo awal')) return clean;
  return 'saldo awal — $clean';
}

/// Validates and splits a cash installment payment (`UC-10-T2`).
///
/// - Rejects non-positive payments.
/// - When [paymentAmount] > [currentDebtBalance]:
///   - Throws [InstallmentExceedsDebtException] if [excessAction] is `reject`.
///   - Splits into `debtPortion = max(0, currentDebtBalance)` and
///     `depositPortion = paymentAmount - debtPortion` if `storeAsDeposit`.
InstallmentAllocation allocateInstallmentPayment({
  required int currentDebtBalance,
  required int paymentAmount,
  required InstallmentExcessAction excessAction,
}) {
  if (paymentAmount <= 0) {
    throw ArgumentError.value(
      paymentAmount,
      'paymentAmount',
      'Jumlah cicilan harus lebih dari 0',
    );
  }
  final effectiveDebt = currentDebtBalance > 0 ? currentDebtBalance : 0;
  if (paymentAmount <= effectiveDebt) {
    return InstallmentAllocation(
      debtPortionRupiah: paymentAmount,
      depositPortionRupiah: 0,
    );
  }

  if (excessAction == InstallmentExcessAction.reject) {
    throw InstallmentExceedsDebtException(
      paymentAmount: paymentAmount,
      currentDebtBalance: effectiveDebt,
    );
  }

  return InstallmentAllocation(
    debtPortionRupiah: effectiveDebt,
    depositPortionRupiah: paymentAmount - effectiveDebt,
  );
}

/// Pure guard (`UC-10-T3`): a `buku_kas` row can be reversed at most once, and
/// a `pembalik` row itself cannot be reversed.
bool canReverseLedgerEntry({
  required String entryId,
  required LedgerEntryType type,
  required Set<String> alreadyReversedIds,
}) {
  if (type == LedgerEntryType.reversal) return false;
  return !alreadyReversedIds.contains(entryId);
}

/// Pure rule (`UC-10-T4`, K3): automatic debt deduction during receipt payment
/// is ONLY offered when `anggota.keadaan_utang == normal`.
///
/// Both `dipersoalkan` (disputed) and `dibekukan` (frozen / deceased) suppress
/// automatic deduction so it defaults to `0`.
bool shouldOfferAutoDebtDeduction(DebtState debtState) {
  return debtState == DebtState.normal;
}

/// Computes the default auto-filled debt deduction amount during receipt
/// payment (`UC-10` K3 + `R6` in `docs/skema-data.md`).
int suggestedAutoDebtDeduction({
  required DebtState debtState,
  required int currentDebtBalance,
  required int remainingReceiptBill,
  required int totalReceiptValue,
  int ownerSharesTotal = 0,
}) {
  if (!shouldOfferAutoDebtDeduction(debtState)) {
    return 0;
  }
  final nonOwnerPortion = totalReceiptValue - ownerSharesTotal;
  final limit = min(
    currentDebtBalance,
    min(remainingReceiptBill, nonOwnerPortion),
  );
  return limit > 0 ? limit : 0;
}

/// Formats an ISO-8601 UTC timestamp (or YYYY-MM-DD) as a clean Indonesian date
/// string `YYYY-MM-DD` for WhatsApp debt details.
String extractYmdDate(String isoTimestampOrYmd) {
  if (isoTimestampOrYmd.length >= 10) {
    return isoTimestampOrYmd.substring(0, 10);
  }
  return isoTimestampOrYmd;
}

/// Builds the WhatsApp detail message for a debt or installment entry
/// (`UC-10-T7`, K4).
///
/// Rules:
/// - Includes entry amount, date, and updated remaining debt balance.
/// - Agreement photos are NEVER attached or linked in the WhatsApp message.
/// - Never sent automatically; only prefilled for the collector to review.
String buildDebtWhatsappMessage({
  required String businessName,
  required String memberName,
  required LedgerEntryType entryType,
  required int entryAmountRupiah,
  required String dateYmd,
  required int remainingDebtRupiah,
  String? dueDateYmd,
  String? note,
  int? depositPortionRupiah,
}) {
  final kindLabel = switch (entryType) {
    LedgerEntryType.newDebt =>
      (note?.toLowerCase().contains('saldo awal') ?? false)
          ? 'Saldo awal utang'
          : 'Utang baru',
    LedgerEntryType.cashInstallment => 'Cicilan utang',
    LedgerEntryType.debtDeduction => 'Potong utang dari nota',
    LedgerEntryType.reversal => 'Pembatalan catatan utang',
    _ => 'Catatan utang',
  };

  final buffer = StringBuffer()
    ..writeln('Rincian Utang — $businessName')
    ..writeln('Anggota: $memberName')
    ..writeln('Tanggal: $dateYmd')
    ..writeln('$kindLabel: ${formatRupiah(entryAmountRupiah)}');

  if (depositPortionRupiah != null && depositPortionRupiah > 0) {
    buffer.writeln(
      'Kelebihan jadi titipan: ${formatRupiah(depositPortionRupiah)}',
    );
  }
  if (dueDateYmd != null && dueDateYmd.trim().isNotEmpty) {
    buffer.writeln('Jatuh tempo: ${dueDateYmd.trim()}');
  }
  buffer
    ..writeln('Sisa utang sekarang: ${formatRupiah(remainingDebtRupiah)}')
    ..write('Bila ada yang tidak cocok, silakan kabari saya.');

  return buffer.toString();
}
