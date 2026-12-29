import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';

/// Input describing one plot receiving part (or all) of a receipt (`UC-16-T3`, `UC-17-T5`).
class PlotAllocationInput {
  final String plotId;
  final String tenancyId;
  final String plotName;
  final PlotCommodity commodity;
  final int ownerShareBp;
  final int nettoGram;
  final bool sameParty;
  final bool estimatedKg;
  final String? plotCode;

  const PlotAllocationInput({
    required this.plotId,
    required this.tenancyId,
    required this.plotName,
    required this.commodity,
    required this.ownerShareBp,
    required this.nettoGram,
    this.sameParty = false,
    this.estimatedKg = false,
    this.plotCode,
  });
}

/// Allocated amounts for one plot according to **R5** + **R4** (`docs/skema-data.md`).
class PlotAllocationResult {
  final String plotId;
  final String tenancyId;
  final String plotName;
  final PlotCommodity commodity;
  final int ownerShareBp;
  final int nettoGram;
  final int? brutoGram;
  final int? deductionGram;
  final int adjustmentRupiah;
  final int? valueRupiah;
  final int? ownerShareRupiah;
  final int? workerShareRupiah;
  final bool sameParty;
  final bool estimatedKg;

  const PlotAllocationResult({
    required this.plotId,
    required this.tenancyId,
    required this.plotName,
    required this.commodity,
    required this.ownerShareBp,
    required this.nettoGram,
    this.brutoGram,
    this.deductionGram,
    required this.adjustmentRupiah,
    this.valueRupiah,
    this.ownerShareRupiah,
    this.workerShareRupiah,
    this.sameParty = false,
    this.estimatedKg = false,
  });
}

/// Divides [totalAmount] proportionally across [weights] using **R5**
/// (`roundHalfUp(totalAmount * weight_i, totalWeight)`), giving the last item
/// the exact remainder so the sum always equals [totalAmount].
List<int> splitProportionalR5({
  required int totalAmount,
  required List<int> weights,
}) {
  if (weights.isEmpty) {
    throw ArgumentError('Daftar lahan tidak boleh kosong');
  }
  final totalWeight = weights.fold<int>(0, (sum, w) => sum + w);
  if (totalWeight <= 0) {
    throw ArgumentError('Total berat harus lebih dari 0');
  }
  for (final w in weights) {
    if (w <= 0) {
      throw ArgumentError.value(w, 'weights', 'Berat tiap lahan harus > 0');
    }
  }

  final results = List<int>.filled(weights.length, 0);
  var allocated = 0;
  for (var i = 0; i < weights.length; i++) {
    if (i == weights.length - 1) {
      results[i] = totalAmount - allocated;
    } else {
      final part = roundHalfUp(totalAmount * weights[i], totalWeight);
      results[i] = part;
      allocated += part;
    }
  }
  return results;
}

/// Allocates one receipt across one or more plots per **R5** and computes each
/// plot's owner/worker share per **R4** (`UC-16-T3`, `UC-17-T5`).
///
/// - When [allowUnregisteredPlotRemainder] is `false` (default for UC-16),
///   the sum of plot `nettoGram` MUST equal [totalNettoGram].
/// - When [allowUnregisteredPlotRemainder] is `true` (UC-17 "kebun lain"
///   outside the app), sum of plot `nettoGram` must be `> 0` and
///   `<= totalNettoGram`; values are prorated against [totalNettoGram].
List<PlotAllocationResult> allocateReceiptToPlots({
  required int totalNettoGram,
  required List<PlotAllocationInput> allocations,
  int? totalValueRupiah,
  int? totalBrutoGram,
  int? totalDeductionGram,
  int adjustmentRupiah = 0,
  bool allowUnregisteredPlotRemainder = false,
}) {
  if (totalNettoGram <= 0) {
    throw ArgumentError.value(
      totalNettoGram,
      'totalNettoGram',
      'Total netto harus > 0',
    );
  }
  if (allocations.isEmpty) {
    throw ArgumentError('Minimal satu lahan harus dipilih');
  }

  var sumNetto = 0;
  for (final item in allocations) {
    if (item.nettoGram <= 0) {
      throw ArgumentError('Berat tiap lahan harus lebih dari 0 gram');
    }
    sumNetto += item.nettoGram;
  }

  if (allowUnregisteredPlotRemainder) {
    if (sumNetto > totalNettoGram) {
      throw ArgumentError(
        'Jumlah kg kebun melebihi netto di nota ($sumNetto > $totalNettoGram)',
      );
    }
  } else if (sumNetto != totalNettoGram) {
    throw ArgumentError(
      'Jumlah kg tiap lahan harus sama dengan total netto '
      '($sumNetto != $totalNettoGram)',
    );
  }

  final hasOtherPlotRemainder =
      allowUnregisteredPlotRemainder && sumNetto < totalNettoGram;
  final weights = [
    for (final a in allocations) a.nettoGram,
    if (hasOtherPlotRemainder) totalNettoGram - sumNetto,
  ];

  final values = totalValueRupiah != null
      ? splitProportionalR5(totalAmount: totalValueRupiah, weights: weights)
      : null;
  final brutos = totalBrutoGram != null
      ? splitProportionalR5(totalAmount: totalBrutoGram, weights: weights)
      : null;
  final deductions = totalDeductionGram != null
      ? splitProportionalR5(totalAmount: totalDeductionGram, weights: weights)
      : null;
  final adjustments = splitProportionalR5(
    totalAmount: adjustmentRupiah,
    weights: weights,
  );

  final results = <PlotAllocationResult>[];
  for (var i = 0; i < allocations.length; i++) {
    final input = allocations[i];
    final val = values?[i];
    final share = val != null
        ? calculateShareSplit(
            valueRupiah: val,
            ownerShareBp: input.ownerShareBp,
          )
        : null;

    results.add(
      PlotAllocationResult(
        plotId: input.plotId,
        tenancyId: input.tenancyId,
        plotName: input.plotName,
        commodity: input.commodity,
        ownerShareBp: input.ownerShareBp,
        nettoGram: input.nettoGram,
        brutoGram: brutos?[i],
        deductionGram: deductions?[i],
        adjustmentRupiah: adjustments[i],
        valueRupiah: val,
        ownerShareRupiah: share?.ownerShareRupiah,
        workerShareRupiah: share?.workerShareRupiah,
        sameParty: input.sameParty,
        estimatedKg: input.estimatedKg,
      ),
    );
  }

  return results;
}

/// Computes the debt deduction cap visible to the collector when plot code(s)
/// are linked (`R6` in `docs/skema-data.md`: `total_nilai - sum(bagian_pemilik)`).
///
/// The collector sees ONLY this Rupiah cap and plot name, never the share `%`.
int computeMaxDebtDeductionForLinkedPlots({
  required int totalValueRupiah,
  required List<PlotAllocationResult> allocations,
}) {
  final totalOwnerShare = allocations.fold<int>(
    0,
    (sum, a) => sum + (a.ownerShareRupiah ?? 0),
  );
  final cap = totalValueRupiah - totalOwnerShare;
  return cap < 0 ? 0 : cap;
}
