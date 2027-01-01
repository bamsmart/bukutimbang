import 'dart:math' as math;
import 'dart:typed_data';

import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:crypto/crypto.dart';

/// Enum matching `panen.keadaan` in `docs/skema-data.md`.
enum HarvestState {
  diKebun('di_kebun'),
  ditahan('ditahan'),
  terjual('terjual'),
  hilang('hilang');

  final String dbValue;
  const HarvestState(this.dbValue);

  static HarvestState fromDbValue(String raw) {
    return HarvestState.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => HarvestState.diKebun,
    );
  }
}

/// Enum matching `nota_luar.foto_asal` in `docs/skema-data.md`.
enum ReceiptPhotoSource {
  camera('kamera'),
  gallery('galeri');

  final String dbValue;
  const ReceiptPhotoSource(this.dbValue);

  static ReceiptPhotoSource? fromDbValue(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final e in ReceiptPhotoSource.values) {
      if (e.dbValue == raw) return e;
    }
    return null;
  }
}

/// Enum matching `nota_luar.alasan_mutu` and `nota_lahan.alasan_mutu`.
enum QualityPenaltyReason {
  wet('basah'),
  contaminated('tercampur'),

  /// Unripe oil palm bunches returned or paid less.
  unripe('mentah'),
  other('lainnya');

  final String dbValue;
  const QualityPenaltyReason(this.dbValue);

  static QualityPenaltyReason? fromDbValue(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final e in QualityPenaltyReason.values) {
      if (e.dbValue == raw) return e;
    }
    return null;
  }
}

/// Strategy used when suggesting mixed-plot kg allocation (`UC-17-T8`).
enum MixedPlotSuggestionBasis {
  fieldWeight,
  unitCount,
  plotArea,
}

/// A recorded harvest (`panen` table).
class HarvestRecord {
  final String id;
  final String plotId;
  final String tenancyId;
  final String timeIso;
  final String? photoPath;
  final int? fieldWeightGram;

  /// Optional photo of the garden scale display together with the harvest.
  final String? scalePhotoPath;
  final int? unitCount;
  final double? lat;
  final double? lng;
  final bool isMockLocation;
  final HarvestState state;
  final String? lateReason;
  final String? note;
  final String createdAt;
  final bool isUnsynced;

  const HarvestRecord({
    required this.id,
    required this.plotId,
    required this.tenancyId,
    required this.timeIso,
    this.photoPath,
    this.fieldWeightGram,
    this.scalePhotoPath,
    this.unitCount,
    this.lat,
    this.lng,
    this.isMockLocation = false,
    required this.state,
    this.lateReason,
    this.note,
    required this.createdAt,
    this.isUnsynced = false,
  });

  bool get isWithoutPhoto => photoPath == null || photoPath!.trim().isEmpty;

  /// The owner sees whether the claimed garden weight has a scale photo.
  bool get isWeightWithoutScalePhoto =>
      fieldWeightGram != null &&
      (scalePhotoPath == null || scalePhotoPath!.trim().isEmpty);

  bool get isLocationUnavailable => lat == null || lng == null;

  /// True when harvest date (`waktu`) is earlier than the recording date
  /// (`dibuat_pada`) — displayed as "dicatat belakangan" (`UC-17`).
  bool get isRecordedLate {
    if (timeIso.length < 10 || createdAt.length < 10) return false;
    return localDayOf(timeIso) != localDayOf(createdAt);
  }
}

/// Remaining unsold weight summary for a harvest (`UC-17-T4`, K3).
class HarvestRemainingSummary {
  final HarvestRecord harvest;
  final int soldGram;

  const HarvestRemainingSummary({
    required this.harvest,
    required this.soldGram,
  });

  /// Remaining grams based on `berat_kebun_gram` (0 if unknown or fully sold).
  int get remainingGram {
    final total = harvest.fieldWeightGram;
    if (total == null) return 0;
    final rem = total - soldGram;
    return rem > 0 ? rem : 0;
  }

  bool get hasUnsoldBalance {
    if (harvest.state == HarvestState.terjual ||
        harvest.state == HarvestState.hilang) {
      return false;
    }
    if (harvest.fieldWeightGram == null) {
      return soldGram == 0;
    }
    return remainingGram > 0;
  }

  /// True if unsold for strictly more than 7 days (`UC-17` rule).
  bool needsSevenDayPrompt(DateTime nowUtc) {
    if (harvest.state != HarvestState.diKebun) return false;
    if (!hasUnsoldBalance) return false;
    final harvestedAt = DateTime.tryParse(harvest.timeIso)?.toUtc();
    if (harvestedAt == null) return false;
    return nowUtc.difference(harvestedAt).inDays > 7;
  }
}

/// Result of recalculating an external sale receipt (`UC-17-T3`, K2, K7).
class ExternalSaleCalculation {
  final int receiptTotalNettoGram;
  final int? pricePerKg;
  final int adjustmentRupiah;
  final int? totalOnReceiptRupiah;
  final int? expectedTotalRupiah;
  final bool isPricePending;
  final bool isCalculationMismatch;
  final int differenceRupiah;

  const ExternalSaleCalculation({
    required this.receiptTotalNettoGram,
    required this.pricePerKg,
    required this.adjustmentRupiah,
    required this.totalOnReceiptRupiah,
    required this.expectedTotalRupiah,
    required this.isPricePending,
    required this.isCalculationMismatch,
    required this.differenceRupiah,
  });

  /// Effective total value of the whole receipt used for R5/R4 allocation:
  /// prefers `totalOnReceiptRupiah` when provided, otherwise `expectedTotalRupiah`.
  int? get effectiveReceiptValueRupiah =>
      totalOnReceiptRupiah ?? expectedTotalRupiah;
}

/// Pure recalculation for external collector sales (`UC-17-T3`, K2, K7).
///
/// Uses `netto_nota_gram` and `total_di_nota` (NOT a single plot's share),
/// factoring in `penyesuaian` (e.g. `-19000` transport cost or `+bonus`) so
/// valid transport deductions are NOT falsely flagged as calculation errors.
ExternalSaleCalculation calculateExternalSale({
  required int receiptTotalNettoGram,
  required int? pricePerKg,
  int adjustmentRupiah = 0,
  int? totalOnReceiptRupiah,
}) {
  if (receiptTotalNettoGram <= 0) {
    throw ArgumentError.value(
      receiptTotalNettoGram,
      'receiptTotalNettoGram',
      'Netto must be positive',
    );
  }
  if (pricePerKg == null) {
    return ExternalSaleCalculation(
      receiptTotalNettoGram: receiptTotalNettoGram,
      pricePerKg: null,
      adjustmentRupiah: adjustmentRupiah,
      totalOnReceiptRupiah: totalOnReceiptRupiah,
      expectedTotalRupiah: null,
      isPricePending: true,
      isCalculationMismatch: false,
      differenceRupiah: 0,
    );
  }
  if (pricePerKg < 0) {
    throw ArgumentError.value(pricePerKg, 'pricePerKg', 'Cannot be negative');
  }

  final baseValue = roundHalfUp(receiptTotalNettoGram * pricePerKg, 1000);
  final expected = baseValue + adjustmentRupiah;
  final mismatch =
      totalOnReceiptRupiah != null && totalOnReceiptRupiah != expected;
  final diff =
      totalOnReceiptRupiah != null ? totalOnReceiptRupiah - expected : 0;

  return ExternalSaleCalculation(
    receiptTotalNettoGram: receiptTotalNettoGram,
    pricePerKg: pricePerKg,
    adjustmentRupiah: adjustmentRupiah,
    totalOnReceiptRupiah: totalOnReceiptRupiah,
    expectedTotalRupiah: expected,
    isPricePending: false,
    isCalculationMismatch: mismatch,
    differenceRupiah: diff,
  );
}

/// Validation result for harvest recording (`UC-17-T2`, `UC-17-T8`, `UC-17-T9`).
class HarvestValidationResult {
  final String? errorCode;

  const HarvestValidationResult({this.errorCode});

  bool get isValid => errorCode == null;
}

/// Validates harvest inputs according to UC-17 rules:
/// - No photo requires `lateReason` (K8 / UC-17-T8).
/// - Lost harvest (`hilang`) requires `photoPath` OR `note` (UC-17-T9).
HarvestValidationResult validateHarvestInput({
  required String? photoPath,
  required HarvestState state,
  String? lateReason,
  String? note,
  int? fieldWeightGram,
  int? unitCount,
}) {
  if (fieldWeightGram != null && fieldWeightGram < 0) {
    return const HarvestValidationResult(errorCode: 'negative_weight');
  }
  if (unitCount != null && unitCount < 0) {
    return const HarvestValidationResult(errorCode: 'negative_units');
  }
  final hasPhoto = photoPath != null && photoPath.trim().isNotEmpty;
  final hasReason = lateReason != null && lateReason.trim().isNotEmpty;
  final hasNote = note != null && note.trim().isNotEmpty;

  if (state == HarvestState.hilang) {
    if (!hasPhoto && !hasNote) {
      return const HarvestValidationResult(errorCode: 'lost_requires_evidence');
    }
    return const HarvestValidationResult();
  }

  if (!hasPhoto && !hasReason) {
    return const HarvestValidationResult(errorCode: 'no_photo_requires_reason');
  }

  return const HarvestValidationResult();
}

/// Input per plot for suggesting mixed-plot kg allocation (`UC-17-T8`).
class MixedPlotSuggestionInput {
  final String plotId;
  final int? fieldWeightGram;
  final int? unitCount;
  final int areaM2;

  const MixedPlotSuggestionInput({
    required this.plotId,
    this.fieldWeightGram,
    this.unitCount,
    required this.areaM2,
  });
}

/// Result of suggesting kg split across mixed plots (`UC-17-T8`).
class MixedPlotSuggestionResult {
  final MixedPlotSuggestionBasis basis;
  final Map<String, int> gramsByPlotId;
  final bool isEstimatedKg;

  const MixedPlotSuggestionResult({
    required this.basis,
    required this.gramsByPlotId,
    this.isEstimatedKg = true,
  });
}

/// Suggests kg per plot when mixed harvests were combined before weighing
/// (`UC-17-T8`).
///
/// Priority order per spec:
/// 1. Field weights (`berat_kebun_gram`) if every plot has > 0
/// 2. Unit counts (`jumlah_satuan`, keping/tandan) if every plot has > 0
/// 3. Plot area (`luas_m2`)
///
/// Always uses R5 (`splitProportionalR5`) so the sum equals [totalNettoGram]
/// exactly and marks the allocation as `kg_perkiraan = 1`.
MixedPlotSuggestionResult suggestMixedPlotGrams({
  required int totalNettoGram,
  required List<MixedPlotSuggestionInput> plots,
}) {
  if (totalNettoGram <= 0 || plots.isEmpty) {
    throw ArgumentError('totalNettoGram and plots must be positive/non-empty');
  }

  final allHaveWeight = plots.every(
    (p) => p.fieldWeightGram != null && p.fieldWeightGram! > 0,
  );
  if (allHaveWeight) {
    final weights = plots.map((p) => p.fieldWeightGram!).toList();
    final split = splitProportionalR5(totalAmount: totalNettoGram, weights: weights);
    return MixedPlotSuggestionResult(
      basis: MixedPlotSuggestionBasis.fieldWeight,
      gramsByPlotId: {
        for (var i = 0; i < plots.length; i++) plots[i].plotId: split[i],
      },
    );
  }

  final allHaveUnits = plots.every(
    (p) => p.unitCount != null && p.unitCount! > 0,
  );
  if (allHaveUnits) {
    final weights = plots.map((p) => p.unitCount!).toList();
    final split = splitProportionalR5(totalAmount: totalNettoGram, weights: weights);
    return MixedPlotSuggestionResult(
      basis: MixedPlotSuggestionBasis.unitCount,
      gramsByPlotId: {
        for (var i = 0; i < plots.length; i++) plots[i].plotId: split[i],
      },
    );
  }

  final areas = plots.map((p) => p.areaM2 > 0 ? p.areaM2 : 1).toList();
  final split = splitProportionalR5(totalAmount: totalNettoGram, weights: areas);
  return MixedPlotSuggestionResult(
    basis: MixedPlotSuggestionBasis.plotArea,
    gramsByPlotId: {
      for (var i = 0; i < plots.length; i++) plots[i].plotId: split[i],
    },
  );
}

/// Computes remaining gram per harvest from M:N `panen_nota` links (`UC-17-T4`).
/// Supports both 1 harvest -> many sales (K3) and many harvests -> 1 sale.
List<HarvestRemainingSummary> computeHarvestRemainingSummaries({
  required List<HarvestRecord> harvests,
  required List<({String harvestId, int gram})> links,
}) {
  final soldByHarvest = <String, int>{};
  for (final link in links) {
    soldByHarvest[link.harvestId] =
        (soldByHarvest[link.harvestId] ?? 0) + link.gram;
  }
  return harvests
      .map(
        (h) => HarvestRemainingSummary(
          harvest: h,
          soldGram: soldByHarvest[h.id] ?? 0,
        ),
      )
      .toList(growable: false);
}

/// Computes SHA-256 hex digest of photo bytes for `nota_luar.foto_sha256`.
String computePhotoSha256Hex(Uint8List bytes) {
  return sha256.convert(bytes).toString();
}

/// Haversine distance in meters between two WGS-84 coordinates.
double haversineMeters({
  required double lat1,
  required double lng1,
  required double lat2,
  required double lng2,
}) {
  const earthRadiusMeters = 6371000.0;
  final dLat = _degToRad(lat2 - lat1);
  final dLng = _degToRad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_degToRad(lat1)) *
          math.cos(_degToRad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusMeters * c;
}

double _degToRad(double deg) => deg * (math.pi / 180.0);

/// Returns the ID of the nearest plot to `(currentLat, currentLng)` for UI
/// suggestion (`UC-17`). Returns `null` if no plot has coordinates.
String? suggestNearestPlotId({
  required double? currentLat,
  required double? currentLng,
  required List<Plot> plots,
}) {
  if (currentLat == null || currentLng == null) return null;
  String? bestId;
  double? bestDist;
  for (final plot in plots) {
    final candidates = <(double, double)>[
      if (plot.lat != null && plot.lng != null) (plot.lat!, plot.lng!),
      if (plot.collectionLat != null && plot.collectionLng != null)
        (plot.collectionLat!, plot.collectionLng!),
    ];
    for (final (lat, lng) in candidates) {
      final d = haversineMeters(
        lat1: currentLat,
        lng1: currentLng,
        lat2: lat,
        lng2: lng,
      );
      if (bestDist == null || d < bestDist) {
        bestDist = d;
        bestId = plot.id;
      }
    }
  }
  return bestId;
}

/// Input for one plot slice of an external sale (`UC-17-T5`).
class ExternalSalePlotSlice {
  final String plotId;
  final String tenancyId;
  final String plotName;
  final PlotCommodity commodity;
  final int ownerShareBp;
  final int nettoGram;
  final bool isEstimatedKg;

  const ExternalSalePlotSlice({
    required this.plotId,
    required this.tenancyId,
    required this.plotName,
    required this.commodity,
    required this.ownerShareBp,
    required this.nettoGram,
    this.isEstimatedKg = false,
  });
}

/// Input linking a harvest to a sale (`panen_nota`).
class HarvestSaleLinkInput {
  final String plotId;
  final String harvestId;
  final int gram;

  const HarvestSaleLinkInput({
    required this.plotId,
    required this.harvestId,
    required this.gram,
  });
}

/// Result of recording an external sale across 1 or more plots.
class RecordedExternalSaleResult {
  final ExternalSaleCalculation calculation;
  final String? receiptGroupId;
  final List<String> externalReceiptIds;
  final List<String> plotReceiptIds;
  final List<PlotAllocationResult> allocations;
  final bool hasUnregisteredOtherPlot;

  const RecordedExternalSaleResult({
    required this.calculation,
    required this.receiptGroupId,
    required this.externalReceiptIds,
    required this.plotReceiptIds,
    required this.allocations,
    required this.hasUnregisteredOtherPlot,
  });
}

/// Summary row shown in Worker History (`UC-17-T6`).
class WorkerSaleHistoryItem {
  final String plotReceiptId;
  final String plotId;
  final String plotName;
  final String tenancyId;
  final String dateYmd;
  final String collectorName;
  final int nettoGram;
  final int? pricePerKg;
  final int adjustmentRupiah;
  final String? adjustmentNote;
  final int? valueRupiah;
  final int? ownerShareRupiah;
  final int? workerShareRupiah;
  final String sourceLabel;
  final bool isEstimatedKg;
  final bool isCalculationMismatch;
  final bool isUnsynced;
  final bool isCancelled;
  final bool isRejectedByWorker;
  final QualityPenaltyReason? qualityReason;
  final ReceiptPhotoSource? photoSource;
  final bool hasOtherPlotInReceipt;
  final String? photoPath;
  final String? externalReceiptId;

  /// Recorded by the plot owner and not yet agreed to by the worker.
  final bool needsWorkerApproval;

  const WorkerSaleHistoryItem({
    required this.plotReceiptId,
    required this.plotId,
    required this.plotName,
    required this.tenancyId,
    required this.dateYmd,
    required this.collectorName,
    required this.nettoGram,
    this.pricePerKg,
    this.adjustmentRupiah = 0,
    this.adjustmentNote,
    this.valueRupiah,
    this.ownerShareRupiah,
    this.workerShareRupiah,
    required this.sourceLabel,
    this.isEstimatedKg = false,
    this.isCalculationMismatch = false,
    this.isUnsynced = false,
    this.isCancelled = false,
    this.isRejectedByWorker = false,
    this.qualityReason,
    this.photoSource,
    this.hasOtherPlotInReceipt = false,
    this.photoPath,
    this.externalReceiptId,
    this.needsWorkerApproval = false,
  });

  bool get isPricePending => pricePerKg == null && valueRupiah == null;
  bool get isBrondolan =>
      (adjustmentNote ?? '').toLowerCase().contains('brondolan');
}

/// Upcoming task shown on Worker Home (`UC-17-T1`).
class WorkerUpcomingTask {
  final String id;
  final String plotId;
  final String plotName;
  final String taskName;
  final String nextDateYmd;

  const WorkerUpcomingTask({
    required this.id,
    required this.plotId,
    required this.plotName,
    required this.taskName,
    required this.nextDateYmd,
  });
}

/// Complete history payload for `WorkerHistoryScreen`.
class WorkerHistoryData {
  final List<HarvestRemainingSummary> harvests;
  final List<WorkerSaleHistoryItem> sales;

  const WorkerHistoryData({
    required this.harvests,
    required this.sales,
  });
}
