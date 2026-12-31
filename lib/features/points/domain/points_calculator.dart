import 'package:bukutimbang/core/money/money.dart';

/// Named constants for UC-32 (`Poin rajin dan bonus penggarap`) so weights,
/// labels, and deadlines can be tuned cleanly after field testing.
class PointsConfig {
  static const int weightKabar = 20;
  static const int weightPanen = 15;
  static const int weightJual = 25;
  static const int weightSetor = 25;
  static const int weightKerja = 10;
  static const int weightJawab = 5;

  static const int minKabarWeeksForScore = 2;
  static const int scoreThresholdVeryDiligent = 90;
  static const int scoreThresholdDiligent = 70;
  static const int scoreThresholdFair = 50;

  static const int saleReportDeadlineDays = 1;
  static const int workCompletionDeadlineDays = 7;
  static const int questionAnswerDeadlineDays = 2;
  static const int ownerPromiseDeadlineDays = 3;
  static const int monthCloseDayOfNextMonth = 8;
  static const int consecutiveNoHarvestAlertWeeks = 3;
  static const int consecutiveExcellentMonthsForRelaxation = 3;
  static const int lowAchievementHoldThresholdPercent = 65;

  const PointsConfig._();
}

/// The 6 reporting habits evaluated in **R16**.
/// Kg, price, and Rupiah amounts NEVER increase or decrease points.
enum ReportingHabit {
  kabar('kabar', PointsConfig.weightKabar),
  panen('panen', PointsConfig.weightPanen),
  jual('jual', PointsConfig.weightJual),
  setor('setor', PointsConfig.weightSetor),
  kerja('kerja', PointsConfig.weightKerja),
  jawab('jawab', PointsConfig.weightJawab);

  final String dbValue;
  final int weight;

  const ReportingHabit(this.dbValue, this.weight);
}

/// Non-judgmental Indonesian grade tiers for UC-32 (NEVER uses "jujur",
/// "curang", or "nakal").
enum DiligenceTier {
  insufficientData,
  veryDiligent, // >= 90 ("Sangat rajin")
  diligent, // 70..89 ("Rajin")
  fair, // 50..69 ("Cukup")
  needsHelp, // < 50 ("Perlu dibantu")
}

/// Bonus lifecycle status matching `poin_bulanan.status` in `docs/skema-data.md`.
enum MonthlyBonusStatus {
  noBonus('tanpa_bonus'),
  pending('menunggu'),
  held('ditahan'),
  paid('dibayar'),
  declined('tidak_diberikan');

  final String dbValue;

  const MonthlyBonusStatus(this.dbValue);

  static MonthlyBonusStatus fromDb(String? raw) {
    return MonthlyBonusStatus.values.firstWhere(
      (v) => v.dbValue == raw,
      orElse: () => MonthlyBonusStatus.noBonus,
    );
  }
}

/// Allowed reasons for "Tidak panen" weekly report (`kabar_panen.alasan`).
enum NoHarvestReason {
  rain('hujan'),
  sick('sakit'),
  holiday('libur'),
  leafFall('gugur_daun'),
  notRipe('belum_matang'),
  other('lainnya');

  final String dbValue;

  const NoHarvestReason(this.dbValue);

  static NoHarvestReason fromDb(String? raw) {
    return NoHarvestReason.values.firstWhere(
      (v) => v.dbValue == raw,
      orElse: () => NoHarvestReason.other,
    );
  }
}

/// One traceable missed/pending obligation so tapping a short habit jumps to
/// the exact underlying record (`UC-32-T4`).
class HabitObligationDetail {
  final ReportingHabit habit;
  final String tableName;
  final String rowId;
  final String dateYmd;
  final bool isOnTime;
  final bool isExcused;
  final String summary;

  /// Row a late excuse points to. A missed week has no `kabar_panen` row, so
  /// the weekly report uses a fixed id made from the tenancy and the week.
  final String? excuseRowId;

  const HabitObligationDetail({
    required this.habit,
    required this.tableName,
    required this.rowId,
    required this.dateYmd,
    required this.isOnTime,
    this.isExcused = false,
    required this.summary,
    this.excuseRowId,
  });

  String get excuseKeyRowId => excuseRowId ?? rowId;
  String get excuseTableName =>
      habit == ReportingHabit.kabar ? 'kabar_panen' : tableName;
}

/// Counts for a single reporting habit in a month.
class HabitTally {
  final int onTime;
  final int required;

  const HabitTally({required this.onTime, required this.required});

  /// Exact basis-point ratio (`roundHalfUp(tepat * 10000, wajib)`), or `null`
  /// when this habit has no obligations (`wajib <= 0`).
  int? get ratioBp {
    if (required <= 0) return null;
    final clamped = onTime < 0 ? 0 : (onTime > required ? required : onTime);
    return roundHalfUp(clamped * 10000, required);
  }
}

/// Input to **R16** (`HitungPoin`).
class MonthlyHabitsInput {
  final HabitTally kabar;
  final HabitTally panen;
  final HabitTally jual;
  final HabitTally setor;
  final HabitTally kerja;
  final HabitTally jawab;

  const MonthlyHabitsInput({
    required this.kabar,
    required this.panen,
    required this.jual,
    required this.setor,
    required this.kerja,
    required this.jawab,
  });

  HabitTally tallyFor(ReportingHabit habit) => switch (habit) {
        ReportingHabit.kabar => kabar,
        ReportingHabit.panen => panen,
        ReportingHabit.jual => jual,
        ReportingHabit.setor => setor,
        ReportingHabit.kerja => kerja,
        ReportingHabit.jawab => jawab,
      };
}

/// Result of **R16** (`HitungPoin` + `HitungBonus`).
class MonthlyPointsResult {
  /// Integer score `0..100`, or `null` when `kabar.required < 2` ("belum cukup data", K9).
  final int? score;
  final DiligenceTier tier;
  final int bonusMaxRupiah;
  final int bonusRupiah;
  final MonthlyBonusStatus bonusStatus;
  final Map<ReportingHabit, int?> habitBp;

  const MonthlyPointsResult({
    required this.score,
    required this.tier,
    required this.bonusMaxRupiah,
    required this.bonusRupiah,
    required this.bonusStatus,
    required this.habitBp,
  });
}

/// Pure **R16** `HitungPoin`:
/// - For each habit with `wajib > 0`: `bp = roundHalfUp(tepat * 10000, wajib)`.
/// - `nilai = roundHalfUp(sum(weight * bp), sum(weight) * 100)`.
/// - Habits with `wajib == 0` are omitted from both numerator and total weight.
/// - When `kabar.required < 2`, `score` is `null` ("belum cukup data", K9).
int? calculateDiligenceScoreR16(MonthlyHabitsInput input) {
  if (input.kabar.required < PointsConfig.minKabarWeeksForScore) {
    return null;
  }

  var weightedBpSum = 0;
  var activeWeightSum = 0;

  for (final habit in ReportingHabit.values) {
    final bp = input.tallyFor(habit).ratioBp;
    if (bp == null) continue;
    weightedBpSum += habit.weight * bp;
    activeWeightSum += habit.weight;
  }

  if (activeWeightSum <= 0) return null;
  return roundHalfUp(weightedBpSum, activeWeightSum * 100);
}

/// Maps integer score `0..100` (or `null`) to [DiligenceTier].
DiligenceTier tierForDiligenceScore(int? score) {
  if (score == null) return DiligenceTier.insufficientData;
  if (score >= PointsConfig.scoreThresholdVeryDiligent) {
    return DiligenceTier.veryDiligent;
  }
  if (score >= PointsConfig.scoreThresholdDiligent) {
    return DiligenceTier.diligent;
  }
  if (score >= PointsConfig.scoreThresholdFair) {
    return DiligenceTier.fair;
  }
  return DiligenceTier.needsHelp;
}

/// Pure **R16** `HitungBonus`:
/// - `bonus = roundHalfUp(bonusMaxRupiah * score, 100)`.
/// - Held (`ditahan`) when there is an open `pemeriksaan` OR when monthly yield
///   achievement is below 65% without an accepted reason (and NOT R15
///   "menunggu dijual", K6).
MonthlyPointsResult calculateMonthlyPointsAndBonusR16({
  required MonthlyHabitsInput habits,
  required int bonusMaxRupiah,
  bool hasOpenInspection = false,
  int? achievementPercent,
  bool lowYieldReasonAccepted = false,
  bool isWaitingSaleR15 = false,
}) {
  final score = calculateDiligenceScoreR16(habits);
  final tier = tierForDiligenceScore(score);
  final habitBp = {
    for (final h in ReportingHabit.values) h: habits.tallyFor(h).ratioBp,
  };

  if (score == null || bonusMaxRupiah <= 0) {
    return MonthlyPointsResult(
      score: score,
      tier: tier,
      bonusMaxRupiah: bonusMaxRupiah < 0 ? 0 : bonusMaxRupiah,
      bonusRupiah: 0,
      bonusStatus: MonthlyBonusStatus.noBonus,
      habitBp: habitBp,
    );
  }

  final bonus = roundHalfUp(bonusMaxRupiah * score, 100);
  final lowYieldUnexplained = achievementPercent != null &&
      achievementPercent < PointsConfig.lowAchievementHoldThresholdPercent &&
      !lowYieldReasonAccepted &&
      !isWaitingSaleR15;

  final status = (hasOpenInspection || lowYieldUnexplained)
      ? MonthlyBonusStatus.held
      : MonthlyBonusStatus.pending;

  return MonthlyPointsResult(
    score: score,
    tier: tier,
    bonusMaxRupiah: bonusMaxRupiah,
    bonusRupiah: bonus,
    bonusStatus: status,
    habitBp: habitBp,
  );
}

/// Checks whether the worker achieved >= 90 with zero open inspections for
/// 3 consecutive closed months so the app may suggest owner-chosen relaxation.
bool shouldSuggestRelaxation(
  List<({int? score, bool hadOpenInspection})> recentClosedMonths,
) {
  if (recentClosedMonths.length <
      PointsConfig.consecutiveExcellentMonthsForRelaxation) {
    return false;
  }
  final tail = recentClosedMonths.take(
    PointsConfig.consecutiveExcellentMonthsForRelaxation,
  );
  return tail.every(
    (m) =>
        m.score != null &&
        m.score! >= PointsConfig.scoreThresholdVeryDiligent &&
        !m.hadOpenInspection,
  );
}

/// Computes `YYYY-MM` of the month following [currentMonthYm] so mid-month
/// bonus rule edits take effect next month (`UC-32-T6`).
String nextMonthYm(String currentMonthYm) {
  final parts = currentMonthYm.split('-');
  final year = int.parse(parts[0]);
  final month = int.parse(parts[1]);
  if (month == 12) {
    return '${(year + 1).toString().padLeft(4, '0')}-01';
  }
  return '${year.toString().padLeft(4, '0')}-${(month + 1).toString().padLeft(2, '0')}';
}

/// Returns the ISO `YYYY-MM-DD` date of Monday of the ISO week containing [date].
String mondayOfWeekYmd(DateTime date) {
  final utc = DateTime.utc(date.year, date.month, date.day);
  final monday = utc.subtract(Duration(days: utc.weekday - DateTime.monday));
  return _fmtYmd(monday);
}

/// Lists all full active Monday–Sunday weeks whose Monday-after deadline falls
/// inside [monthYm] (`YYYY-MM`), excluding weeks before [tenancyStartYmd] or
/// after [tenancyEndYmd] or overlapping [restingUntilYmd].
List<String> eligibleFullWeeksForMonth({
  required String monthYm,
  required String tenancyStartYmd,
  String? tenancyEndYmd,
  String? restingUntilYmd,
}) {
  final parts = monthYm.split('-');
  final year = int.parse(parts[0]);
  final month = int.parse(parts[1]);
  final firstDay = DateTime.utc(year, month, 1);
  final lastDay = DateTime.utc(year, month + 1, 0);

  // Find every Monday in [firstDay, lastDay] (each is the deadline Monday for
  // the preceding Mon..Sun week).
  var cursor = firstDay;
  while (cursor.weekday != DateTime.monday) {
    cursor = cursor.add(const Duration(days: 1));
  }

  final weeks = <String>[];
  while (!cursor.isAfter(lastDay)) {
    final weekMonday = cursor.subtract(const Duration(days: 7));
    final weekSunday = cursor.subtract(const Duration(days: 1));
    final monYmd = _fmtYmd(weekMonday);
    final sunYmd = _fmtYmd(weekSunday);

    final activeAllWeek = monYmd.compareTo(tenancyStartYmd) >= 0 &&
        (tenancyEndYmd == null || sunYmd.compareTo(tenancyEndYmd) <= 0) &&
        (restingUntilYmd == null || monYmd.compareTo(restingUntilYmd) > 0);
    if (activeAllWeek) {
      weeks.add(monYmd);
    }
    cursor = cursor.add(const Duration(days: 7));
  }
  return weeks;
}

String _fmtYmd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
