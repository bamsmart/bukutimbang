import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/garden/domain/auto_checks.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';

/// Default fallback fair yield per hectare per month (`docs/skema-data.md` R11).
const int kRubberFallbackGramPerHa = 165000;
const int kOilPalmFallbackGramPerHa = 1250000;

/// Source of R11 fair yield (`patokan_hasil.asal`).
enum FairYieldSource {
  ownerOverride('diisi_pemilik'),
  lastYear('tahun_lalu'),
  threeMonths('tiga_bulan'),
  initialBenchmark('awal');

  final String dbValue;
  const FairYieldSource(this.dbValue);

  static FairYieldSource fromDbValue(String raw) {
    return FairYieldSource.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => FairYieldSource.initialBenchmark,
    );
  }
}

/// R12 + R15 achievement status (`UC-19`).
enum AchievementStatus {
  tooHigh('terlalu_tinggi'),
  onTrack('sesuai'),
  needsAsking('perlu_ditanya'),
  farBelow('jauh_di_bawah'),
  waitingSale('menunggu_dijual');

  final String dbValue;
  const AchievementStatus(this.dbValue);
}

/// Low-yield reason choices (`UC-19-T5`).
enum LowYieldReason {
  rain('hujan'),
  leafFall('gugur_daun'),
  disease('sakit'),
  pest('hama'),
  damage('rusak'),
  fertilizing('pemupukan'),
  replanting('peremajaan'),
  other('lainnya');

  final String dbValue;
  const LowYieldReason(this.dbValue);

  /// Reasons `sakit`, `hama`, and `rusak` require a photo captured via app camera (`UC-19`).
  bool get requiresCameraPhoto =>
      this == LowYieldReason.disease ||
      this == LowYieldReason.pest ||
      this == LowYieldReason.damage;

  static LowYieldReason fromDbValue(String raw) {
    return LowYieldReason.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => LowYieldReason.other,
    );
  }
}

/// Validates low-yield reason submission (`UC-19-T5`).
/// Throws [ArgumentError] if `sakit`/`hama`/`rusak` lacks a camera photo.
void validateLowYieldReason({
  required LowYieldReason reason,
  required String? cameraPhotoPath,
  required bool isFromAppCamera,
}) {
  if (reason.requiresCameraPhoto) {
    if (cameraPhotoPath == null ||
        cameraPhotoPath.trim().isEmpty ||
        !isFromAppCamera) {
      throw ArgumentError(
        'Alasan ${reason.dbValue} wajib disertai foto dari kamera aplikasi',
      );
    }
  }
}

/// One historical month used for R11 points 3 & 4.
class HistoricalYieldMonth {
  final String monthYm; // YYYY-MM
  final int actualGram;
  final int? achievementPercent;
  final bool lowYieldReasonAccepted;
  final int activeDays;
  final int totalDaysInMonth;

  const HistoricalYieldMonth({
    required this.monthYm,
    required this.actualGram,
    required this.achievementPercent,
    this.lowYieldReasonAccepted = false,
    required this.activeDays,
    required this.totalDaysInMonth,
  });

  /// R11 rules for eligibility in points 3 & 4:
  /// - Active days must be at least half of the month (`activeDays * 2 >= totalDaysInMonth`).
  /// - Red months (`< 65%`) are excluded UNLESS owner accepted the low-yield reason.
  bool get isUsableForBenchmark {
    if (totalDaysInMonth <= 0 || activeDays * 2 < totalDaysInMonth) {
      return false;
    }
    final isRed = achievementPercent != null && achievementPercent! < 65;
    if (isRed && !lowYieldReasonAccepted) return false;
    return actualGram > 0;
  }
}

/// Result of R11 fair yield calculation (`UC-19-T1`, `T6`).
class FairYieldResult {
  final int fullMonthGram;
  final int proratedGram;
  final FairYieldSource source;
  final int benchmarkPerHaGram;
  final int activeDays;
  final int totalDaysInMonth;

  const FairYieldResult({
    required this.fullMonthGram,
    required this.proratedGram,
    required this.source,
    required this.benchmarkPerHaGram,
    required this.activeDays,
    required this.totalDaysInMonth,
  });
}

/// Returns total calendar days in [year]-[month] (1..12).
int daysInCalendarMonth(int year, int month) {
  final firstNext =
      month == 12 ? DateTime.utc(year + 1, 1, 1) : DateTime.utc(year, month + 1, 1);
  return firstNext.subtract(const Duration(days: 1)).day;
}

/// Counts active days in `[year, month]` where:
/// - Day is on or before [asOfDateUtc] (for current month proration, e.g. K2 day 10 -> 10 days).
/// - Plot is active (not before `restingUntilYmd`).
/// - At least one tenancy interval `(startYmd, endYmd?)` covers that day (e.g. K5 start day 20 of 30 -> 11 days).
int countActiveDaysInMonth({
  required int year,
  required int month,
  required DateTime asOfDateUtc,
  required List<({String startYmd, String? endYmd})> tenancyIntervals,
  String? restingStartYmd,
  String? restingUntilYmd,
}) {
  final totalDays = daysInCalendarMonth(year, month);
  final asOfDay = DateTime.utc(asOfDateUtc.year, asOfDateUtc.month, asOfDateUtc.day);
  final restStart = restingStartYmd == null
      ? null
      : DateTime.parse('${restingStartYmd.substring(0, 10)}T00:00:00Z');
  final restUntil = restingUntilYmd == null
      ? null
      : DateTime.parse('${restingUntilYmd.substring(0, 10)}T00:00:00Z');

  final parsedIntervals = tenancyIntervals.map((it) {
    final start = DateTime.parse('${it.startYmd.substring(0, 10)}T00:00:00Z');
    final end = it.endYmd == null
        ? null
        : DateTime.parse('${it.endYmd!.substring(0, 10)}T00:00:00Z');
    return (start: start, end: end);
  }).toList();

  var active = 0;
  for (var day = 1; day <= totalDays; day++) {
    final current = DateTime.utc(year, month, day);
    if (current.isAfter(asOfDay)) break;

    if (restStart != null &&
        restUntil != null &&
        !current.isBefore(restStart) &&
        !current.isAfter(restUntil)) {
      continue;
    }

    final covered = parsedIntervals.any((it) {
      final afterStart = !current.isBefore(it.start);
      final beforeEnd = it.end == null || !current.isAfter(it.end!);
      return afterStart && beforeEnd;
    });
    if (covered) active++;
  }
  return active;
}

/// R11 fallback fair yield per hectare per month.
int fallbackGramPerHa(PlotCommodity commodity) {
  return commodity == PlotCommodity.rubber
      ? kRubberFallbackGramPerHa
      : kOilPalmFallbackGramPerHa;
}

/// R11 full-month + active-day prorated fair yield (`UC-19-T1`, `T6`).
///
/// Returns `null` when [alreadyProducing] is false (K3).
FairYieldResult? calculateFairYield({
  required bool alreadyProducing,
  required PlotCommodity commodity,
  required int areaM2,
  required int activeDays,
  required int totalDaysInMonth,
  int? ownerOverrideFullMonthGram,
  HistoricalYieldMonth? sameMonthLastYear,
  List<HistoricalYieldMonth> recentMonthsNewestFirst = const [],
}) {
  if (!alreadyProducing || totalDaysInMonth <= 0) return null;

  final int fullMonthGram;
  final FairYieldSource source;

  if (ownerOverrideFullMonthGram != null && ownerOverrideFullMonthGram > 0) {
    fullMonthGram = ownerOverrideFullMonthGram;
    source = FairYieldSource.ownerOverride;
  } else if (sameMonthLastYear != null && sameMonthLastYear.isUsableForBenchmark) {
    fullMonthGram = sameMonthLastYear.actualGram;
    source = FairYieldSource.lastYear;
  } else {
    final usableRecent = recentMonthsNewestFirst
        .where((m) => m.isUsableForBenchmark)
        .take(3)
        .toList();
    if (usableRecent.length >= 3) {
      fullMonthGram = integerMedian(
        usableRecent.map((m) => m.actualGram).toList(),
      );
      source = FairYieldSource.threeMonths;
    } else {
      fullMonthGram = roundHalfUp(
        areaM2 * fallbackGramPerHa(commodity),
        10000,
      );
      source = FairYieldSource.initialBenchmark;
    }
  }

  final clampedActive = activeDays.clamp(0, totalDaysInMonth);
  final proratedGram = clampedActive == totalDaysInMonth
      ? fullMonthGram
      : roundHalfUp(fullMonthGram * clampedActive, totalDaysInMonth);

  return FairYieldResult(
    fullMonthGram: fullMonthGram,
    proratedGram: proratedGram,
    source: source,
    benchmarkPerHaGram: fallbackGramPerHa(commodity),
    activeDays: clampedActive,
    totalDaysInMonth: totalDaysInMonth,
  );
}

/// Result of R12 + R15 achievement calculation (`UC-19-T1`, `T6`, K1, K6).
class AchievementResult {
  /// Original sold achievement percentage (`roundHalfUp(realita * 100, wajar)`).
  final int achievementPercent;

  /// Recomputed achievement including unsold harvest weight (R15), if applicable.
  final int? achievementWithUnsoldPercent;

  /// Final display status (becomes `waitingSale` under R15 if `<65` climbs to `>=65`).
  final AchievementStatus status;

  final int unsoldGram;
  final int unsoldHarvestCount;

  const AchievementResult({
    required this.achievementPercent,
    this.achievementWithUnsoldPercent,
    required this.status,
    this.unsoldGram = 0,
    this.unsoldHarvestCount = 0,
  });
}

/// R12 + R15 pure calculation (`UC-19-T1`, `T6`).
AchievementResult calculateAchievement({
  required int actualGram,
  required int fairGram,
  int unsoldHarvestGram = 0,
  int unsoldHarvestCount = 0,
}) {
  if (fairGram <= 0) {
    return AchievementResult(
      achievementPercent: 0,
      status: AchievementStatus.farBelow,
      unsoldGram: unsoldHarvestGram,
      unsoldHarvestCount: unsoldHarvestCount,
    );
  }

  final pct = roundHalfUp(actualGram * 100, fairGram);
  final AchievementStatus baseStatus;
  if (pct > 130) {
    baseStatus = AchievementStatus.tooHigh;
  } else if (pct >= 85) {
    baseStatus = AchievementStatus.onTrack;
  } else if (pct >= 65) {
    baseStatus = AchievementStatus.needsAsking;
  } else {
    baseStatus = AchievementStatus.farBelow;
  }

  // R15: if below 65% and unsold harvest weight exists, recompute with unsold weight
  if (pct < 65 && unsoldHarvestGram > 0) {
    final pctWithUnsold =
        roundHalfUp((actualGram + unsoldHarvestGram) * 100, fairGram);
    return AchievementResult(
      achievementPercent: pct,
      achievementWithUnsoldPercent: pctWithUnsold,
      status: pctWithUnsold >= 65
          ? AchievementStatus.waitingSale
          : AchievementStatus.farBelow,
      unsoldGram: unsoldHarvestGram,
      unsoldHarvestCount: unsoldHarvestCount,
    );
  }

  return AchievementResult(
    achievementPercent: pct,
    status: baseStatus,
    unsoldGram: unsoldHarvestGram,
    unsoldHarvestCount: unsoldHarvestCount,
  );
}

/// Per-tenancy achievement breakdown when one plot has multiple tenancies (`UC-19-T6`).
class TenancyAchievementSummary {
  final String tenancyId;
  final String workerName;
  final String? workerAccountId;
  final int? areaM2;
  final int actualGram;
  final int? fairGram;
  final AchievementResult? achievement;

  const TenancyAchievementSummary({
    required this.tenancyId,
    required this.workerName,
    this.workerAccountId,
    this.areaM2,
    required this.actualGram,
    this.fairGram,
    this.achievement,
  });
}

/// Chart point for monthly fair vs actual comparison (`UC-19-T4`).
class MonthlyYieldPoint {
  final String monthYm;
  final int actualGram;
  final int? fairGram;
  final AchievementResult? achievement;
  final bool hasFertilizingMarker;
  final bool hasWorkerChangeMarker;

  const MonthlyYieldPoint({
    required this.monthYm,
    required this.actualGram,
    this.fairGram,
    this.achievement,
    this.hasFertilizingMarker = false,
    this.hasWorkerChangeMarker = false,
  });
}

/// Owner-home card summary for one plot (`UC-19-T3`).
class PlotMonitoringCard {
  final PlotDetail plotDetail;
  final String monthYm;
  final int actualGram;
  final int unverifiedGram;
  final int ownerShareRupiah;
  final int unsoldGram;
  final int unsoldHarvestCount;
  final FairYieldResult? fairYield;
  final AchievementResult? achievement;
  final List<TenancyAchievementSummary> perTenancy;
  final bool crossPlotShiftSuspected;
  final int? plotAverageGram;

  const PlotMonitoringCard({
    required this.plotDetail,
    required this.monthYm,
    required this.actualGram,
    required this.unverifiedGram,
    required this.ownerShareRupiah,
    required this.unsoldGram,
    required this.unsoldHarvestCount,
    this.fairYield,
    this.achievement,
    this.perTenancy = const [],
    this.crossPlotShiftSuspected = false,
    this.plotAverageGram,
  });

  bool get isResting => plotDetail.plot.status == PlotStatus.resting;
  bool get isNotProducing => !plotDetail.plot.alreadyProducing;
}

/// Aggregated owner-home payload (`UC-19-T3`, K4):
/// - ONE total Rupiah across all plots.
/// - SEPARATE kg totals for rubber and oil palm (NEVER added together!).
/// - Plots sorted lowest achievement first, resting/not-producing at bottom.
class OwnerHomeMonitoringSummary {
  final List<PlotMonitoringCard> plots;
  final int totalOwnerShareRupiah;
  final int totalRubberGram;
  final int totalOilPalmGram;
  final bool hasRubberPlots;
  final bool hasOilPalmPlots;

  const OwnerHomeMonitoringSummary({
    required this.plots,
    required this.totalOwnerShareRupiah,
    required this.totalRubberGram,
    required this.totalOilPalmGram,
    required this.hasRubberPlots,
    required this.hasOilPalmPlots,
  });
}

/// Detects cross-plot kg shift among plots of the SAME owner sharing the SAME
/// worker (`UC-19`): when one plot is low (`< 85%`) and another plot with the
/// same worker is high (`> 100%` or `tooHigh`), marks both with
/// `crossPlotShiftSuspected = true`.
List<PlotMonitoringCard> applyCrossPlotShiftDetectionAndSort(
  List<PlotMonitoringCard> cards,
) {
  final flaggedPlotIds = <String>{};

  // Group by worker identity (accountId or lowercased name) within this owner's plots
  final byWorker = <String, List<PlotMonitoringCard>>{};
  for (final card in cards) {
    if (card.isResting || card.isNotProducing || card.achievement == null) {
      continue;
    }
    for (final t in card.plotDetail.tenancies) {
      final key = (t.tenancy.workerAccountId?.isNotEmpty == true)
          ? 'acc:${t.tenancy.workerAccountId}'
          : 'name:${t.tenancy.workerName.trim().toLowerCase()}';
      byWorker.putIfAbsent(key, () => []).add(card);
    }
  }

  for (final group in byWorker.values) {
    if (group.length < 2) continue;
    final hasLow = group.any((c) => c.achievement!.achievementPercent < 85);
    final hasHigh = group.any((c) => c.achievement!.achievementPercent > 100);
    if (hasLow && hasHigh) {
      for (final c in group) {
        flaggedPlotIds.add(c.plotDetail.plot.id);
      }
    }
  }

  final updated = cards.map((c) {
    if (!flaggedPlotIds.contains(c.plotDetail.plot.id)) return c;
    return PlotMonitoringCard(
      plotDetail: c.plotDetail,
      monthYm: c.monthYm,
      actualGram: c.actualGram,
      unverifiedGram: c.unverifiedGram,
      ownerShareRupiah: c.ownerShareRupiah,
      unsoldGram: c.unsoldGram,
      unsoldHarvestCount: c.unsoldHarvestCount,
      fairYield: c.fairYield,
      achievement: c.achievement,
      perTenancy: c.perTenancy,
      crossPlotShiftSuspected: true,
      plotAverageGram: c.plotAverageGram,
    );
  }).toList();

  // Sort: evaluated active plots with LOWEST achievement % first;
  // resting / not-producing plots always at the bottom.
  updated.sort((a, b) {
    final aRank = (a.isResting || a.isNotProducing || a.achievement == null)
        ? 1
        : 0;
    final bRank = (b.isResting || b.isNotProducing || b.achievement == null)
        ? 1
        : 0;
    if (aRank != bRank) return aRank.compareTo(bRank);
    if (aRank == 0) {
      final cmp = a.achievement!.achievementPercent
          .compareTo(b.achievement!.achievementPercent);
      if (cmp != 0) return cmp;
    }
    return a.plotDetail.plot.name.compareTo(b.plotDetail.plot.name);
  });

  return updated;
}
