import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/staff/domain/staff_models.dart';

/// Minimal receipt row input for [StaffCorrectionCalculator].
class StaffReceiptRecord {
  final String receiptId;
  final String createdByAccountId;
  final String status;
  final String? correctsReceiptId;

  const StaffReceiptRecord({
    required this.receiptId,
    required this.createdByAccountId,
    required this.status,
    this.correctsReceiptId,
  });
}

/// Computes per-staff correction & cancellation report (`UC-26-T4`).
///
/// Attribution rules:
/// - Draft receipts (`status == 'draf'`) are ignored because they are not yet
///   finalized.
/// - A receipt is counted as "corrected" for the staff who created the
///   ORIGINAL receipt whenever another non-draft receipt references it via
///   `mengoreksi_nota_id`.
/// - A receipt is counted as "cancelled" for its creator when its own status
///   is `dibatalkan` AND no replacement correction receipt points to it (so a
///   replaced receipt is counted once as corrected, not double-counted).
/// - Correction replacement receipts themselves are NOT counted as new
///   original errors unless they in turn get corrected/cancelled.
class StaffCorrectionCalculator {
  const StaffCorrectionCalculator();

  List<StaffCorrectionStats> calculate({
    required List<StaffReceiptRecord> receipts,
    required Map<String, String> staffNamesByAccountId,
  }) {
    final finalized = receipts
        .where((r) => r.status != 'draf')
        .toList();

    final correctedOriginalIds = <String>{
      for (final r in finalized)
        if (r.correctsReceiptId != null && r.correctsReceiptId!.isNotEmpty)
          r.correctsReceiptId!,
    };

    final totalByStaff = <String, int>{};
    final correctedByStaff = <String, int>{};
    final cancelledByStaff = <String, int>{};

    for (final r in finalized) {
      final actor = r.createdByAccountId;
      totalByStaff[actor] = (totalByStaff[actor] ?? 0) + 1;

      if (correctedOriginalIds.contains(r.receiptId)) {
        correctedByStaff[actor] = (correctedByStaff[actor] ?? 0) + 1;
      } else if (r.status == 'dibatalkan') {
        cancelledByStaff[actor] = (cancelledByStaff[actor] ?? 0) + 1;
      }
    }

    final allStaffIds = <String>{
      ...staffNamesByAccountId.keys,
      ...totalByStaff.keys,
    };

    final results = <StaffCorrectionStats>[];
    for (final accountId in allStaffIds) {
      final total = totalByStaff[accountId] ?? 0;
      final corrected = correctedByStaff[accountId] ?? 0;
      final cancelled = cancelledByStaff[accountId] ?? 0;
      final issues = corrected + cancelled;
      final rateBp = total == 0 ? 0 : roundHalfUp(issues * 10000, total);

      results.add(
        StaffCorrectionStats(
          staffAccountId: accountId,
          staffName: staffNamesByAccountId[accountId] ?? accountId,
          totalReceipts: total,
          correctedReceipts: corrected,
          cancelledReceipts: cancelled,
          issueRateBp: rateBp,
        ),
      );
    }

    results.sort((a, b) {
      final rateCmp = b.issueRateBp.compareTo(a.issueRateBp);
      if (rateCmp != 0) return rateCmp;
      final totalCmp = b.totalReceipts.compareTo(a.totalReceipts);
      if (totalCmp != 0) return totalCmp;
      return a.staffName.compareTo(b.staffName);
    });

    return results;
  }
}

/// Evaluates scale calibration validity and reminder window (`UC-26-T4`).
///
/// The collector explicitly provides [ScaleCalibration.validUntilYmd]; this
/// evaluator never guesses or hardcodes calibration duration.
class ScaleCalibrationEvaluator {
  const ScaleCalibrationEvaluator();

  ScaleCalibrationEvaluation evaluate({
    required ScaleCalibration? calibration,
    required String todayYmd,
  }) {
    if (calibration == null || !calibration.isConfigured) {
      return const ScaleCalibrationEvaluation(
        status: ScaleCalibrationStatus.notConfigured,
      );
    }

    final today = _parseYmd(todayYmd);
    final expiry = _parseYmd(calibration.validUntilYmd!);
    if (today == null || expiry == null) {
      return const ScaleCalibrationEvaluation(
        status: ScaleCalibrationStatus.notConfigured,
      );
    }

    final remaining = expiry.difference(today).inDays;
    if (remaining < 0) {
      return ScaleCalibrationEvaluation(
        status: ScaleCalibrationStatus.expired,
        daysRemaining: remaining,
      );
    }
    if (remaining <= calibration.reminderDaysBefore) {
      return ScaleCalibrationEvaluation(
        status: ScaleCalibrationStatus.expiringSoon,
        daysRemaining: remaining,
      );
    }
    return ScaleCalibrationEvaluation(
      status: ScaleCalibrationStatus.valid,
      daysRemaining: remaining,
    );
  }

  DateTime? _parseYmd(String ymd) {
    final parts = ymd.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime.utc(y, m, d);
  }
}
