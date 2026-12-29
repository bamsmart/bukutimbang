import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';

/// Weighing item snapshot used for computing bulk price-fill previews (`UC-12`).
class PendingWeighingSnapshot {
  final String itemId;
  final String qualityId;
  final String qualityName;
  final int nettoGram;
  final int? existingPricePerKg;

  const PendingWeighingSnapshot({
    required this.itemId,
    required this.qualityId,
    required this.qualityName,
    required this.nettoGram,
    this.existingPricePerKg,
  });
}

/// Summary of a receipt currently in `harga_menyusul` status (`UC-12-T2`).
class PendingPriceReceiptSummary {
  final String receiptId;
  final String rootReceiptId;
  final String number;
  final String memberId;
  final String memberName;
  final String sessionDateYmd;
  final int totalNettoGram;
  final int adjustmentRupiah;
  final String? adjustmentNote;
  final int advancePaidRupiah;
  final List<PendingWeighingSnapshot> items;

  const PendingPriceReceiptSummary({
    required this.receiptId,
    required this.rootReceiptId,
    required this.number,
    required this.memberId,
    required this.memberName,
    required this.sessionDateYmd,
    required this.totalNettoGram,
    required this.adjustmentRupiah,
    required this.advancePaidRupiah,
    required this.items,
    this.adjustmentNote,
  });

  /// Quality IDs on this receipt that still do not have a price.
  Set<String> get missingQualityIds => items
      .where((i) => i.existingPricePerKg == null)
      .map((i) => i.qualityId)
      .toSet();
}

/// Preview outcome when applying [pricePerKgByQualityId] to a pending receipt
/// (`UC-12-T1`, `T2`, K1, K2).
class PriceFillOutcome {
  final String receiptId;
  final String number;
  final String memberName;
  final bool becomesLocked;
  final int? totalValueRupiah;
  final int advancePaidRupiah;
  final int? remainingBillRupiah;
  final int overpaidRupiah;
  final Set<String> stillMissingQualityIds;

  const PriceFillOutcome({
    required this.receiptId,
    required this.number,
    required this.memberName,
    required this.becomesLocked,
    required this.totalValueRupiah,
    required this.advancePaidRupiah,
    required this.remainingBillRupiah,
    required this.overpaidRupiah,
    required this.stillMissingQualityIds,
  });

  bool get isOverpaid => overpaidRupiah > 0;
}

/// Pure R3 calculator for previewing and validating filling prices on one or
/// more `harga_menyusul` receipts (`UC-12-T1`, `T2`).
///
/// Enforces:
/// - If even ONE quality on a receipt still lacks a price, the entire receipt
///   stays `harga_menyusul` (`becomesLocked == false`, `totalValueRupiah == null`).
/// - Uses integer half-up rounding (`roundHalfUp(nettoGram * pricePerKg, 1000)`).
/// - Computes remaining bill (`total - advancePaid`) and overpaid amount when
///   `advancePaid > total` (K2).
PriceFillOutcome evaluatePriceFillForReceipt({
  required PendingPriceReceiptSummary receipt,
  required Map<String, int> pricePerKgByQualityId,
}) {
  final missing = <String>{};
  final itemValues = <int?>[];
  final itemNettos = <int>[];

  for (final item in receipt.items) {
    itemNettos.add(item.nettoGram);
    final effectivePrice =
        pricePerKgByQualityId[item.qualityId] ?? item.existingPricePerKg;
    if (effectivePrice == null) {
      missing.add(item.qualityId);
      itemValues.add(null);
    } else {
      if (effectivePrice <= 0) {
        throw ArgumentError.value(
          effectivePrice,
          'pricePerKg',
          'Harga per kg harus lebih dari 0',
        );
      }
      itemValues.add(roundHalfUp(item.nettoGram * effectivePrice, 1000));
    }
  }

  if (missing.isNotEmpty) {
    return PriceFillOutcome(
      receiptId: receipt.receiptId,
      number: receipt.number,
      memberName: receipt.memberName,
      becomesLocked: false,
      totalValueRupiah: null,
      advancePaidRupiah: receipt.advancePaidRupiah,
      remainingBillRupiah: null,
      overpaidRupiah: 0,
      stillMissingQualityIds: missing,
    );
  }

  final totals = calculateReceiptTotals(
    itemNettoGrams: itemNettos,
    itemValuesRupiah: itemValues,
    adjustmentRupiah: receipt.adjustmentRupiah,
    adjustmentNote: receipt.adjustmentNote,
  );

  final total = totals.totalRupiah!;
  final remaining = total - receipt.advancePaidRupiah;

  return PriceFillOutcome(
    receiptId: receipt.receiptId,
    number: receipt.number,
    memberName: receipt.memberName,
    becomesLocked: true,
    totalValueRupiah: total,
    advancePaidRupiah: receipt.advancePaidRupiah,
    remainingBillRupiah: remaining,
    overpaidRupiah: remaining < 0 ? -remaining : 0,
    stillMissingQualityIds: const {},
  );
}
