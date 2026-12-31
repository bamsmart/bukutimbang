import 'package:bukutimbang/core/money/money.dart';

/// `UC-22`: days before/after an expense in which a receipt deduction may
/// already cover the same harvest or transport cost (`K9`).
const int kDeductedFeeWindowDays = 3;

/// `UC-22`: every tool on the list is photographed every six months.
const int kToolCheckIntervalMonths = 6;

/// Unit of finished work (`tarif_kerja.satuan_kerja`, `biaya_kebun.satuan_kerja`).
enum WorkUnit {
  /// Area in m². The rate is per hectare.
  area('m2', 10000),

  /// Weight in gram. The rate is per kg.
  weight('gram', 1000),

  /// Person-days. The rate is per person per day.
  personDay('hari_orang', 1),

  /// Trees. The rate is per tree.
  tree('pokok', 1);

  final String dbValue;

  /// Divisor of **R18**.
  final int divisor;
  const WorkUnit(this.dbValue, this.divisor);

  static WorkUnit fromDbValue(String raw) =>
      values.firstWhere((u) => u.dbValue == raw);
}

/// Why a wage expense is turned into a question for the owner (**R18**).
enum WageFlag {
  amountAboveCalculation('upah_di_atas_hitungan'),
  priceAboveRate('tarif_di_atas_kesepakatan'),
  areaAbovePlot('luas_kerja_lebih');

  /// Stored in `pemeriksaan.jenis`.
  final String checkType;
  const WageFlag(this.checkType);
}

class WageEvaluation {
  final int calculatedRupiah;
  final List<WageFlag> flags;

  const WageEvaluation({required this.calculatedRupiah, required this.flags});

  bool get isFlagged => flags.isNotEmpty;
}

/// **R18**: `bulat(jumlah_kerja × harga_satuan, pembagi)`.
int calculateWageR18({
  required WorkUnit unit,
  required int workAmount,
  required int unitPriceRupiah,
}) {
  if (workAmount <= 0) throw ArgumentError.value(workAmount, 'workAmount');
  if (unitPriceRupiah <= 0) {
    throw ArgumentError.value(unitPriceRupiah, 'unitPriceRupiah');
  }
  return roundHalfUp(workAmount * unitPriceRupiah, unit.divisor);
}

/// Evaluates all three **R18** flags. [agreedRateRupiah] is the rate effective
/// on the work date, or `null` when the owner has not set one.
WageEvaluation evaluateWageR18({
  required WorkUnit unit,
  required int workAmount,
  required int unitPriceRupiah,
  required int billedRupiah,
  required int? agreedRateRupiah,
  required int plotAreaM2,
}) {
  final calculated = calculateWageR18(
    unit: unit,
    workAmount: workAmount,
    unitPriceRupiah: unitPriceRupiah,
  );
  return WageEvaluation(
    calculatedRupiah: calculated,
    flags: [
      if (billedRupiah > calculated) WageFlag.amountAboveCalculation,
      if (agreedRateRupiah != null && unitPriceRupiah > agreedRateRupiah)
        WageFlag.priceAboveRate,
      if (unit == WorkUnit.area && workAmount > plotAreaM2)
        WageFlag.areaAbovePlot,
    ],
  );
}

/// One name on a daily wage expense (`pekerja_biaya`). Never store ID numbers.
class DailyWorkerInput {
  final String name;
  final int workDays;

  const DailyWorkerInput({required this.name, required this.workDays});
}

/// `K11`: every name is filled and the days add up to [personDays].
bool areDailyWorkersComplete({
  required int personDays,
  required List<DailyWorkerInput> workers,
}) {
  if (workers.isEmpty) return false;
  var total = 0;
  for (final w in workers) {
    if (w.name.trim().isEmpty || w.workDays <= 0) return false;
    total += w.workDays;
  }
  return total == personDays;
}

/// Agreed price for one kind of work (`tarif_kerja`).
class WorkRate {
  final String id;
  final String plotId;
  final String workName;
  final WorkUnit unit;
  final int unitPriceRupiah;
  final String effectiveFromYmd;
  final String? workerApprovedAt;

  const WorkRate({
    required this.id,
    required this.plotId,
    required this.workName,
    required this.unit,
    required this.unitPriceRupiah,
    required this.effectiveFromYmd,
    this.workerApprovedAt,
  });

  bool get isWorkerApproved => workerApprovedAt != null;
}

/// Latest rate of [workName] and [unit] in effect on [dateYmd], or `null`.
WorkRate? effectiveWorkRate({
  required List<WorkRate> rates,
  required String workName,
  required WorkUnit unit,
  required String dateYmd,
}) {
  final key = workName.trim().toLowerCase();
  WorkRate? best;
  for (final r in rates) {
    if (r.unit != unit || r.workName.trim().toLowerCase() != key) continue;
    if (r.effectiveFromYmd.compareTo(dateYmd) > 0) continue;
    if (best == null ||
        r.effectiveFromYmd.compareTo(best.effectiveFromYmd) >= 0) {
      best = r;
    }
  }
  return best;
}

/// `K8`: an empty limit means spending may go ahead, still subject to approval.
bool needsSpendingPermission({
  required int amountRupiah,
  required int? limitRupiah,
}) => limitRupiah != null && amountRupiah > limitRupiah;

/// Whether [category] is a harvest or transport cost that a collector may have
/// already deducted from the receipt (`K9`).
bool isHarvestOrTransportCost(String category) {
  final lower = category.toLowerCase();
  return lower.contains('panen') || lower.contains('angkut');
}

enum ToolCondition {
  present('ada'),
  broken('rusak'),
  lost('hilang');

  final String dbValue;
  const ToolCondition(this.dbValue);

  static ToolCondition fromDbValue(String? raw) => values.firstWhere(
    (c) => c.dbValue == raw,
    orElse: () => ToolCondition.present,
  );
}

/// A tool owned by the plot owner (`barang_kebun`).
class PlotTool {
  final String id;
  final String plotId;
  final String tenancyId;
  final String name;
  final String? photoPath;
  final ToolCondition condition;
  final String? lastCheckedAt;
  final String? replacesId;
  final String? expenseId;
  final String? returnedAt;
  final String createdAt;

  const PlotTool({
    required this.id,
    required this.plotId,
    required this.tenancyId,
    required this.name,
    this.photoPath,
    required this.condition,
    this.lastCheckedAt,
    this.replacesId,
    this.expenseId,
    this.returnedAt,
    required this.createdAt,
  });

  /// Due six calendar months after the last check, or after it was listed.
  bool isCheckDue(DateTime nowUtc) {
    if (returnedAt != null || condition == ToolCondition.lost) return false;
    final last = DateTime.parse(lastCheckedAt ?? createdAt).toUtc();
    final lastDay = DateTime.utc(
      last.year,
      last.month + kToolCheckIntervalMonths + 1,
      0,
    ).day;
    final due = DateTime.utc(
      last.year,
      last.month + kToolCheckIntervalMonths,
      last.day > lastDay ? lastDay : last.day,
    );
    return !nowUtc.isBefore(due);
  }
}
