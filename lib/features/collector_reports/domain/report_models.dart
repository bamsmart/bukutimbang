import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';

/// Period filter modes supported on the collector report screen (`UC-14`).
enum ReportPeriodType {
  session,
  month,
  range,
}

/// Computes the weighted average price per kg (int rupiah) from the sum of
/// weighing line values (`timbangan.nilai`, BEFORE `nota.penyesuaian`) and
/// the sum of weighing line net weights (`timbangan.netto_gram`).
///
/// Uses half-up integer rounding (`roundHalfUp`) — zero `double`.
/// Returns `null` when [sumTimbanganNettoGram] is `<= 0`.
int? calculateWeightedAveragePricePerKg({
  required int sumTimbanganValuesRupiah,
  required int sumTimbanganNettoGram,
}) {
  if (sumTimbanganNettoGram <= 0) return null;
  return roundHalfUp(sumTimbanganValuesRupiah * 1000, sumTimbanganNettoGram);
}

/// Session filter option for the per-session recap selector.
class CollectorSessionOption {
  final String id;
  final String dateYmd;
  final String locationName;

  const CollectorSessionOption({
    required this.id,
    required this.dateYmd,
    required this.locationName,
  });
}

/// Receipt row displayed inside a recap or member breakdown (`UC-14`).
class ReceiptRecapItem {
  final String receiptId;
  final String rootReceiptId;
  final String number;
  final String memberId;
  final String memberName;
  final String sessionDateYmd;
  final ReceiptStatus status;
  final int nettoGram;
  final int? totalValueRupiah;
  final int paidRupiah;
  final int unpaidRupiah;

  const ReceiptRecapItem({
    required this.receiptId,
    required this.rootReceiptId,
    required this.number,
    required this.memberId,
    required this.memberName,
    required this.sessionDateYmd,
    required this.status,
    required this.nettoGram,
    required this.totalValueRupiah,
    required this.paidRupiah,
    required this.unpaidRupiah,
  });
}

/// Aggregated recap row per member (`UC-14-T1`).
class MemberRecapRow {
  final String memberId;
  final String memberName;
  final int receiptCount;
  final int totalNettoGram;
  final int totalValueRupiah;
  final int totalPaidRupiah;
  final int totalUnpaidRupiah;
  final List<ReceiptRecapItem> receipts;

  const MemberRecapRow({
    required this.memberId,
    required this.memberName,
    required this.receiptCount,
    required this.totalNettoGram,
    required this.totalValueRupiah,
    required this.totalPaidRupiah,
    required this.totalUnpaidRupiah,
    required this.receipts,
  });
}

/// Full summary returned by `CollectorReportRepository.loadRecap`.
class CollectorRecapSummary {
  final int lockedReceiptCount;
  final int totalNettoGram;
  final int totalValueRupiah;
  final int totalPaidRupiah;
  final int totalUnpaidRupiah;
  final int pendingPriceCount;
  final int pendingPriceNettoGram;
  final int? averagePricePerKg;
  final bool isUpdated;
  final List<MemberRecapRow> members;
  final List<ReceiptRecapItem> receipts;

  const CollectorRecapSummary({
    this.lockedReceiptCount = 0,
    this.totalNettoGram = 0,
    this.totalValueRupiah = 0,
    this.totalPaidRupiah = 0,
    this.totalUnpaidRupiah = 0,
    this.pendingPriceCount = 0,
    this.pendingPriceNettoGram = 0,
    this.averagePricePerKg,
    this.isUpdated = false,
    this.members = const [],
    this.receipts = const [],
  });

  bool get isEmpty =>
      lockedReceiptCount == 0 &&
      pendingPriceCount == 0 &&
      receipts.isEmpty;
}

/// One unpaid receipt row ordered oldest-first (`UC-14-T2`, K2).
class UnpaidReceiptItem {
  final String receiptId;
  final String rootReceiptId;
  final String number;
  final String memberId;
  final String memberName;
  final String sessionDateYmd;
  final String lockedAt;
  final int nettoGram;
  final int totalValueRupiah;
  final int paidRupiah;
  final int unpaidRupiah;

  const UnpaidReceiptItem({
    required this.receiptId,
    required this.rootReceiptId,
    required this.number,
    required this.memberId,
    required this.memberName,
    required this.sessionDateYmd,
    required this.lockedAt,
    required this.nettoGram,
    required this.totalValueRupiah,
    required this.paidRupiah,
    required this.unpaidRupiah,
  });
}

/// Single monthly data point for the kg & average-price charts (`UC-14-T3`).
///
/// When a month has no locked receipts, [nettoGram] and [averagePricePerKg]
/// are both `null` (`hasData == false`). Charts MUST keep empty months blank
/// and MUST NOT interpolate or connect lines across them.
class MonthlyChartPoint {
  final String yearMonth; // YYYY-MM
  final int? nettoGram;
  final int? averagePricePerKg;

  const MonthlyChartPoint({
    required this.yearMonth,
    this.nettoGram,
    this.averagePricePerKg,
  });

  bool get hasData => nettoGram != null && nettoGram! > 0;
}

/// Splits a list of [MonthlyChartPoint] into contiguous non-empty index groups
/// so line charts never bridge across empty months (`UC-14-T3`).
List<List<int>> segmentNonEmptyChartIndices(List<MonthlyChartPoint> points) {
  final segments = <List<int>>[];
  var current = <int>[];
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    if (p.hasData && p.averagePricePerKg != null) {
      current.add(i);
    } else if (current.isNotEmpty) {
      segments.add(current);
      current = <int>[];
    }
  }
  if (current.isNotEmpty) {
    segments.add(current);
  }
  return segments;
}

/// Generates [count] consecutive `YYYY-MM` labels ending at [endYearMonth].
List<String> recentYearMonths({
  required DateTime endUtc,
  int count = 6,
}) {
  final result = <String>[];
  for (var offset = count - 1; offset >= 0; offset--) {
    final totalMonths = endUtc.year * 12 + (endUtc.month - 1) - offset;
    final y = totalMonths ~/ 12;
    final m = (totalMonths % 12) + 1;
    result.add(
      '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}',
    );
  }
  return result;
}
