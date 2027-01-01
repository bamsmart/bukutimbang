import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';

/// Thresholds from `UC-22`.
const int kUnexplainedStockDays = 30;
const int kUnitPriceJumpThresholdBp = 2000; // 20%

/// Who paid the cash at purchase time (`biaya_kebun.dibayar_oleh`).
enum ExpensePayer {
  owner('pemilik'),
  worker('penggarap');

  final String dbValue;
  const ExpensePayer(this.dbValue);

  static ExpensePayer fromDbValue(String raw) =>
      raw == 'penggarap' ? ExpensePayer.worker : ExpensePayer.owner;
}

/// Accounting classification (`biaya_kebun.golongan`).
enum ExpenseGroup {
  operational('operasional'),
  investment('investasi');

  final String dbValue;
  const ExpenseGroup(this.dbValue);

  static ExpenseGroup fromDbValue(String raw) =>
      raw == 'investasi' ? ExpenseGroup.investment : ExpenseGroup.operational;
}

/// The 4 responsibility modes defined in **R8** (`docs/skema-data.md`, `UC-22-T1`).
enum ExpenseResponsibilityMode {
  ownerAll,
  workerAll,
  agreedSplit,
  beforeSplit,
}

/// Result of **R8** expense split & cash ledger effect (`UC-22-T1`, `T2`).
class ExpenseSplitResult {
  final int totalAmountRupiah;
  final int ownerPortionBp;
  final int ownerPortionRupiah;
  final int workerPortionRupiah;

  /// Ledger entry type to write after owner approval, or `null` if amount is 0.
  final LedgerEntryType? ledgerEntryType;

  /// Positive Rupiah amount to write to `buku_kas`, or `0` if skipped.
  final int ledgerEntryAmountRupiah;

  const ExpenseSplitResult({
    required this.totalAmountRupiah,
    required this.ownerPortionBp,
    required this.ownerPortionRupiah,
    required this.workerPortionRupiah,
    this.ledgerEntryType,
    required this.ledgerEntryAmountRupiah,
  });
}

/// Pure R8 calculator (`HitungBiaya`, `UC-22-T1`).
///
/// Covers all 4 responsibility modes:
/// 1. `ownerAll` -> `porsi_pemilik_bp = 10000`
/// 2. `workerAll` -> `porsi_pemilik_bp = 0`
/// 3. `agreedSplit` -> `porsi_pemilik_bp = agreedOwnerBp`
/// 4. `beforeSplit` -> `porsi_pemilik_bp = plotShareOwnerBp` (same share ratio,
///    never deducted twice from the split!)
///
/// Ledger rules (`UC-22`):
/// - Paid by owner: write `biaya_ditanggung_penggarap` = `jumlah - porsi_pemilik`
///   (skip if 0).
/// - Paid by worker: write `penggantian` = `porsi_pemilik` (skip if 0).
ExpenseSplitResult calculateExpenseSplitR8({
  required int amountRupiah,
  required ExpenseResponsibilityMode mode,
  required ExpensePayer paidBy,
  int? agreedOwnerBp,
  int? plotShareOwnerBp,
}) {
  if (amountRupiah <= 0) {
    throw ArgumentError.value(
      amountRupiah,
      'amountRupiah',
      'Jumlah biaya harus > 0',
    );
  }

  final int effectiveBp = switch (mode) {
    ExpenseResponsibilityMode.ownerAll => 10000,
    ExpenseResponsibilityMode.workerAll => 0,
    ExpenseResponsibilityMode.agreedSplit => _requireValidBp(
      agreedOwnerBp,
      'agreedOwnerBp',
    ),
    ExpenseResponsibilityMode.beforeSplit => _requireValidBp(
      plotShareOwnerBp,
      'plotShareOwnerBp',
    ),
  };

  final split = calculateShareSplit(
    valueRupiah: amountRupiah,
    ownerShareBp: effectiveBp,
  );
  final ownerPortion = split.ownerShareRupiah;
  final workerPortion = split.workerShareRupiah;

  final LedgerEntryType? entryType;
  final int entryAmount;
  if (paidBy == ExpensePayer.owner) {
    entryAmount = workerPortion;
    entryType = entryAmount > 0 ? LedgerEntryType.workerBorneCost : null;
  } else {
    entryAmount = ownerPortion;
    entryType = entryAmount > 0 ? LedgerEntryType.reimbursement : null;
  }

  return ExpenseSplitResult(
    totalAmountRupiah: amountRupiah,
    ownerPortionBp: effectiveBp,
    ownerPortionRupiah: ownerPortion,
    workerPortionRupiah: workerPortion,
    ledgerEntryType: entryType,
    ledgerEntryAmountRupiah: entryAmount,
  );
}

/// Computes owner portion directly from stored `(amountRupiah, ownerPortionBp)`
/// using **R8** (`calculateShareSplit`).
int ownerPortionRupiahR8({
  required int amountRupiah,
  required int ownerPortionBp,
}) {
  return calculateShareSplit(
    valueRupiah: amountRupiah,
    ownerShareBp: ownerPortionBp,
  ).ownerShareRupiah;
}

int _requireValidBp(int? bp, String name) {
  if (bp == null || bp < 0 || bp > 10000) {
    throw RangeError.range(bp ?? -1, 0, 10000, name);
  }
  return bp;
}

/// Input plot area for splitting a shared receipt across multiple plots (`UC-22-T1`).
class PlotAreaShareInput {
  final String plotId;
  final int areaM2;

  const PlotAreaShareInput({
    required this.plotId,
    required this.areaM2,
  });
}

/// Splits [totalAmountRupiah] proportionally across [plots] by `areaM2` using
/// **R5** so the sum ALWAYS equals [totalAmountRupiah] (`UC-22-T1`).
Map<String, int> splitExpenseByPlotArea({
  required int totalAmountRupiah,
  required List<PlotAreaShareInput> plots,
}) {
  if (totalAmountRupiah <= 0) {
    throw ArgumentError.value(totalAmountRupiah, 'totalAmountRupiah');
  }
  if (plots.isEmpty) {
    throw ArgumentError('Minimal satu kebun harus dipilih');
  }
  final parts = splitProportionalR5(
    totalAmount: totalAmountRupiah,
    weights: [for (final p in plots) p.areaM2],
  );
  return {
    for (var i = 0; i < plots.length; i++) plots[i].plotId: parts[i],
  };
}

/// Validates manually edited multi-plot expense amounts: sum MUST equal
/// [totalAmountRupiah] and every plot amount must be `> 0` (`UC-22`).
bool validateManualPlotExpenseSplit({
  required int totalAmountRupiah,
  required Map<String, int> amountByPlotId,
}) {
  if (amountByPlotId.isEmpty) return false;
  var sum = 0;
  for (final val in amountByPlotId.values) {
    if (val <= 0) return false;
    sum += val;
  }
  return sum == totalAmountRupiah;
}

/// Checks whether a new unit price is strictly > 20% above [previousUnitPrice]
/// without floating-point money math (`UC-22`).
///
/// Quantities are converted to milli-units (`round(qty * 1000)`) so integer
/// cross-multiplication checks:
/// `newAmount / newQty > prevAmount / prevQty * 1.20`
/// `<=> newAmount * prevMilliQty * 10000 > prevAmount * newMilliQty * 12000`.
bool isUnitPriceExcessivelyHigher({
  required int newAmountRupiah,
  required double? newQuantity,
  required int prevAmountRupiah,
  required double? prevQuantity,
  int thresholdBp = kUnitPriceJumpThresholdBp,
}) {
  if (newQuantity == null ||
      newQuantity <= 0 ||
      prevQuantity == null ||
      prevQuantity <= 0 ||
      prevAmountRupiah <= 0) {
    return false;
  }
  final newMilli = (newQuantity * 1000).round();
  final prevMilli = (prevQuantity * 1000).round();
  if (newMilli <= 0 || prevMilli <= 0) return false;

  final lhs = BigInt.from(newAmountRupiah) *
      BigInt.from(prevMilli) *
      BigInt.from(10000);
  final rhs = BigInt.from(prevAmountRupiah) *
      BigInt.from(newMilli) *
      BigInt.from(10000 + thresholdBp);
  return lhs > rhs;
}

/// Fertilizer / chemical stock status (`UC-22`, `K4`).
class StockItemStatus {
  final String category;
  final String unit;
  final double boughtQuantity;
  final double usedQuantity;
  final double remainingQuantity;
  final String? lastUsageDateYmd;
  final int? daysSinceLastUsage;
  final bool needsExplanationAfter30Days;

  const StockItemStatus({
    required this.category,
    required this.unit,
    required this.boughtQuantity,
    required this.usedQuantity,
    required this.remainingQuantity,
    this.lastUsageDateYmd,
    this.daysSinceLastUsage,
    required this.needsExplanationAfter30Days,
  });
}

/// Evaluates fertilizer/chemical stock (`stok = dibeli - ditebar`) and flags
/// unexplained leftover stock > 30 days after fertilizing (`UC-22`, `K4`).
StockItemStatus evaluateStockStatus({
  required String category,
  required String unit,
  required double boughtQuantity,
  required double usedQuantity,
  required String? lastUsageDateYmd,
  required String todayYmd,
  int alertAfterDays = kUnexplainedStockDays,
}) {
  final remaining = boughtQuantity - usedQuantity;
  final days = lastUsageDateYmd != null
      ? diffDaysYmd(lastUsageDateYmd, todayYmd)
      : null;
  final needsAlert =
      remaining > 0 && days != null && days >= alertAfterDays;

  return StockItemStatus(
    category: category,
    unit: unit,
    boughtQuantity: boughtQuantity,
    usedQuantity: usedQuantity,
    remainingQuantity: remaining,
    lastUsageDateYmd: lastUsageDateYmd,
    daysSinceLastUsage: days,
    needsExplanationAfter30Days: needsAlert,
  );
}

/// Budget vs actual summary for one category or full plot (`UC-22-T4`, `K2`).
class BudgetCategoryComparison {
  final String category;
  final int budgetRupiah;
  final int actualRupiah;

  /// `actualRupiah - budgetRupiah` (negative means under budget, `K2`).
  final int varianceRupiah;

  const BudgetCategoryComparison({
    required this.category,
    required this.budgetRupiah,
    required this.actualRupiah,
    required this.varianceRupiah,
  });
}

class BudgetActualSummary {
  final String plotId;
  final int year;
  final int areaM2;
  final int totalBudgetRupiah;
  final int totalActualRupiah;

  /// `totalActualRupiah - totalBudgetRupiah` (`K2`: 5.050.000 - 5.200.000 = -150.000).
  final int varianceRupiah;

  /// Cost per hectare (`roundHalfUp(actual * 10000, areaM2)`).
  /// Example (`T4`): Rp5.050.000 / 2 ha (20.000 m²) = Rp2.525.000/ha.
  final int costPerHectareRupiah;

  /// Cost per kg produced (`roundHalfUp(actual * 1000, totalNettoGram)`), or null if 0 kg.
  final int? costPerKgRupiah;

  /// Number of completed care tasks in the year (displayed alongside smaller actuals).
  final int completedTasksCount;

  final List<BudgetCategoryComparison> categories;
  final List<StockItemStatus> stockItems;

  const BudgetActualSummary({
    required this.plotId,
    required this.year,
    required this.areaM2,
    required this.totalBudgetRupiah,
    required this.totalActualRupiah,
    required this.varianceRupiah,
    required this.costPerHectareRupiah,
    this.costPerKgRupiah,
    required this.completedTasksCount,
    required this.categories,
    required this.stockItems,
  });
}

/// Computes cost per hectare (`Rp / ha`) using exact integer half-up rounding (`UC-22-T4`).
int calculateCostPerHectareRupiah({
  required int actualCostRupiah,
  required int areaM2,
}) {
  if (areaM2 <= 0) {
    throw ArgumentError.value(areaM2, 'areaM2', 'Luas kebun harus > 0 m²');
  }
  return roundHalfUp(actualCostRupiah * 10000, areaM2);
}

/// Computes cost per kg (`Rp / kg`) using exact integer half-up rounding (`UC-22-T4`).
int? calculateCostPerKgRupiah({
  required int actualCostRupiah,
  required int totalNettoGram,
}) {
  if (totalNettoGram <= 0) return null;
  return roundHalfUp(actualCostRupiah * 1000, totalNettoGram);
}

/// Stored `biaya_kebun` row with derived approval/anomaly metadata.
enum ExpenseStage {
  askingPermission,
  permissionGranted,
  permissionDenied,
  waitingApproval,
  approved,
  rejected,
  cancelled,
}

/// A row of `pemeriksaan` about one expense. A question, never a verdict.
class ExpenseQuestion {
  final String type;
  final String message;
  final String? explanation;

  const ExpenseQuestion({
    required this.type,
    required this.message,
    this.explanation,
  });
}

/// One plot's part of a receipt (`UC-22`).
class ExpensePlotShare {
  final String plotId;
  final String? tenancyId;
  final int amountRupiah;
  final int ownerPortionBp;

  const ExpensePlotShare({
    required this.plotId,
    this.tenancyId,
    required this.amountRupiah,
    required this.ownerPortionBp,
  });
}

class PlotExpense {
  final String id;
  final String plotId;
  final String? tenancyId;
  final String? activityId;
  final String category;
  final int amountRupiah;
  final int ownerPortionBp;
  final ExpensePayer paidBy;
  /// Null while the purchase is only a permission request (`UC-22-T8`).
  final String? payDateYmd;
  final String? useDateYmd;
  final ExpenseGroup group;
  final String? photoPath;
  final String? photoSha256;
  final double? quantityBought;
  final String? unit;
  final String? approvedAt;
  final String? rejectedReason;
  final bool isCancelled;
  final bool hasDuplicatePhotoFlag;
  final bool hasHighUnitPriceFlag;
  final String? permissionGrantedAt;
  final String? permissionDeniedAt;
  final String? permissionDeniedReason;
  final String? goodsArrivedAt;
  final String? arrivalPhotoPath;

  /// Every question about this expense, with the answer already given.
  final List<ExpenseQuestion> questions;
  final String createdAt;
  final String createdBy;

  const PlotExpense({
    required this.id,
    required this.plotId,
    this.tenancyId,
    this.activityId,
    required this.category,
    required this.amountRupiah,
    required this.ownerPortionBp,
    required this.paidBy,
    required this.payDateYmd,
    this.useDateYmd,
    required this.group,
    this.photoPath,
    this.photoSha256,
    this.quantityBought,
    this.unit,
    this.approvedAt,
    this.rejectedReason,
    this.isCancelled = false,
    this.hasDuplicatePhotoFlag = false,
    this.hasHighUnitPriceFlag = false,
    this.permissionGrantedAt,
    this.permissionDeniedAt,
    this.permissionDeniedReason,
    this.goodsArrivedAt,
    this.arrivalPhotoPath,
    this.questions = const [],
    required this.createdAt,
    required this.createdBy,
  });

  bool get isApproved =>
      approvedAt != null && approvedAt!.isNotEmpty && !isCancelled;

  bool get isRejected =>
      rejectedReason != null && rejectedReason!.isNotEmpty && !isApproved;

  bool get isPaid => payDateYmd != null;

  ExpenseStage get stage {
    if (isCancelled) return ExpenseStage.cancelled;
    if (isApproved) return ExpenseStage.approved;
    if (isRejected) return ExpenseStage.rejected;
    if (isPaid) return ExpenseStage.waitingApproval;
    if (permissionDeniedAt != null) return ExpenseStage.permissionDenied;
    if (permissionGrantedAt != null) return ExpenseStage.permissionGranted;
    return ExpenseStage.askingPermission;
  }

  /// Goods can be photographed on arrival once, after they are paid for.
  bool get canConfirmArrival =>
      isPaid &&
      !isCancelled &&
      !isRejected &&
      goodsArrivedAt == null &&
      quantityBought != null;

  String get dateForList => payDateYmd ?? localDayOf(createdAt);

  bool get isStock => useDateYmd == null || useDateYmd!.isEmpty;

  int get ownerPortionRupiah => ownerPortionRupiahR8(
    amountRupiah: amountRupiah,
    ownerPortionBp: ownerPortionBp,
  );

  int get workerPortionRupiah => amountRupiah - ownerPortionRupiah;
}

class OwnerOnlyExpenseException implements Exception {
  final String message;
  const OwnerOnlyExpenseException([
    this.message = 'Hanya pemilik kebun yang dapat menyetujui atau menolak biaya.',
  ]);

  @override
  String toString() => 'OwnerOnlyExpenseException: $message';
}
