import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';

/// How operational expenses are distributed across months in UC-23 (`UC-23-T5`).
enum ExpenseDistributionMode {
  /// Default: expenses appear in the month of `tanggal_bayar`.
  cashDate,

  /// `beban merata`: expenses with `tanggal_pakai` in the year are divided
  /// across 12 months (using exact R5 integer split). Unspent stock
  /// (`tanggal_pakai IS NULL`) is excluded until used.
  spreadTwelveMonths,
}

/// Minimal expense input for **R9** net income calculation (`UC-23-T1`).
class NetIncomeExpenseInput {
  final int amountRupiah;
  final int ownerPortionBp;
  final ExpenseGroup group;
  final bool isApproved;

  const NetIncomeExpenseInput({
    required this.amountRupiah,
    required this.ownerPortionBp,
    this.group = ExpenseGroup.operational,
    this.isApproved = true,
  });
}

/// Result of **R9** (`HitungBersih`, `UC-23-T1`, `docs/contoh-hitungan.json#R9_penghasilan_bersih`).
class OwnerNetIncomeResult {
  final int ownerIncomeRupiah;
  final int ownerOperationalExpenseRupiah;
  final int netIncomeRupiah;
  final int ownerInvestmentExpenseRupiah;

  const OwnerNetIncomeResult({
    required this.ownerIncomeRupiah,
    required this.ownerOperationalExpenseRupiah,
    required this.netIncomeRupiah,
    required this.ownerInvestmentExpenseRupiah,
  });
}

/// Pure **R9** calculation (`HitungBersih`, `UC-23-T1`):
/// - `ownerIncomeRupiah`: sum of owner shares (`bagian_pemilik`).
/// - `ownerOperationalExpenseRupiah`: sum of `ownerPortionRupiahR8` for
///   approved operational expenses (`golongan == operational`).
/// - `netIncomeRupiah = ownerIncomeRupiah - ownerOperationalExpenseRupiah`
///   (negative losses stay negative!).
/// - `ownerInvestmentExpenseRupiah`: approved investments kept strictly
///   OUTSIDE `netIncomeRupiah`.
OwnerNetIncomeResult calculateOwnerNetIncomeR9({
  required int ownerIncomeRupiah,
  required List<NetIncomeExpenseInput> expenses,
}) {
  var operationalCost = 0;
  var investmentCost = 0;

  for (final e in expenses) {
    if (!e.isApproved) continue; // K3 in UC-22: unapproved expenses never count
    final ownerPortion = ownerPortionRupiahR8(
      amountRupiah: e.amountRupiah,
      ownerPortionBp: e.ownerPortionBp,
    );
    if (e.group == ExpenseGroup.investment) {
      investmentCost += ownerPortion;
    } else {
      operationalCost += ownerPortion;
    }
  }

  return OwnerNetIncomeResult(
    ownerIncomeRupiah: ownerIncomeRupiah,
    ownerOperationalExpenseRupiah: operationalCost,
    netIncomeRupiah: ownerIncomeRupiah - operationalCost,
    ownerInvestmentExpenseRupiah: investmentCost,
  );
}

/// Pure **R10** calculation ("Sudah di tangan", `UC-23-T1`, `K3`):
/// `confirmedRemittancesForShareRupiah - ownerPaidOperationalExpensesRupiah - reimbursementPaidByOwnerRupiah`
///
/// Unconfirmed remittances / unreceived owner share (e.g. Rp665.000 in `K3`)
/// are NOT included in [confirmedRemittancesForShareRupiah], so they appear in
/// R9 `netIncomeRupiah` but NOT in R10 `cashInHandRupiah`.
int calculateCashInHandR10({
  required int confirmedRemittancesForShareRupiah,
  required int ownerPaidOperationalExpensesRupiah,
  required int reimbursementPaidByOwnerRupiah,
}) {
  return confirmedRemittancesForShareRupiah -
      ownerPaidOperationalExpensesRupiah -
      reimbursementPaidByOwnerRupiah;
}

/// Distributes an annual integer amount across 12 months with exact integer
/// remainder handling so `sum == annualAmount` (`UC-23-T5`).
List<int> spreadAcrossTwelveMonths(int annualAmountRupiah) {
  if (annualAmountRupiah == 0) return List<int>.filled(12, 0);
  return splitProportionalR5(
    totalAmount: annualAmountRupiah,
    weights: const [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
  );
}

/// Computes net income per hectare (`Rp/ha`) for sorting plots (`UC-23`).
int calculateNetPerHectareRupiah({
  required int netIncomeRupiah,
  required int areaM2,
}) {
  if (areaM2 <= 0) return 0;
  return roundHalfUp(netIncomeRupiah * 10000, areaM2);
}

/// One traceable sale receipt row inside a month drill-down (`UC-23-T4`).
class ReportReceiptLine {
  final String plotReceiptId;
  final String plotId;
  final String plotName;
  final PlotCommodity commodity;
  final String dateYmd;
  final String collectorName;
  final int nettoGram;
  final int? totalValueRupiah;
  final int? ownerShareRupiah;
  final bool isUnverified;
  final bool isUpdated;

  const ReportReceiptLine({
    required this.plotReceiptId,
    required this.plotId,
    required this.plotName,
    required this.commodity,
    required this.dateYmd,
    required this.collectorName,
    required this.nettoGram,
    this.totalValueRupiah,
    this.ownerShareRupiah,
    required this.isUnverified,
    required this.isUpdated,
  });
}

/// One traceable approved expense row inside a month drill-down (`UC-23-T4`).
class ReportExpenseLine {
  final String expenseId;
  final String plotId;
  final String plotName;
  final String category;
  final String payDateYmd;
  final String? useDateYmd;
  final ExpenseGroup group;
  final int totalAmountRupiah;
  final int ownerPortionRupiah;
  final ExpensePayer paidBy;

  const ReportExpenseLine({
    required this.expenseId,
    required this.plotId,
    required this.plotName,
    required this.category,
    required this.payDateYmd,
    this.useDateYmd,
    required this.group,
    required this.totalAmountRupiah,
    required this.ownerPortionRupiah,
    required this.paidBy,
  });
}

/// One month (1..12) summary in the annual owner net income report (`UC-23-T2`, `T3`).
class MonthlyNetSummary {
  final int month; // 1..12
  final int incomeRupiah;
  final int operationalExpenseRupiah;
  final int netIncomeRupiah;
  final int investmentRupiah;
  final bool isUpdated;
  final List<ReportReceiptLine> receipts;
  final List<ReportExpenseLine> expenses;

  const MonthlyNetSummary({
    required this.month,
    required this.incomeRupiah,
    required this.operationalExpenseRupiah,
    required this.netIncomeRupiah,
    required this.investmentRupiah,
    required this.isUpdated,
    required this.receipts,
    required this.expenses,
  });
}

/// Per-plot comparison row sorted by [netPerHectareRupiah] descending (`UC-23-T5`).
class PlotAnnualComparison {
  final String plotId;
  final String plotName;
  final PlotCommodity commodity;
  final PlotStatus status;
  final int areaM2;
  final int incomeRupiah;
  final int operationalExpenseRupiah;
  final int netIncomeRupiah;
  final int netPerHectareRupiah;
  final int nettoGram;

  const PlotAnnualComparison({
    required this.plotId,
    required this.plotName,
    required this.commodity,
    required this.status,
    required this.areaM2,
    required this.incomeRupiah,
    required this.operationalExpenseRupiah,
    required this.netIncomeRupiah,
    required this.netPerHectareRupiah,
    required this.nettoGram,
  });
}

/// Full annual owner net income report (`UC-23`, single plot or all plots).
class OwnerAnnualReport {
  final int year;
  final String? plotId; // null == all plots
  final ExpenseDistributionMode distributionMode;
  final int totalIncomeRupiah;
  final int totalOperationalExpenseRupiah;
  final int totalNetIncomeRupiah;
  final int totalCashInHandRupiah;
  final int totalInvestmentRupiah;

  /// Annual difference (`cashExpenseTotal - spreadExpenseTotal`) when stock
  /// (`tanggal_pakai IS NULL`) causes the two views to differ (`UC-23-T5`).
  final int cashVsSpreadDifferenceRupiah;

  /// Separate kg totals for rubber and oil palm (`UC-23`).
  final int totalRubberNettoGram;
  final int totalOilPalmNettoGram;

  /// Excluded price-pending receipts (`nilai IS NULL`).
  final int pricePendingCount;
  final int pricePendingGram;

  /// Included in [totalIncomeRupiah], displayed beneath total for transparency.
  final int unverifiedIncomeRupiah;

  /// 12 monthly entries (months 1..12) whose sums equal annual totals (`UC-23-T2`).
  final List<MonthlyNetSummary> months;

  /// Individual plots sorted descending by net income per hectare (`UC-23-T5`).
  final List<PlotAnnualComparison> plotComparisons;

  const OwnerAnnualReport({
    required this.year,
    this.plotId,
    required this.distributionMode,
    required this.totalIncomeRupiah,
    required this.totalOperationalExpenseRupiah,
    required this.totalNetIncomeRupiah,
    required this.totalCashInHandRupiah,
    required this.totalInvestmentRupiah,
    required this.cashVsSpreadDifferenceRupiah,
    required this.totalRubberNettoGram,
    required this.totalOilPalmNettoGram,
    required this.pricePendingCount,
    required this.pricePendingGram,
    required this.unverifiedIncomeRupiah,
    required this.months,
    required this.plotComparisons,
  });
}
