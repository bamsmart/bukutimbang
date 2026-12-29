import 'package:bukutimbang/features/garden/domain/auto_checks.dart';

/// Status matching `setoran.status` in `docs/skema-data.md`.
enum RemittanceStatus {
  sent('dikirim'),
  received('diterima'),
  disputed('berselisih'),
  cancelled('dibatalkan');

  final String dbValue;
  const RemittanceStatus(this.dbValue);

  static RemittanceStatus fromDbValue(String raw) {
    return RemittanceStatus.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => RemittanceStatus.sent,
    );
  }
}

/// Payment channel matching `setoran.cara`.
enum RemittanceMethod {
  transfer('transfer'),
  cash('tunai');

  final String dbValue;
  const RemittanceMethod(this.dbValue);

  static RemittanceMethod fromDbValue(String raw) {
    return RemittanceMethod.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => RemittanceMethod.transfer,
    );
  }
}

/// Deadline evaluation for remitting owner share (`UC-18-T7`, `T10`, K6, K11).
enum RemittanceDeadlineState {
  notStarted,
  onTime,
  late,
  unpaidByCollectorOver14Days,
}

class RemittanceDeadlineEvaluation {
  final RemittanceDeadlineState state;
  final int daysLate;
  final int daysWaitingCollector;

  const RemittanceDeadlineEvaluation({
    required this.state,
    this.daysLate = 0,
    this.daysWaitingCollector = 0,
  });

  bool get isLate => state == RemittanceDeadlineState.late;
  bool get shouldSuggestCallCollector =>
      state == RemittanceDeadlineState.unpaidByCollectorOver14Days;
}

/// Threshold after which owner is advised to call the collector (`UC-18`).
const int kCollectorUnpaidCallSuggestionDays = 14;

/// Number of late remittances after which separate payment is suggested (`UC-18`).
const int kLateRemittancesForSeparateSuggestion = 3;

/// Evaluates whether a `nota_lahan` owner share remittance is overdue (`K6`, `K11`):
/// - Price pending (`hasValue == false`) -> deadline NOT started.
/// - Fully remitted (`remainingOwnerShareRupiah <= 0`) -> onTime.
/// - Marked unpaid by collector (`collectorUnpaid == true` and
///   `moneyReceivedByWorkerYmd == null`): deadline has NOT started; if > 14 days
///   since sale date, suggests owner call the collector.
/// - Once paid by collector (`moneyReceivedByWorkerYmd != null`), deadline counts
///   from `moneyReceivedByWorkerYmd` (K11: paid day 10, checked day 11 -> 1 day <= 3 -> onTime!).
/// - Otherwise counts from `saleDateYmd` (K6: day 4 with limit 3 -> 1 day late!).
RemittanceDeadlineEvaluation evaluateRemittanceDeadline({
  required bool hasValue,
  required int remainingOwnerShareRupiah,
  required String saleDateYmd,
  required DateTime todayUtc,
  int maxRemitDays = kDefaultRemitLimitDays,
  bool collectorUnpaid = false,
  String? moneyReceivedByWorkerYmd,
}) {
  if (!hasValue || remainingOwnerShareRupiah <= 0) {
    return const RemittanceDeadlineEvaluation(
      state: RemittanceDeadlineState.onTime,
    );
  }

  final saleDate = DateTime.parse('${saleDateYmd}T00:00:00Z');
  final todayDate = DateTime.utc(todayUtc.year, todayUtc.month, todayUtc.day);

  if (collectorUnpaid &&
      (moneyReceivedByWorkerYmd == null || moneyReceivedByWorkerYmd.isEmpty)) {
    final waitingDays = todayDate.difference(saleDate).inDays;
    if (waitingDays > kCollectorUnpaidCallSuggestionDays) {
      return RemittanceDeadlineEvaluation(
        state: RemittanceDeadlineState.unpaidByCollectorOver14Days,
        daysWaitingCollector: waitingDays,
      );
    }
    return RemittanceDeadlineEvaluation(
      state: RemittanceDeadlineState.notStarted,
      daysWaitingCollector: waitingDays > 0 ? waitingDays : 0,
    );
  }

  final startDate = (moneyReceivedByWorkerYmd != null &&
          moneyReceivedByWorkerYmd.isNotEmpty)
      ? DateTime.parse('${moneyReceivedByWorkerYmd.substring(0, 10)}T00:00:00Z')
      : saleDate;
  final elapsedDays = todayDate.difference(startDate).inDays;
  final lateDays = elapsedDays - maxRemitDays;
  if (lateDays > 0) {
    return RemittanceDeadlineEvaluation(
      state: RemittanceDeadlineState.late,
      daysLate: lateDays,
    );
  }
  return const RemittanceDeadlineEvaluation(
    state: RemittanceDeadlineState.onTime,
  );
}

/// Returns true when owner should be advised (never auto-switched) to discuss
/// separate payment (`terpisah`) after 3 late remittances (`UC-18-T7`).
bool shouldSuggestSeparatePayment(int lateRemittanceCount) =>
    lateRemittanceCount >= kLateRemittancesForSeparateSuggestion;

/// Owner bank account row (`rekening_pemilik`, `UC-18-T9`).
class OwnerBankAccount {
  final String id;
  final String plotId;
  final String bank;
  final String accountNumber;
  final String accountHolderName;
  final String createdAt;

  const OwnerBankAccount({
    required this.id,
    required this.plotId,
    required this.bank,
    required this.accountNumber,
    required this.accountHolderName,
    required this.createdAt,
  });

  /// True for 7 days after change -> displays `"Baru diganti"` badge (`UC-18-T9`).
  bool isRecentlyChanged(DateTime nowUtc) {
    final changedAt = DateTime.tryParse(createdAt)?.toUtc();
    if (changedAt == null) return false;
    return nowUtc.difference(changedAt).inDays < 7;
  }
}

/// Input for one receipt slice inside a remittance (`setoran_nota`).
class RemittanceReceiptAllocation {
  final String plotReceiptId;
  final int amountRupiah;

  const RemittanceReceiptAllocation({
    required this.plotReceiptId,
    required this.amountRupiah,
  });
}

/// Input for one plot slice inside a single multi-plot transfer (`UC-18-T3`).
class MultiPlotRemittanceSlice {
  final String plotId;
  final String tenancyId;
  final String ownerAccountId;
  final int amountRupiah;
  final int forLoanRupiah;
  final List<RemittanceReceiptAllocation> receiptAllocations;

  const MultiPlotRemittanceSlice({
    required this.plotId,
    required this.tenancyId,
    required this.ownerAccountId,
    required this.amountRupiah,
    this.forLoanRupiah = 0,
    required this.receiptAllocations,
  });
}

/// Thrown if a worker attempts to combine plots belonging to different owners
/// into one transfer (`UC-18`).
class DifferentOwnersRemittanceException implements Exception {
  const DifferentOwnersRemittanceException();
}

/// Thrown if a non-owner attempts an owner-only action (confirming/undoing
/// remittance, writing bank account, etc.).
class OwnerOnlyActionException implements Exception {
  final String action;
  const OwnerOnlyActionException(this.action);

  @override
  String toString() => 'OwnerOnlyActionException: $action';
}

/// Validates multi-plot transfer rules (`UC-18-T3`):
/// - All plots MUST share the exact same `ownerAccountId`.
/// - Sum of slice amounts MUST equal [totalTransferRupiah].
/// - Each slice's `forLoanRupiah` cannot exceed its `amountRupiah`.
void validateMultiPlotRemittance({
  required int totalTransferRupiah,
  required List<MultiPlotRemittanceSlice> slices,
}) {
  if (slices.isEmpty) {
    throw ArgumentError('At least one plot slice is required');
  }
  if (totalTransferRupiah <= 0) {
    throw ArgumentError('Transfer amount must be positive');
  }
  final ownerIds = slices.map((s) => s.ownerAccountId).toSet();
  if (ownerIds.length > 1) {
    throw const DifferentOwnersRemittanceException();
  }
  var sum = 0;
  for (final s in slices) {
    if (s.amountRupiah <= 0 || s.forLoanRupiah < 0 || s.forLoanRupiah > s.amountRupiah) {
      throw ArgumentError('Invalid remittance slice amount');
    }
    sum += s.amountRupiah;
  }
  if (sum != totalTransferRupiah) {
    throw ArgumentError(
      'Sum of plot slices ($sum) must equal total transfer ($totalTransferRupiah)',
    );
  }
}

/// Stored remittance record (`setoran`).
class RemittanceRecord {
  final String id;
  final String plotId;
  final String tenancyId;
  final String senderType;
  final int amountRupiah;
  final int forLoanRupiah;
  final String? proofPath;
  final RemittanceMethod method;
  final RemittanceStatus status;
  final String? confirmedAt;
  final String? note;
  final String createdAt;

  const RemittanceRecord({
    required this.id,
    required this.plotId,
    required this.tenancyId,
    required this.senderType,
    required this.amountRupiah,
    required this.forLoanRupiah,
    this.proofPath,
    required this.method,
    required this.status,
    this.confirmedAt,
    this.note,
    required this.createdAt,
  });

  /// Portion of this remittance that pays `bagian_pemilik` (excludes `untuk_pinjaman`).
  int get forShareRupiah => amountRupiah - forLoanRupiah;
}
