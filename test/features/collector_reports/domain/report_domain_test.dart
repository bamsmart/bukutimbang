import 'package:bukutimbang/features/collector_reports/domain/report_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UC-14 domain helpers', () {
    test('K3: 95 kg senilai Rp1.330.000 -> harga rata-rata Rp14.000/kg', () {
      final avg = calculateWeightedAveragePricePerKg(
        sumTimbanganValuesRupiah: 1330000,
        sumTimbanganNettoGram: 95000,
      );
      expect(avg, 14000);
    });

    test('weighted average uses half-up integer rounding without double', () {
      // 1 kg @ Rp14.000 + 2 kg @ Rp14.001 => 42.002 / 3 = 14.000,666... -> 14.001
      expect(
        calculateWeightedAveragePricePerKg(
          sumTimbanganValuesRupiah: 42002,
          sumTimbanganNettoGram: 3000,
        ),
        14001,
      );
      expect(
        calculateWeightedAveragePricePerKg(
          sumTimbanganValuesRupiah: 0,
          sumTimbanganNettoGram: 0,
        ),
        isNull,
      );
    });

    test('UC-14-T3: segmentNonEmptyChartIndices leaves empty months disconnected', () {
      const points = [
        MonthlyChartPoint(yearMonth: '2026-07', nettoGram: 50000, averagePricePerKg: 13000),
        MonthlyChartPoint(yearMonth: '2026-08', nettoGram: 60000, averagePricePerKg: 13500),
        MonthlyChartPoint(yearMonth: '2026-09'), // Empty month gap!
        MonthlyChartPoint(yearMonth: '2026-10', nettoGram: 95000, averagePricePerKg: 14000),
        MonthlyChartPoint(yearMonth: '2026-11'), // Empty month gap!
        MonthlyChartPoint(yearMonth: '2026-12', nettoGram: 40000, averagePricePerKg: 14500),
      ];

      expect(points[2].hasData, isFalse);
      expect(points[4].hasData, isFalse);
      expect(segmentNonEmptyChartIndices(points), [
        [0, 1],
        [3],
        [5],
      ]);
    });

    test('recentYearMonths wraps across year boundaries cleanly', () {
      final months = recentYearMonths(
        endUtc: DateTime.utc(2026, 2, 15),
        count: 4,
      );
      expect(months, ['2025-11', '2025-12', '2026-01', '2026-02']);
    });
  });
}
