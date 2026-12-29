import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';

/// Supported calculation methods in `aturan_potongan.cara`.
enum DeductionMethod {
  percent('persen'),
  gramPerWeighing('kg_per_timbangan'),
  gramPerSack('kg_per_karung');

  final String dbValue;
  const DeductionMethod(this.dbValue);

  static DeductionMethod fromDbValue(String value) {
    return DeductionMethod.values.firstWhere(
      (m) => m.dbValue == value,
      orElse: () =>
          throw ArgumentError.value(value, 'value', 'Unknown cara potongan'),
    );
  }
}

/// Domain model for a row in `aturan_potongan`.
///
/// - When [method] is [DeductionMethod.percent], [value] is in basis points
///   (e.g., 5% = 500).
/// - Otherwise [value] is in grams (e.g., 0.5 kg = 500).
class DeductionRule {
  final String id;
  final String businessId;
  final String? locationId;
  final String? qualityId;
  final String? memberId;
  final String name;
  final DeductionMethod method;
  final int value;
  final String validFrom;
  final String? validUntil;
  final String createdAt;

  const DeductionRule({
    required this.id,
    required this.businessId,
    required this.name,
    required this.method,
    required this.value,
    required this.validFrom,
    required this.createdAt,
    this.locationId,
    this.qualityId,
    this.memberId,
    this.validUntil,
  });

  /// Specificity rank per R2: member (4) > quality (3) > location (2) > business (1).
  /// When multiple scope columns are set, the most specific column determines rank.
  int get specificityRank {
    if (memberId != null) return 4;
    if (qualityId != null) return 3;
    if (locationId != null) return 2;
    return 1;
  }

  /// True when this rule is active on [dateYmd] (`YYYY-MM-DD`).
  bool isEffectiveOn(String dateYmd) {
    if (validFrom.compareTo(dateYmd) > 0) return false;
    if (validUntil != null && validUntil!.compareTo(dateYmd) < 0) return false;
    return true;
  }

  /// True when all non-null scope columns match the weighing context.
  bool matchesContext({
    required String businessId,
    String? locationId,
    String? qualityId,
    String? memberId,
  }) {
    if (this.businessId != businessId) return false;
    if (this.memberId != null && this.memberId != memberId) return false;
    if (this.qualityId != null && this.qualityId != qualityId) return false;
    if (this.locationId != null && this.locationId != locationId) return false;
    return true;
  }
}

/// Pure deduction line input (e.g., from a selected rule or manual override).
class DeductionInput {
  final String name;
  final DeductionMethod method;
  final int value;
  final String? overrideReason;

  const DeductionInput({
    required this.name,
    required this.method,
    required this.value,
    this.overrideReason,
  });

  factory DeductionInput.fromRule(DeductionRule rule) {
    return DeductionInput(
      name: rule.name,
      method: rule.method,
      value: rule.value,
    );
  }
}

/// Calculated deduction detail for a single line item (`potongan_timbangan`).
class CalculatedDeductionItem {
  final String name;
  final DeductionMethod method;
  final int value;
  final int resultGram;
  final String? overrideReason;

  const CalculatedDeductionItem({
    required this.name,
    required this.method,
    required this.value,
    required this.resultGram,
    this.overrideReason,
  });
}

/// Result of applying R1 and R2 to a single weighing.
class DeductionCalculationResult {
  final int weightAfterTareGram;
  final List<CalculatedDeductionItem> items;
  final int rawTotalDeductionGram;
  final int totalDeductionGram;
  final int nettoGram;

  const DeductionCalculationResult({
    required this.weightAfterTareGram,
    required this.items,
    required this.rawTotalDeductionGram,
    required this.totalDeductionGram,
    required this.nettoGram,
  });
}

/// Pure Dart calculator for R1 and R2 in `docs/skema-data.md` (`HitungPotongan`).
///
/// Uses integer arithmetic exclusively (no `double`).
DeductionCalculationResult calculateDeductions({
  required int brutoGram,
  required int taraGram,
  required int sackCount,
  required List<DeductionInput> deductions,
  int roundingGram = 0,
}) {
  if (brutoGram <= 0) {
    throw ArgumentError.value(brutoGram, 'brutoGram', 'Must be > 0');
  }
  if (taraGram < 0) {
    throw ArgumentError.value(taraGram, 'taraGram', 'Cannot be negative');
  }
  if (sackCount < 0) {
    throw ArgumentError.value(sackCount, 'sackCount', 'Cannot be negative');
  }
  if (roundingGram < 0) {
    throw ArgumentError.value(roundingGram, 'roundingGram', 'Cannot be negative');
  }

  // R1: Berat setelah tara = bruto_gram - tara_gram. Must be > 0.
  final weightAfterTare = brutoGram - taraGram;
  if (weightAfterTare <= 0) {
    throw ArgumentError('Tara ($taraGram) cannot equal or exceed bruto ($brutoGram)');
  }

  // R2: Every percentage deduction is calculated from weightAfterTare (non-cascading).
  final items = <CalculatedDeductionItem>[];
  var rawTotal = 0;

  for (final d in deductions) {
    if (d.value < 0) {
      throw ArgumentError.value(d.value, 'value', 'Deduction value cannot be negative');
    }
    final gram = switch (d.method) {
      DeductionMethod.percent => roundHalfUp(weightAfterTare * d.value, 10000),
      DeductionMethod.gramPerWeighing => d.value,
      DeductionMethod.gramPerSack => d.value * sackCount,
    };
    rawTotal += gram;
    items.add(
      CalculatedDeductionItem(
        name: d.name,
        method: d.method,
        value: d.value,
        resultGram: gram,
        overrideReason: d.overrideReason,
      ),
    );
  }

  final totalDeduction = roundingGram > 0
      ? roundHalfUp(rawTotal, roundingGram) * roundingGram
      : rawTotal;

  if (totalDeduction > weightAfterTare) {
    throw ArgumentError(
      'Total deduction ($totalDeduction g) cannot exceed weight after tare ($weightAfterTare g)',
    );
  }

  return DeductionCalculationResult(
    weightAfterTareGram: weightAfterTare,
    items: List.unmodifiable(items),
    rawTotalDeductionGram: rawTotal,
    totalDeductionGram: totalDeduction,
    nettoGram: weightAfterTare - totalDeduction,
  );
}

/// Checks whether [totalDeductionGram] exceeds the configured maximum
/// deduction limit [maxDeductionBp] (in basis points) relative to
/// [weightAfterTareGram], using exact integer arithmetic.
bool exceedsMaxDeductionLimit({
  required int totalDeductionGram,
  required int weightAfterTareGram,
  required int? maxDeductionBp,
}) {
  if (maxDeductionBp == null || weightAfterTareGram <= 0) return false;
  // totalDeductionGram / weightAfterTareGram > maxDeductionBp / 10000
  return totalDeductionGram * 10000 > weightAfterTareGram * maxDeductionBp;
}

int _compareIsoTimestamps(String a, String b) {
  final pa = DateTime.tryParse(a);
  final pb = DateTime.tryParse(b);
  if (pa != null && pb != null) return pa.compareTo(pb);
  return a.compareTo(b);
}

String _normalizeRuleName(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// Selects the single most specific [DeductionRule] per deduction name on
/// [dateYmd] per R2 in `docs/skema-data.md` (`UC-07-T2`).
///
/// Priority:
/// 1. Most specific scope: member (4) > quality (3) > location (2) > business (1).
/// 2. Latest `berlaku_dari` (`validFrom`).
/// 3. Latest `dibuat_pada` (`createdAt`).
List<DeductionRule> selectDeductionRules({
  required List<DeductionRule> rules,
  required String businessId,
  required String dateYmd,
  String? locationId,
  String? qualityId,
  String? memberId,
}) {
  final winners = <String, DeductionRule>{};

  for (final rule in rules) {
    if (!rule.isEffectiveOn(dateYmd)) continue;
    if (!rule.matchesContext(
      businessId: businessId,
      locationId: locationId,
      qualityId: qualityId,
      memberId: memberId,
    )) {
      continue;
    }

    final key = _normalizeRuleName(rule.name);
    final current = winners[key];
    if (current == null || _isHigherPriority(rule, current)) {
      winners[key] = rule;
    }
  }

  return winners.values.toList(growable: false);
}

bool _isHigherPriority(DeductionRule candidate, DeductionRule existing) {
  if (candidate.specificityRank != existing.specificityRank) {
    return candidate.specificityRank > existing.specificityRank;
  }
  final dateCmp = candidate.validFrom.compareTo(existing.validFrom);
  if (dateCmp != 0) return dateCmp > 0;
  return _compareIsoTimestamps(candidate.createdAt, existing.createdAt) >= 0;
}

/// Returns the `YYYY-MM-DD` string for the day immediately before [dateYmd].
String previousDayYmd(String dateYmd) {
  final dt = parseYmdDate(dateYmd);
  if (dt == null) {
    throw ArgumentError.value(dateYmd, 'dateYmd', 'Invalid YYYY-MM-DD date');
  }
  return formatYmdDate(dt.subtract(const Duration(days: 1)));
}
