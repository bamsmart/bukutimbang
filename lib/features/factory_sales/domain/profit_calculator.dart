import 'package:bukutimbang/core/money/money.dart';

/// Remaining stock summary for one weighing session (`sesi_timbang`).
class SessionStockSummary {
  final String sessionId;
  final String dateYmd;
  final String locationName;
  final int boughtNettoGram;
  final int boughtTotalValueRupiah;
  final int soldGram;
  final bool hasPendingPriceReceipt;

  const SessionStockSummary({
    required this.sessionId,
    required this.dateYmd,
    required this.locationName,
    required this.boughtNettoGram,
    required this.boughtTotalValueRupiah,
    required this.soldGram,
    required this.hasPendingPriceReceipt,
  });

  int get remainingGram =>
      boughtNettoGram > soldGram ? boughtNettoGram - soldGram : 0;

  int get averageBuyPricePerKg => boughtNettoGram > 0
      ? roundHalfUp(boughtTotalValueRupiah * 1000, boughtNettoGram)
      : 0;
}

/// Portion of a weighing session allocated to a factory sale (`penjualan_sesi`).
class SessionSaleAllocation {
  final String sessionId;
  final int soldGram;
  final int sessionTotalNettoGram;
  final int sessionTotalBuyValueRupiah;
  final bool hasPendingPriceReceipt;

  const SessionSaleAllocation({
    required this.sessionId,
    required this.soldGram,
    required this.sessionTotalNettoGram,
    required this.sessionTotalBuyValueRupiah,
    this.hasPendingPriceReceipt = false,
  });
}

/// Business expense attached to a factory sale (`biaya_usaha`).
class BusinessExpenseEntry {
  final String id;
  final String type;
  final int amountRupiah;
  final String dateYmd;
  final String? note;

  const BusinessExpenseEntry({
    required this.id,
    required this.type,
    required this.amountRupiah,
    required this.dateYmd,
    this.note,
  });
}

/// Profit calculation output for a factory sale (`UC-27`).
class ProfitResult {
  final int boughtGram;
  final int factoryAcceptedGram;

  /// `boughtGram - factoryAcceptedGram` (positive = shrinkage, negative = gain).
  final int shrinkageGram;
  final int salePricePerKg;
  final int saleValueRupiah;
  final int weightedBuyCostRupiah;
  final int weightedBuyPricePerKg;
  final int totalExpensesRupiah;
  final int profitRupiah;

  /// `true` if any selected session still contains a `harga_menyusul` receipt.
  final bool isProvisional;

  const ProfitResult({
    required this.boughtGram,
    required this.factoryAcceptedGram,
    required this.shrinkageGram,
    required this.salePricePerKg,
    required this.saleValueRupiah,
    required this.weightedBuyCostRupiah,
    required this.weightedBuyPricePerKg,
    required this.totalExpensesRupiah,
    required this.profitRupiah,
    required this.isProvisional,
  });

  bool get isLoss => profitRupiah < 0;
}

/// Pure integer profit calculator (`HitungLaba` for `UC-27-T2`).
///
/// Formulas (`docs/usecase/UC-27-jual-ke-pabrik.md`):
/// - `saleValue = roundHalfUp(factoryAcceptedGram * salePricePerKg, 1000)`
/// - `shrinkageGram = boughtGram - factoryAcceptedGram`
/// - `weightedBuyCost` = sum across selected sessions of proportional buy value
///   `roundHalfUp(soldGram * sessionTotalBuyValue, sessionTotalNettoGram)`
///   (equals exact weighted average buy price × kg sold)
/// - `profit = saleValue - weightedBuyCost - totalExpenses`
class HitungLaba {
  const HitungLaba();

  ProfitResult calculate({
    required int factoryAcceptedGram,
    required int salePricePerKg,
    required List<SessionSaleAllocation> allocations,
    required List<int> expensesRupiah,
  }) {
    if (factoryAcceptedGram <= 0) {
      throw ArgumentError.value(
        factoryAcceptedGram,
        'factoryAcceptedGram',
        'Accepted weight must be > 0',
      );
    }
    if (salePricePerKg <= 0) {
      throw ArgumentError.value(
        salePricePerKg,
        'salePricePerKg',
        'Sale price per kg must be > 0',
      );
    }
    if (allocations.isEmpty) {
      throw ArgumentError.value(
        allocations,
        'allocations',
        'At least one session allocation is required',
      );
    }

    var boughtGram = 0;
    var weightedBuyCost = 0;
    var isProvisional = false;

    for (final alloc in allocations) {
      if (alloc.soldGram <= 0) {
        throw ArgumentError.value(
          alloc.soldGram,
          'soldGram',
          'Allocated gram must be > 0',
        );
      }
      if (alloc.sessionTotalNettoGram <= 0) {
        throw ArgumentError.value(
          alloc.sessionTotalNettoGram,
          'sessionTotalNettoGram',
          'Session total netto gram must be > 0',
        );
      }
      boughtGram += alloc.soldGram;
      weightedBuyCost += roundHalfUp(
        alloc.soldGram * alloc.sessionTotalBuyValueRupiah,
        alloc.sessionTotalNettoGram,
      );
      if (alloc.hasPendingPriceReceipt) {
        isProvisional = true;
      }
    }

    var totalExpenses = 0;
    for (final expense in expensesRupiah) {
      if (expense < 0) {
        throw ArgumentError.value(expense, 'expensesRupiah', 'Expense < 0');
      }
      totalExpenses += expense;
    }

    final saleValue = roundHalfUp(
      factoryAcceptedGram * salePricePerKg,
      1000,
    );
    final shrinkageGram = boughtGram - factoryAcceptedGram;
    final weightedBuyPricePerKg = boughtGram > 0
        ? roundHalfUp(weightedBuyCost * 1000, boughtGram)
        : 0;
    final profit = saleValue - weightedBuyCost - totalExpenses;

    return ProfitResult(
      boughtGram: boughtGram,
      factoryAcceptedGram: factoryAcceptedGram,
      shrinkageGram: shrinkageGram,
      salePricePerKg: salePricePerKg,
      saleValueRupiah: saleValue,
      weightedBuyCostRupiah: weightedBuyCost,
      weightedBuyPricePerKg: weightedBuyPricePerKg,
      totalExpensesRupiah: totalExpenses,
      profitRupiah: profit,
      isProvisional: isProvisional,
    );
  }
}

/// Persisted factory sale together with its calculated profit breakdown.
class FactorySaleRecord {
  final String id;
  final String businessId;
  final String factoryName;
  final String dateYmd;
  final int factoryAcceptedGram;
  final int salePricePerKg;
  final int saleValueRupiah;
  final String? note;
  final List<SessionSaleAllocation> allocations;
  final List<BusinessExpenseEntry> expenses;
  final ProfitResult profit;

  const FactorySaleRecord({
    required this.id,
    required this.businessId,
    required this.factoryName,
    required this.dateYmd,
    required this.factoryAcceptedGram,
    required this.salePricePerKg,
    required this.saleValueRupiah,
    this.note,
    required this.allocations,
    required this.expenses,
    required this.profit,
  });
}

/// Input expense line when creating a new factory sale.
class NewBusinessExpenseInput {
  final String type;
  final int amountRupiah;
  final String? note;

  const NewBusinessExpenseInput({
    required this.type,
    required this.amountRupiah,
    this.note,
  });
}

/// Input session gram pick when creating a new factory sale.
class SessionSalePick {
  final String sessionId;
  final int gramToSell;

  const SessionSalePick({
    required this.sessionId,
    required this.gramToSell,
  });
}
