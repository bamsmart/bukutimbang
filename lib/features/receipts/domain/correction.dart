import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';

/// Exception thrown when a receipt already has an active/locked correction
/// (`UC-13-T6`, K5: at most one correction per receipt).
class DuplicateCorrectionException implements Exception {
  final String originalReceiptId;
  const DuplicateCorrectionException(this.originalReceiptId);

  @override
  String toString() => 'DuplicateCorrectionException($originalReceiptId)';
}

/// Validates that a correction/cancellation reason is non-empty (`UC-13-T2`).
String validateCorrectionReason(String? rawReason) {
  final clean = rawReason?.trim() ?? '';
  if (clean.isEmpty) {
    throw ArgumentError('Alasan koreksi atau pembatalan wajib diisi');
  }
  return clean;
}

/// Determines `nota_akar_id` for a replacement receipt (`UC-13-T1`, K1, K3):
/// - Same member: keeps `oldReceipt.rootReceiptId` so existing payments carry
///   over to the replacement receipt.
/// - Different member: uses `newReceiptId` as a fresh root, because the old
///   member's payments are converted into their own `titipan`.
String resolveCorrectionRootReceiptId({
  required Receipt oldReceipt,
  required String newReceiptId,
  required String newMemberId,
}) {
  if (oldReceipt.memberId == newMemberId) {
    return oldReceipt.rootReceiptId;
  }
  return newReceiptId;
}

/// Summary comparing an old cancelled receipt and its replacement (`UC-13`).
class CorrectionComparison {
  final Receipt oldReceipt;
  final Receipt newReceipt;
  final int oldTotalRupiah;
  final int newTotalRupiah;
  final int remainingBillAfterRupiah;

  const CorrectionComparison({
    required this.oldReceipt,
    required this.newReceipt,
    required this.oldTotalRupiah,
    required this.newTotalRupiah,
    required this.remainingBillAfterRupiah,
  });

  int get deltaRupiah => newTotalRupiah - oldTotalRupiah;
  int get overpaidRupiah =>
      remainingBillAfterRupiah < 0 ? -remainingBillAfterRupiah : 0;
  int get unpaidShortfallRupiah =>
      remainingBillAfterRupiah > 0 ? remainingBillAfterRupiah : 0;
}

/// Alert for a payment made on one device against a receipt cancelled on
/// another device while offline (`UC-13-T6`).
///
/// Both records are accepted because cash actually changed hands; the payment
/// is offered to be converted into member `titipan`.
class OrphanedPaymentOnCancelledReceipt {
  final String receiptId;
  final String rootReceiptId;
  final String receiptNumber;
  final String memberId;
  final String memberName;
  final String paymentDeviceCode;
  final String cancellationDeviceCode;
  final int paidAmountRupiah;
  final List<String> paymentRowIds;

  const OrphanedPaymentOnCancelledReceipt({
    required this.receiptId,
    required this.rootReceiptId,
    required this.receiptNumber,
    required this.memberId,
    required this.memberName,
    required this.paymentDeviceCode,
    required this.cancellationDeviceCode,
    required this.paidAmountRupiah,
    required this.paymentRowIds,
  });
}

/// Pure helper for identifying a receipt that was cancelled while still having
/// active unreversed payments (e.g. paid on HP-A and cancelled on HP-B
/// offline, `UC-13-T6`).
OrphanedPaymentOnCancelledReceipt? detectOrphanedPaymentOnCancelledReceipt({
  required Receipt receipt,
  required String memberName,
  required bool hasActiveReplacementOnSameRoot,
  required int activePaidRupiah,
  required List<String> activePaymentRowIds,
  required String paymentDeviceCode,
  required String cancellationDeviceCode,
}) {
  if (receipt.status != ReceiptStatus.cancelled) return null;
  if (hasActiveReplacementOnSameRoot) return null;
  if (activePaidRupiah <= 0 || activePaymentRowIds.isEmpty) return null;

  return OrphanedPaymentOnCancelledReceipt(
    receiptId: receipt.id,
    rootReceiptId: receipt.rootReceiptId,
    receiptNumber: receipt.number,
    memberId: receipt.memberId,
    memberName: memberName,
    paymentDeviceCode: paymentDeviceCode,
    cancellationDeviceCode: cancellationDeviceCode,
    paidAmountRupiah: activePaidRupiah,
    paymentRowIds: activePaymentRowIds,
  );
}
