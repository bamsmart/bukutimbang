/// Domain model for a row in `harga`.
///
/// Dates (`validFrom`, `validUntil`) use `YYYY-MM-DD` format per `docs/skema-data.md`.
/// [pricePerKg] is always a positive integer in Rupiah (never `double`).
class PricePlan {
  final String id;
  final String businessId;
  final String? locationId;
  final String qualityId;
  final String validFrom;
  final String validUntil;
  final int pricePerKg;
  final String createdAt;

  const PricePlan({
    required this.id,
    required this.businessId,
    required this.qualityId,
    required this.validFrom,
    required this.validUntil,
    required this.pricePerKg,
    required this.createdAt,
    this.locationId,
  });

  /// True when this price plan applies to all locations (`tempat_id` is null).
  bool get isAllLocations => locationId == null;

  /// True when [dateYmd] (`YYYY-MM-DD`) falls within `[validFrom, validUntil]`.
  bool coversDate(String dateYmd) {
    return validFrom.compareTo(dateYmd) <= 0 &&
        validUntil.compareTo(dateYmd) >= 0;
  }
}

/// Reason a price date range is invalid.
enum PriceRangeError {
  invalidDateFormat,
  endBeforeStart,
  shortRangeNotAllowed,
}

/// Validation result for a price plan date range.
class PriceRangeValidation {
  final int? inclusiveDays;
  final PriceRangeError? error;

  const PriceRangeValidation({
    this.inclusiveDays,
    this.error,
  });

  bool get isValid => error == null;
}

final RegExp _ymdPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// Parses a strict `YYYY-MM-DD` string into a UTC [DateTime] at midnight,
/// or returns `null` if invalid (including nonexistent calendar dates like Feb 30).
DateTime? parseYmdDate(String ymd) {
  final match = _ymdPattern.firstMatch(ymd);
  if (match == null) return null;

  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;

  final dt = DateTime.utc(year, month, day);
  if (dt.year != year || dt.month != month || dt.day != day) return null;
  return dt;
}

/// Formats a [DateTime] into `YYYY-MM-DD`.
String formatYmdDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Validates a price plan date range per UC-06:
/// - 1 day ("Hari ini") is allowed.
/// - 2 to 6 days is rejected.
/// - 7 or more days is allowed.
PriceRangeValidation validatePriceDateRange({
  required String validFrom,
  required String validUntil,
}) {
  final start = parseYmdDate(validFrom);
  final end = parseYmdDate(validUntil);
  if (start == null || end == null) {
    return const PriceRangeValidation(error: PriceRangeError.invalidDateFormat);
  }

  final inclusiveDays = end.difference(start).inDays + 1;
  if (inclusiveDays <= 0) {
    return PriceRangeValidation(
      inclusiveDays: inclusiveDays,
      error: PriceRangeError.endBeforeStart,
    );
  }
  if (inclusiveDays >= 2 && inclusiveDays <= 6) {
    return PriceRangeValidation(
      inclusiveDays: inclusiveDays,
      error: PriceRangeError.shortRangeNotAllowed,
    );
  }
  return PriceRangeValidation(inclusiveDays: inclusiveDays);
}

/// Validates a Rupiah per-kg price value: must be strictly greater than 0.
bool isValidPricePerKg(int pricePerKg) => pricePerKg > 0;

/// Checks whether [newPricePerKg] differs by strictly more than 20% from
/// [lastPricePerKg] using exact integer arithmetic (no `double`).
///
/// Returns `false` if [lastPricePerKg] is `null` or `<= 0`.
bool isPriceOutlier({
  required int newPricePerKg,
  required int? lastPricePerKg,
}) {
  if (lastPricePerKg == null || lastPricePerKg <= 0) return false;
  final diff = (newPricePerKg - lastPricePerKg).abs();
  // Equivalent to diff / lastPricePerKg > 20 / 100 without floating-point.
  return diff * 5 > lastPricePerKg;
}

/// Returns true when two inclusive `YYYY-MM-DD` date ranges overlap.
bool priceRangesOverlap({
  required String startA,
  required String endA,
  required String startB,
  required String endB,
}) {
  return startA.compareTo(endB) <= 0 && startB.compareTo(endA) <= 0;
}

/// Finds existing [PricePlan] entries that overlap with a proposed plan for the
/// same quality and location scope (`locationId` null = all locations).
List<PricePlan> findOverlappingPricePlans({
  required List<PricePlan> existingPlans,
  required String qualityId,
  required String validFrom,
  required String validUntil,
  String? locationId,
  String? businessId,
}) {
  return existingPlans.where((plan) {
    if (businessId != null && plan.businessId != businessId) return false;
    if (plan.qualityId != qualityId) return false;
    if (plan.locationId != locationId) return false;
    return priceRangesOverlap(
      startA: plan.validFrom,
      endA: plan.validUntil,
      startB: validFrom,
      endB: validUntil,
    );
  }).toList();
}

int _compareCreatedAt(String a, String b) {
  final parsedA = DateTime.tryParse(a);
  final parsedB = DateTime.tryParse(b);
  if (parsedA != null && parsedB != null) {
    return parsedA.compareTo(parsedB);
  }
  return a.compareTo(b);
}

/// Resolves the effective [PricePlan] for a given date, location, and quality
/// (`cariHarga(tanggal, tempat, kualitas)` in UC-06).
///
/// Resolution priority:
/// 1. Exact [locationId] match (when [locationId] is non-null).
/// 2. All-locations fallback (`locationId == null`).
/// 3. Within the same specificity, the most recently created plan (`dibuat_pada`)
///    wins — so overlapping ranges use whichever was saved last.
///
/// Returns `null` when no price plan covers the requested date, location, and
/// quality.
PricePlan? findPrice({
  required List<PricePlan> plans,
  required String dateYmd,
  required String? locationId,
  required String qualityId,
  String? businessId,
}) {
  PricePlan? bestLocationMatch;
  PricePlan? bestGeneralMatch;

  for (final plan in plans) {
    if (businessId != null && plan.businessId != businessId) continue;
    if (plan.qualityId != qualityId) continue;
    if (!plan.coversDate(dateYmd)) continue;

    if (locationId != null && plan.locationId == locationId) {
      if (bestLocationMatch == null ||
          _compareCreatedAt(plan.createdAt, bestLocationMatch.createdAt) >= 0) {
        bestLocationMatch = plan;
      }
    } else if (plan.isAllLocations) {
      if (bestGeneralMatch == null ||
          _compareCreatedAt(plan.createdAt, bestGeneralMatch.createdAt) >= 0) {
        bestGeneralMatch = plan;
      }
    }
  }

  return bestLocationMatch ?? bestGeneralMatch;
}
