import 'package:bukutimbang/features/prices/domain/price_models.dart';
import 'package:flutter_test/flutter_test.dart';

PricePlan _plan({
  required String id,
  String businessId = 'biz-1',
  String? locationId,
  String qualityId = 'qual-umum',
  required String validFrom,
  required String validUntil,
  required int pricePerKg,
  required String createdAt,
}) {
  return PricePlan(
    id: id,
    businessId: businessId,
    locationId: locationId,
    qualityId: qualityId,
    validFrom: validFrom,
    validUntil: validUntil,
    pricePerKg: pricePerKg,
    createdAt: createdAt,
  );
}

void main() {
  group('findPrice (cariHarga)', () {
    test('K1: location-specific price overrides all-locations price', () {
      final plans = [
        _plan(
          id: 'p-all',
          locationId: null,
          validFrom: '2026-12-01',
          validUntil: '2026-12-31',
          pricePerKg: 14000,
          createdAt: '2026-12-01T08:00:00Z',
        ),
        _plan(
          id: 'p-yusri',
          locationId: 'loc-yusri',
          validFrom: '2026-12-01',
          validUntil: '2026-12-31',
          pricePerKg: 14200,
          createdAt: '2026-12-01T07:00:00Z',
        ),
      ];

      final result = findPrice(
        plans: plans,
        dateYmd: '2026-12-15',
        locationId: 'loc-yusri',
        qualityId: 'qual-umum',
      );

      expect(result, isNotNull);
      expect(result!.id, 'p-yusri');
      expect(result.pricePerKg, 14200);
    });

    test('falls back to all-locations price when location has no specific plan', () {
      final plans = [
        _plan(
          id: 'p-all',
          locationId: null,
          validFrom: '2026-12-01',
          validUntil: '2026-12-31',
          pricePerKg: 14000,
          createdAt: '2026-12-01T08:00:00Z',
        ),
        _plan(
          id: 'p-other-loc',
          locationId: 'loc-lain',
          validFrom: '2026-12-01',
          validUntil: '2026-12-31',
          pricePerKg: 14500,
          createdAt: '2026-12-02T08:00:00Z',
        ),
      ];

      final result = findPrice(
        plans: plans,
        dateYmd: '2026-12-15',
        locationId: 'loc-yusri',
        qualityId: 'qual-umum',
      );

      expect(result, isNotNull);
      expect(result!.id, 'p-all');
      expect(result.pricePerKg, 14000);
    });

    test('overlapping ranges: most recently created plan wins', () {
      final plans = [
        _plan(
          id: 'p-old',
          locationId: null,
          validFrom: '2026-12-01',
          validUntil: '2026-12-14',
          pricePerKg: 14000,
          createdAt: '2026-12-01T06:00:00Z',
        ),
        _plan(
          id: 'p-new',
          locationId: null,
          validFrom: '2026-12-10',
          validUntil: '2026-12-20',
          pricePerKg: 14600,
          createdAt: '2026-12-10T09:30:00Z',
        ),
        _plan(
          id: 'p-older-listed-last',
          locationId: null,
          validFrom: '2026-12-05',
          validUntil: '2026-12-25',
          pricePerKg: 13800,
          createdAt: '2026-12-05T07:00:00Z',
        ),
      ];

      // Date inside overlap -> p-new (latest createdAt)
      final overlapped = findPrice(
        plans: plans,
        dateYmd: '2026-12-12',
        locationId: 'loc-yusri',
        qualityId: 'qual-umum',
      );
      expect(overlapped?.id, 'p-new');
      expect(overlapped?.pricePerKg, 14600);

      // Date before p-new and p-older-listed-last -> p-old
      final early = findPrice(
        plans: plans,
        dateYmd: '2026-12-03',
        locationId: 'loc-yusri',
        qualityId: 'qual-umum',
      );
      expect(early?.id, 'p-old');
      expect(early?.pricePerKg, 14000);
    });

    test('overlapping location-specific plans: latest createdAt wins', () {
      final plans = [
        _plan(
          id: 'p-loc-1',
          locationId: 'loc-yusri',
          validFrom: '2026-12-01',
          validUntil: '2026-12-10',
          pricePerKg: 14100,
          createdAt: '2026-12-01T07:00:00Z',
        ),
        _plan(
          id: 'p-loc-2',
          locationId: 'loc-yusri',
          validFrom: '2026-12-08',
          validUntil: '2026-12-08',
          pricePerKg: 14500,
          createdAt: '2026-12-08T10:00:00Z',
        ),
      ];

      final result = findPrice(
        plans: plans,
        dateYmd: '2026-12-08',
        locationId: 'loc-yusri',
        qualityId: 'qual-umum',
      );
      expect(result?.id, 'p-loc-2');
      expect(result?.pricePerKg, 14500);
    });

    test('returns null when no plan covers date, quality, or business', () {
      final plans = [
        _plan(
          id: 'p-1',
          businessId: 'biz-1',
          locationId: 'loc-other',
          qualityId: 'qual-umum',
          validFrom: '2026-12-01',
          validUntil: '2026-12-07',
          pricePerKg: 14000,
          createdAt: '2026-12-01T07:00:00Z',
        ),
      ];

      // Empty list
      expect(
        findPrice(
          plans: const [],
          dateYmd: '2026-12-05',
          locationId: 'loc-other',
          qualityId: 'qual-umum',
        ),
        isNull,
      );

      // Date outside range
      expect(
        findPrice(
          plans: plans,
          dateYmd: '2026-12-08',
          locationId: 'loc-other',
          qualityId: 'qual-umum',
        ),
        isNull,
      );

      // Different location with no general fallback
      expect(
        findPrice(
          plans: plans,
          dateYmd: '2026-12-05',
          locationId: 'loc-yusri',
          qualityId: 'qual-umum',
        ),
        isNull,
      );

      // Different quality
      expect(
        findPrice(
          plans: plans,
          dateYmd: '2026-12-05',
          locationId: 'loc-other',
          qualityId: 'qual-super',
        ),
        isNull,
      );

      // Different business
      expect(
        findPrice(
          plans: plans,
          dateYmd: '2026-12-05',
          locationId: 'loc-other',
          qualityId: 'qual-umum',
          businessId: 'biz-2',
        ),
        isNull,
      );
    });

    test('date boundaries are inclusive on both validFrom and validUntil', () {
      final plans = [
        _plan(
          id: 'p-week',
          validFrom: '2026-12-01',
          validUntil: '2026-12-07',
          pricePerKg: 14000,
          createdAt: '2026-12-01T07:00:00Z',
        ),
      ];

      expect(
        findPrice(
          plans: plans,
          dateYmd: '2026-11-30',
          locationId: 'loc-1',
          qualityId: 'qual-umum',
        ),
        isNull,
      );
      expect(
        findPrice(
          plans: plans,
          dateYmd: '2026-12-01',
          locationId: 'loc-1',
          qualityId: 'qual-umum',
        )?.id,
        'p-week',
      );
      expect(
        findPrice(
          plans: plans,
          dateYmd: '2026-12-07',
          locationId: 'loc-1',
          qualityId: 'qual-umum',
        )?.id,
        'p-week',
      );
      expect(
        findPrice(
          plans: plans,
          dateYmd: '2026-12-08',
          locationId: 'loc-1',
          qualityId: 'qual-umum',
        ),
        isNull,
      );
    });
  });

  group('validatePriceDateRange', () {
    test('accepts 1 day ("Hari ini") and 7+ days, rejects 2..6 days (K2)', () {
      // 1 day
      final oneDay = validatePriceDateRange(
        validFrom: '2026-12-28',
        validUntil: '2026-12-28',
      );
      expect(oneDay.isValid, isTrue);
      expect(oneDay.inclusiveDays, 1);

      // 2..6 days rejected (including K2: 5 days)
      for (final endDay in ['29', '30', '31']) {
        final short = validatePriceDateRange(
          validFrom: '2026-12-28',
          validUntil: '2026-12-$endDay',
        );
        expect(short.isValid, isFalse);
        expect(short.error, PriceRangeError.shortRangeNotAllowed);
      }

      final fiveDays = validatePriceDateRange(
        validFrom: '2026-12-01',
        validUntil: '2026-12-05',
      );
      expect(fiveDays.isValid, isFalse);
      expect(fiveDays.inclusiveDays, 5);
      expect(fiveDays.error, PriceRangeError.shortRangeNotAllowed);

      final sixDays = validatePriceDateRange(
        validFrom: '2026-12-01',
        validUntil: '2026-12-06',
      );
      expect(sixDays.isValid, isFalse);
      expect(sixDays.inclusiveDays, 6);
      expect(sixDays.error, PriceRangeError.shortRangeNotAllowed);

      // 7 days accepted
      final sevenDays = validatePriceDateRange(
        validFrom: '2026-12-01',
        validUntil: '2026-12-07',
      );
      expect(sevenDays.isValid, isTrue);
      expect(sevenDays.inclusiveDays, 7);
    });

    test('rejects end before start and invalid date format', () {
      final reversed = validatePriceDateRange(
        validFrom: '2026-12-10',
        validUntil: '2026-12-09',
      );
      expect(reversed.isValid, isFalse);
      expect(reversed.error, PriceRangeError.endBeforeStart);

      final badDate = validatePriceDateRange(
        validFrom: '2026-02-30',
        validUntil: '2026-03-10',
      );
      expect(badDate.isValid, isFalse);
      expect(badDate.error, PriceRangeError.invalidDateFormat);
    });
  });

  group('isPriceOutlier (>20% check, K4)', () {
    test('detects missing/extra zero and >20% deviation using integer math', () {
      // K4: last 14.000, new 1.400 -> outlier
      expect(isPriceOutlier(newPricePerKg: 1400, lastPricePerKg: 14000), isTrue);
      // Extra zero: 140.000 -> outlier
      expect(isPriceOutlier(newPricePerKg: 140000, lastPricePerKg: 14000), isTrue);

      // Exact +20% (16.800) and -20% (11.200) are NOT strictly > 20%
      expect(isPriceOutlier(newPricePerKg: 16800, lastPricePerKg: 14000), isFalse);
      expect(isPriceOutlier(newPricePerKg: 11200, lastPricePerKg: 14000), isFalse);

      // Just beyond 20%
      expect(isPriceOutlier(newPricePerKg: 16801, lastPricePerKg: 14000), isTrue);
      expect(isPriceOutlier(newPricePerKg: 11199, lastPricePerKg: 14000), isTrue);

      // No previous price -> not an outlier
      expect(isPriceOutlier(newPricePerKg: 14000, lastPricePerKg: null), isFalse);
    });
  });

  group('findOverlappingPricePlans', () {
    test('returns only plans overlapping date range for same quality & scope', () {
      final existing = [
        _plan(
          id: 'p-overlap',
          locationId: null,
          validFrom: '2026-12-01',
          validUntil: '2026-12-10',
          pricePerKg: 14000,
          createdAt: '2026-12-01T07:00:00Z',
        ),
        _plan(
          id: 'p-non-overlap',
          locationId: null,
          validFrom: '2026-12-18',
          validUntil: '2026-12-25',
          pricePerKg: 14200,
          createdAt: '2026-12-01T07:00:00Z',
        ),
        _plan(
          id: 'p-other-loc',
          locationId: 'loc-yusri',
          validFrom: '2026-12-01',
          validUntil: '2026-12-15',
          pricePerKg: 14300,
          createdAt: '2026-12-01T07:00:00Z',
        ),
      ];

      final overlaps = findOverlappingPricePlans(
        existingPlans: existing,
        qualityId: 'qual-umum',
        locationId: null,
        validFrom: '2026-12-10',
        validUntil: '2026-12-16',
      );

      expect(overlaps.map((p) => p.id), ['p-overlap']);
    });
  });
}
