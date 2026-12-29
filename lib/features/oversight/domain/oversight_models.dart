import 'dart:math';

/// Outcome matching `cek_lapangan.hasil` in `docs/skema-data.md`.
enum FieldCheckOutcome {
  match('cocok'),
  different('beda'),
  unreachable('tidak_terhubung');

  final String dbValue;
  const FieldCheckOutcome(this.dbValue);

  static FieldCheckOutcome? fromDbValue(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final e in FieldCheckOutcome.values) {
      if (e.dbValue == raw) return e;
    }
    return null;
  }
}

/// Owner-only price reference (`acuan_harga`, `UC-18-T6`, K7).
class PriceReference {
  final String id;
  final String plotId;
  final String dateYmd;
  final int pricePerKg;
  final String? note;
  final String createdAt;

  const PriceReference({
    required this.id,
    required this.plotId,
    required this.dateYmd,
    required this.pricePerKg,
    this.note,
    required this.createdAt,
  });
}

/// Random field/phone verification record (`cek_lapangan`, `UC-18-T6`, `T11`, K9, K14).
class FieldCheckRecord {
  final String id;
  final String plotId;
  final String? plotReceiptId;
  final String type;
  final String selectedAt;
  final String? completedAt;
  final FieldCheckOutcome? outcome;
  final String? photoPath;
  final String? note;

  const FieldCheckRecord({
    required this.id,
    required this.plotId,
    this.plotReceiptId,
    required this.type,
    required this.selectedAt,
    this.completedAt,
    this.outcome,
    this.photoPath,
    this.note,
  });
}

/// Candidate receipt for monthly random check selection (`UC-18-T6`, `T11`).
class RandomCheckCandidate {
  final String plotReceiptId;
  final String collectorName;
  final bool isNewCollector;

  const RandomCheckCandidate({
    required this.plotReceiptId,
    required this.collectorName,
    required this.isNewCollector,
  });
}

/// Determines how many receipts should be selected for monthly random check:
/// - Default: 1 per plot per month (`UC-18-T6`).
/// - After a previous month check had outcome `beda`: **2** (`UC-18-T11`, K14).
/// - Returns to 1 once 2 checks in the previous month BOTH had outcome `cocok`.
int requiredRandomCheckCount({
  required List<FieldCheckOutcome> previousMonthOutcomes,
}) {
  if (previousMonthOutcomes.contains(FieldCheckOutcome.different)) {
    return 2;
  }
  return 1;
}

/// Selects [count] receipts from [candidates] for monthly random check:
/// prioritizes receipts from new collectors first, then picks randomly among
/// remaining candidates (`UC-18-T6`, K14).
List<RandomCheckCandidate> selectMonthlyRandomChecks({
  required List<RandomCheckCandidate> candidates,
  required int count,
  Random? random,
}) {
  if (candidates.isEmpty || count <= 0) return const [];
  final rng = random ?? Random();
  final newCollectors =
      candidates.where((c) => c.isNewCollector).toList()..shuffle(rng);
  final existingCollectors =
      candidates.where((c) => !c.isNewCollector).toList()..shuffle(rng);

  final ordered = [...newCollectors, ...existingCollectors];
  return ordered.take(count).toList(growable: false);
}

/// Purely factual 3-month summary (`UC-18-T7`).
/// NEVER contains accusatory language ("curang", "dicuri") or honesty scores!
class ThreeMonthFactualSummary {
  final int totalReceipts;
  final int receiptsWithoutPhoto;
  final int harvestsWithoutPhoto;
  final int lateRemittances;
  final int calculationMismatches;
  final int fieldChecksDifferent;
  final int duplicateFlags;

  const ThreeMonthFactualSummary({
    required this.totalReceipts,
    required this.receiptsWithoutPhoto,
    required this.harvestsWithoutPhoto,
    required this.lateRemittances,
    required this.calculationMismatches,
    required this.fieldChecksDifferent,
    required this.duplicateFlags,
  });

  /// Factual Indonesian summary lines (strictly observational, no judgment).
  List<String> toFactualLines() {
    final lines = <String>[
      '$receiptsWithoutPhoto dari $totalReceipts nota tanpa foto',
      '$harvestsWithoutPhoto panen dicatat tanpa foto',
      '$lateRemittances kali terlambat disetor',
      '$calculationMismatches nota dengan hitungan berbeda',
      '$fieldChecksDifferent hasil cek acak berbeda',
      if (duplicateFlags > 0) '$duplicateFlags tanda kemungkinan nota ganda',
    ];
    return lines;
  }

  /// Total recurring discrepancy count used to advise manual escalation steps.
  int get recurringDiscrepancyCount =>
      receiptsWithoutPhoto +
      lateRemittances +
      calculationMismatches +
      fieldChecksDifferent +
      duplicateFlags;
}

/// Graduated manual escalation steps offered to the owner (`UC-18-T11`).
/// Application NEVER executes any of these automatically.
enum EscalationAdviceLevel {
  none,
  step1Ask,
  step2SeparateAndDoubleCheck,
  step3VisitAndRenegotiate,
}

EscalationAdviceLevel suggestEscalationAdvice(
  ThreeMonthFactualSummary summary,
) {
  final count = summary.recurringDiscrepancyCount;
  if (count <= 0) return EscalationAdviceLevel.none;
  if (count == 1) return EscalationAdviceLevel.step1Ask;
  if (count <= 3) return EscalationAdviceLevel.step2SeparateAndDoubleCheck;
  return EscalationAdviceLevel.step3VisitAndRenegotiate;
}
