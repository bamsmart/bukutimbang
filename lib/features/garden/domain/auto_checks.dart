import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';

/// Named thresholds (`UC-18 Catatan pengerjaan`) so field tuning only changes
/// constants in one place.
const int kUnusualPriceOrDeductionThresholdBp = 2000; // 20%
const int kMinSamplesForMedianCheck = 3;
const int kRecentReceiptsForMedian = 5;
const int kMaxDistanceFromPlotMeters = 1000; // 1 km
const int kWeightDiffThresholdBp = 1000; // 10%
const int kRubberStorageShrinkageMinDays = 3;
const int kDefaultRemitLimitDays = 3;
const int kDefaultUnsoldHarvestPromptDays = 7;

/// Severity of an automatic finding.
/// - `needsCheck`: creates a `pemeriksaan` row (affects R13 until explained).
/// - `neutralInfo`: informational badge only (never turns status red/needsInspection).
enum AutoCheckSeverity {
  needsCheck,
  neutralInfo,
}

/// One finding produced by automatic report verification (`UC-18-T2`).
class AutoCheckFinding {
  final String type;
  final AutoCheckSeverity severity;
  final String message;

  /// True for owner-only checks such as `acuan_harga` (`UC-18-T6`, K7).
  final bool ownerOnly;

  const AutoCheckFinding({
    required this.type,
    required this.severity,
    required this.message,
    this.ownerOnly = false,
  });
}

/// Historical receipt summary used for median / duplicate / new-collector checks.
class HistoricalReceiptCheckItem {
  final String plotReceiptId;
  final String plotId;
  final String? receiptGroupId;
  final String dateYmd;
  final String collectorName;
  final int receiptTotalNettoGram;
  final int? deductionGram;
  final int? pricePerKg;
  final String? photoSha256;
  final String sourceLabel;
  final String createdAt;

  const HistoricalReceiptCheckItem({
    required this.plotReceiptId,
    required this.plotId,
    this.receiptGroupId,
    required this.dateYmd,
    required this.collectorName,
    required this.receiptTotalNettoGram,
    this.deductionGram,
    this.pricePerKg,
    this.photoSha256,
    required this.sourceLabel,
    required this.createdAt,
  });
}

/// Input bundle for [runAutomaticChecks].
class AutoCheckInput {
  final String plotReceiptId;
  final String plotId;
  final PlotCommodity commodity;
  final String sourceLabel;
  final String? receiptGroupId;
  final String dateYmd;
  final String collectorName;
  final int receiptTotalNettoGram;
  final int? brutoGram;
  final int? deductionGram;
  final int? pricePerKg;
  final int adjustmentRupiah;
  final int? totalOnReceiptRupiah;
  final String? photoPath;
  final String? photoSha256;
  final int? linkedHarvestFieldWeightGram;
  final int? daysBetweenHarvestAndSale;
  final List<int> historicalRubberShrinkageDiffsBp;
  final double? harvestLat;
  final double? harvestLng;
  final double? harvestGpsAccuracyMeters;
  final bool isMockLocation;
  final double? plotLat;
  final double? plotLng;
  final double? collectionLat;
  final double? collectionLng;

  /// Up to 5 most recent prior receipts on this plot (newest first).
  final List<HistoricalReceiptCheckItem> recentPlotReceipts;

  /// All receipts by the same worker (including other plots) for duplicate checks.
  final List<HistoricalReceiptCheckItem> workerReceiptsForDuplicateCheck;

  /// Latest owner-only price reference (`acuan_harga`), if any (K7).
  final int? ownerPriceReferencePerKg;

  const AutoCheckInput({
    required this.plotReceiptId,
    required this.plotId,
    required this.commodity,
    required this.sourceLabel,
    this.receiptGroupId,
    required this.dateYmd,
    required this.collectorName,
    required this.receiptTotalNettoGram,
    this.brutoGram,
    this.deductionGram,
    this.pricePerKg,
    this.adjustmentRupiah = 0,
    this.totalOnReceiptRupiah,
    this.photoPath,
    this.photoSha256,
    this.linkedHarvestFieldWeightGram,
    this.daysBetweenHarvestAndSale,
    this.historicalRubberShrinkageDiffsBp = const [],
    this.harvestLat,
    this.harvestLng,
    this.harvestGpsAccuracyMeters,
    this.isMockLocation = false,
    this.plotLat,
    this.plotLng,
    this.collectionLat,
    this.collectionLng,
    this.recentPlotReceipts = const [],
    this.workerReceiptsForDuplicateCheck = const [],
    this.ownerPriceReferencePerKg,
  });
}

/// Computes integer median of a sorted non-empty list using half-up rounding.
int integerMedian(List<int> values) {
  final sorted = [...values]..sort();
  final n = sorted.length;
  if (n.isOdd) return sorted[n ~/ 2];
  return roundHalfUp(sorted[n ~/ 2 - 1] + sorted[n ~/ 2], 2);
}

/// Returns true if [value] deviates from [baseline] by strictly more than
/// [thresholdBp] basis points (`> 20%` when `thresholdBp = 2000`).
bool exceedsDeviationBp({
  required int value,
  required int baseline,
  required int thresholdBp,
}) {
  if (baseline <= 0) return false;
  final diff = (value - baseline).abs();
  return diff * 10000 > baseline * thresholdBp;
}

/// Runs all UC-18 automatic verification checks (`UC-18-T2`, K4, K5, K7, K8).
///
/// Messages are always phrased as polite questions — NEVER accusations.
List<AutoCheckFinding> runAutomaticChecks(AutoCheckInput input) {
  final findings = <AutoCheckFinding>[];
  final isFromCollector = input.sourceLabel == 'dari_pengepul';

  // 1. Missing receipt photo (external receipts only)
  if (!isFromCollector &&
      (input.photoPath == null || input.photoPath!.trim().isEmpty)) {
    findings.add(
      const AutoCheckFinding(
        type: 'tanpa_foto_nota',
        severity: AutoCheckSeverity.needsCheck,
        message: 'Apakah foto nota belum tersedia untuk penjualan ini?',
      ),
    );
  }

  // 2. Calculation mismatch (using receipt total netto + adjustment)
  if (input.pricePerKg != null && input.totalOnReceiptRupiah != null) {
    final calc = calculateExternalSale(
      receiptTotalNettoGram: input.receiptTotalNettoGram,
      pricePerKg: input.pricePerKg,
      adjustmentRupiah: input.adjustmentRupiah,
      totalOnReceiptRupiah: input.totalOnReceiptRupiah,
    );
    if (calc.isCalculationMismatch) {
      findings.add(
        const AutoCheckFinding(
          type: 'hitungan_tidak_cocok',
          severity: AutoCheckSeverity.needsCheck,
          message: 'Total di nota berbeda dari hasil perkalian. Apakah ada ongkos atau potongan tambahan?',
        ),
      );
    }
  }

  // 3. Field weight vs receipt bruto > 10% (with rubber storage shrinkage rule)
  if (input.linkedHarvestFieldWeightGram != null &&
      input.linkedHarvestFieldWeightGram! > 0 &&
      input.brutoGram != null &&
      input.brutoGram! > 0) {
    final fieldW = input.linkedHarvestFieldWeightGram!;
    final bruto = input.brutoGram!;
    final diffBp = roundHalfUp((fieldW - bruto).abs() * 10000, fieldW);

    final isStoredRubber = input.commodity == PlotCommodity.rubber &&
        (input.daysBetweenHarvestAndSale ?? 0) > kRubberStorageShrinkageMinDays;

    if (isStoredRubber) {
      if (input.historicalRubberShrinkageDiffsBp.length <
          kMinSamplesForMedianCheck) {
        if (diffBp > kWeightDiffThresholdBp) {
          findings.add(
            const AutoCheckFinding(
              type: 'susut_simpan',
              severity: AutoCheckSeverity.neutralInfo,
              message: 'Getah menyusut saat disimpan',
            ),
          );
        }
      } else {
        final usualShrinkageBp =
            integerMedian(input.historicalRubberShrinkageDiffsBp);
        if ((diffBp - usualShrinkageBp).abs() > kWeightDiffThresholdBp) {
          findings.add(
            const AutoCheckFinding(
              type: 'selisih_berat',
              severity: AutoCheckSeverity.needsCheck,
              message: 'Selisih berat kebun dan timbangan lebih besar dari biasanya. Apakah getah sempat disimpan lebih lama?',
            ),
          );
        }
      }
    } else if (diffBp > kWeightDiffThresholdBp) {
      findings.add(
        const AutoCheckFinding(
          type: 'selisih_berat',
          severity: AutoCheckSeverity.needsCheck,
          message: 'Berat di kebun dan bruto di nota berbeda lebih dari 10%. Apakah ada sebagian yang belum ikut dijual?',
        ),
      );
    }
  }

  // 4. Unusual deduction (>20% off median of last 5 receipts; skip if <3)
  final recentDeductions = input.recentPlotReceipts
      .take(kRecentReceiptsForMedian)
      .map((r) => r.deductionGram)
      .whereType<int>()
      .where((v) => v > 0)
      .toList();
  if (input.deductionGram != null &&
      recentDeductions.length >= kMinSamplesForMedianCheck) {
    final medDed = integerMedian(recentDeductions);
    if (exceedsDeviationBp(
      value: input.deductionGram!,
      baseline: medDed,
      thresholdBp: kUnusualPriceOrDeductionThresholdBp,
    )) {
      findings.add(
        const AutoCheckFinding(
          type: 'potongan_janggal',
          severity: AutoCheckSeverity.needsCheck,
          message: 'Potongan kali ini berbeda cukup jauh dari biasanya. Apakah kondisi hasil sedang basah?',
        ),
      );
    }
  }

  // 5. Unusual price (>20% off median of last 5 receipts; skip if <3)
  final recentPrices = input.recentPlotReceipts
      .take(kRecentReceiptsForMedian)
      .map((r) => r.pricePerKg)
      .whereType<int>()
      .where((v) => v > 0)
      .toList();
  if (input.pricePerKg != null &&
      recentPrices.length >= kMinSamplesForMedianCheck) {
    final medPrice = integerMedian(recentPrices);
    if (exceedsDeviationBp(
      value: input.pricePerKg!,
      baseline: medPrice,
      thresholdBp: kUnusualPriceOrDeductionThresholdBp,
    )) {
      findings.add(
        const AutoCheckFinding(
          type: 'harga_janggal',
          severity: AutoCheckSeverity.needsCheck,
          message: 'Harga per kg berbeda cukup jauh dari 5 nota terakhir. Apakah harga pasar sedang turun?',
        ),
      );
    }
  }

  // 6. Owner-only price reference (`acuan_harga`, K7)
  if (input.pricePerKg != null &&
      input.ownerPriceReferencePerKg != null &&
      input.ownerPriceReferencePerKg! > 0) {
    if (exceedsDeviationBp(
      value: input.pricePerKg!,
      baseline: input.ownerPriceReferencePerKg!,
      thresholdBp: kUnusualPriceOrDeductionThresholdBp,
    )) {
      findings.add(
        const AutoCheckFinding(
          type: 'harga_berbeda_acuan',
          severity: AutoCheckSeverity.needsCheck,
          message: 'Harga nota berbeda cukup jauh dari acuan harga pasar. Apakah ada potongan mutu?',
          ownerOnly: true,
        ),
      );
    }
  }

  // 7. Duplicate receipt check (same date + receiptTotalNettoGram + pricePerKg,
  //    excluding rows with the same `kelompok_nota_id` — K4, K5, UC-18-T2).
  final duplicateMatches = input.workerReceiptsForDuplicateCheck.where((other) {
    if (other.plotReceiptId == input.plotReceiptId) return false;
    if (input.receiptGroupId != null &&
        other.receiptGroupId == input.receiptGroupId) {
      return false;
    }
    return other.dateYmd == input.dateYmd &&
        other.receiptTotalNettoGram == input.receiptTotalNettoGram &&
        other.pricePerKg == input.pricePerKg;
  }).toList();
  if (duplicateMatches.isNotEmpty) {
    final crossPlot = duplicateMatches.any((m) => m.plotId != input.plotId);
    findings.add(
      AutoCheckFinding(
        type: crossPlot ? 'nota_ganda_antar_kebun' : 'nota_ganda',
        severity: AutoCheckSeverity.needsCheck,
        message: crossPlot
            ? 'Nota ini mungkin sudah dipakai di catatan lain'
            : 'Apakah nota ini sama dengan catatan lain pada tanggal yang sama?',
      ),
    );
  }

  // 8. Duplicate photo SHA-256 across distinct receipts (K8)
  if (input.photoSha256 != null && input.photoSha256!.trim().isNotEmpty) {
    final photoDup = input.workerReceiptsForDuplicateCheck.any((other) {
      if (other.plotReceiptId == input.plotReceiptId) return false;
      if (input.receiptGroupId != null &&
          other.receiptGroupId == input.receiptGroupId) {
        return false;
      }
      return other.photoSha256 == input.photoSha256;
    });
    if (photoDup) {
      findings.add(
        const AutoCheckFinding(
          type: 'foto_ganda',
          severity: AutoCheckSeverity.needsCheck,
          message: 'File foto nota ini sama dengan laporan lain. Apakah foto yang dipilih sudah tepat?',
        ),
      );
    }
  }

  // 9. Distance from plot or collection point (> 1 km after subtracting GPS accuracy)
  if (input.harvestLat != null && input.harvestLng != null) {
    final targets = <(double, double)>[
      if (input.plotLat != null && input.plotLng != null)
        (input.plotLat!, input.plotLng!),
      if (input.collectionLat != null && input.collectionLng != null)
        (input.collectionLat!, input.collectionLng!),
    ];
    if (targets.isNotEmpty) {
      double minDist = double.infinity;
      for (final (lat, lng) in targets) {
        final d = haversineMeters(
          lat1: input.harvestLat!,
          lng1: input.harvestLng!,
          lat2: lat,
          lng2: lng,
        );
        if (d < minDist) minDist = d;
      }
      final adjustedDist =
          minDist - (input.harvestGpsAccuracyMeters ?? 0.0).clamp(0.0, minDist);
      if (adjustedDist > kMaxDistanceFromPlotMeters) {
        findings.add(
          const AutoCheckFinding(
            type: 'jauh_dari_kebun',
            severity: AutoCheckSeverity.needsCheck,
            message: 'Lokasi foto berjarak lebih dari 1 km dari kebun atau titik kumpul. Apakah foto diambil di tempat lain?',
          ),
        );
      }
    }
  }

  // 10. Mock location
  if (input.isMockLocation) {
    findings.add(
      const AutoCheckFinding(
        type: 'lokasi_tiruan',
        severity: AutoCheckSeverity.needsCheck,
        message: 'HP melaporkan lokasi tiruan aktif saat foto diambil. Apakah ada aplikasi lokasi yang sedang berjalan?',
      ),
    );
  }

  // 11. First receipt from a new collector -> neutral badge (NO red flag!)
  final cleanCol = input.collectorName.trim().toLowerCase();
  if (cleanCol.isNotEmpty && input.recentPlotReceipts.isNotEmpty) {
    final seenBefore = input.recentPlotReceipts.any(
      (r) => r.collectorName.trim().toLowerCase() == cleanCol,
    );
    if (!seenBefore) {
      findings.add(
        const AutoCheckFinding(
          type: 'pengepul_baru',
          severity: AutoCheckSeverity.neutralInfo,
          message: 'Pengepul baru',
        ),
      );
    }
  }

  return findings;
}

/// Resolves which `nota_lahan` wins when two rows on the SAME plot represent
/// the same sale (`UC-18-T8`, K10):
/// 1. `dari_pengepul` always wins over `dicatat_sendiri`.
/// 2. Otherwise the earliest `dibuat_pada` wins.
({String winnerId, String duplicateId}) resolveSamePlotDuplicateWinner(
  HistoricalReceiptCheckItem a,
  HistoricalReceiptCheckItem b,
) {
  final aFromCol = a.sourceLabel == 'dari_pengepul';
  final bFromCol = b.sourceLabel == 'dari_pengepul';
  if (aFromCol && !bFromCol) {
    return (winnerId: a.plotReceiptId, duplicateId: b.plotReceiptId);
  }
  if (bFromCol && !aFromCol) {
    return (winnerId: b.plotReceiptId, duplicateId: a.plotReceiptId);
  }
  if (a.createdAt.compareTo(b.createdAt) <= 0) {
    return (winnerId: a.plotReceiptId, duplicateId: b.plotReceiptId);
  }
  return (winnerId: b.plotReceiptId, duplicateId: a.plotReceiptId);
}
