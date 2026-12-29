import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/calculation_examples.dart';

void main() {
  group('UC-08-T2 & T9: calculateWeighing & calculateReceiptTotals (R3)', () {
    test('all R2_R3_timbangan and R3_total_nota examples pass', () {
      final examples = CalculationExamples.load();

      for (final ex in examples.group('R2_R3_timbangan')) {
        final name = ex['nama'] as String;
        final input = Map<String, dynamic>.from(ex['masukan'] as Map);
        final expected = Map<String, dynamic>.from(ex['hasil'] as Map);

        final deductions = (input['potongan'] as List).map((raw) {
          final m = Map<String, dynamic>.from(raw as Map);
          return DeductionInput(
            name: m['nama'] as String,
            method: DeductionMethod.fromDbValue(m['cara'] as String),
            value: m['nilai'] as int,
          );
        }).toList();

        final result = calculateWeighing(
          brutoGram: input['bruto_gram'] as int,
          taraGram: input['tara_gram'] as int,
          sackCount: input['jumlah_karung'] as int,
          deductions: deductions,
          roundingGram: input['pembulatan_gram'] as int,
          pricePerKg: input['harga_per_kg'] as int,
        );

        expect(result.nettoGram, expected['netto_gram'], reason: name);
        expect(result.deductionGram, expected['potongan_gram'], reason: name);
        expect(result.valueRupiah, expected['nilai'], reason: name);
      }

      for (final ex in examples.group('R3_total_nota')) {
        final name = ex['nama'] as String;
        final values = (ex['nilai'] as List).cast<int>();
        final adj = (ex['penyesuaian'] as int?) ?? 0;
        final expectedTotal = ex['total'] as int;

        final totals = calculateReceiptTotals(
          itemNettoGrams: List.filled(values.length, 10000),
          itemValuesRupiah: values,
          adjustmentRupiah: adj,
          adjustmentNote: adj != 0 ? 'Ongkos angkut' : null,
        );
        expect(totals.totalRupiah, expectedTotal, reason: name);
      }
    });

    test('K1 & K6: 52,4 kg + 47,6 kg at Rp14.000 (5% air) = 95 kg / Rp1.330.000; -Rp19.000 = Rp1.311.000', () {
      const air5 = [
        DeductionInput(name: 'Air', method: DeductionMethod.percent, value: 500),
      ];
      final w1 = calculateWeighing(
        brutoGram: 52400,
        taraGram: 0,
        sackCount: 0,
        deductions: air5,
        pricePerKg: 14000,
      );
      final w2 = calculateWeighing(
        brutoGram: 47600,
        taraGram: 0,
        sackCount: 0,
        deductions: air5,
        pricePerKg: 14000,
      );

      final totals = calculateReceiptTotals(
        itemNettoGrams: [w1.nettoGram, w2.nettoGram],
        itemValuesRupiah: [w1.valueRupiah, w2.valueRupiah],
      );
      expect(totals.totalNettoGram, 95000);
      expect(totals.totalRupiah, 1330000);

      final withTransport = calculateReceiptTotals(
        itemNettoGrams: [w1.nettoGram, w2.nettoGram],
        itemValuesRupiah: [w1.valueRupiah, w2.valueRupiah],
        adjustmentRupiah: -19000,
        adjustmentNote: 'Ongkos angkut',
      );
      expect(withTransport.totalRupiah, 1311000);
    });

    test('UC-08-T9: rejects non-zero adjustment without note and total < 0', () {
      expect(
        () => calculateReceiptTotals(
          itemNettoGrams: const [50000],
          itemValuesRupiah: const [700000],
          adjustmentRupiah: -19000,
          adjustmentNote: '   ',
        ),
        throwsArgumentError,
      );

      expect(
        () => calculateReceiptTotals(
          itemNettoGrams: const [10000],
          itemValuesRupiah: const [140000],
          adjustmentRupiah: -200000,
          adjustmentNote: 'Ongkos',
        ),
        throwsArgumentError,
      );
    });
  });

  group('UC-08-T6: unusual weight (3x median) & rapid duplicate check', () {
    test('K4: skips when < 3 history rows; flags > 3x median when >= 3 rows', () {
      expect(
        isUnusualWeight(
          candidateGram: 524000,
          recentWeightsGram: const [50000, 52000],
        ),
        isFalse,
      );

      // Median of [48000, 50000, 52000] = 50000 -> 3x = 150000.
      expect(
        isUnusualWeight(
          candidateGram: 150000,
          recentWeightsGram: const [48000, 50000, 52000],
        ),
        isFalse,
      );
      expect(
        isUnusualWeight(
          candidateGram: 524000,
          recentWeightsGram: const [48000, 50000, 52000],
        ),
        isTrue,
      );
    });

    test('rapid duplicate check triggers for identical weight within 60 seconds', () {
      final t0 = DateTime.utc(2026, 12, 28, 8, 0, 0);
      expect(
        isDuplicateRapidWeighing(
          previousBrutoGram: 50000,
          previousAtUtc: t0,
          nextBrutoGram: 50000,
          nextAtUtc: t0.add(const Duration(seconds: 45)),
        ),
        isTrue,
      );
      expect(
        isDuplicateRapidWeighing(
          previousBrutoGram: 50000,
          previousAtUtc: t0,
          nextBrutoGram: 50000,
          nextAtUtc: t0.add(const Duration(seconds: 61)),
        ),
        isFalse,
      );
    });
  });

  group('UC-08-T10: backdated date & K7 duplicate device detection', () {
    test('accepts event date up to 30 days back and rejects >30 days or future', () {
      expect(
        isValidBackdatedEventDate(
          eventDateYmd: '2026-12-28',
          todayYmd: '2026-12-28',
        ),
        isTrue,
      );
      expect(
        isValidBackdatedEventDate(
          eventDateYmd: '2026-11-28',
          todayYmd: '2026-12-28',
        ),
        isTrue,
      );
      expect(
        isValidBackdatedEventDate(
          eventDateYmd: '2026-11-27',
          todayYmd: '2026-12-28',
        ),
        isFalse,
      );
      expect(
        isValidBackdatedEventDate(
          eventDateYmd: '2026-12-29',
          todayYmd: '2026-12-28',
        ),
        isFalse,
      );
    });

    test('K7: flags same member + date + netto from two different device codes', () {
      final flagged = findDuplicateDeviceReceiptIds(const [
        DuplicateSubmissionCandidate(
          receiptId: 'n1',
          memberId: 'mem-darto',
          sessionDateYmd: '2026-12-28',
          totalNettoGram: 95000,
          deviceCode: 'AAAA',
        ),
        DuplicateSubmissionCandidate(
          receiptId: 'n2',
          memberId: 'mem-darto',
          sessionDateYmd: '2026-12-28',
          totalNettoGram: 95000,
          deviceCode: 'BBBB',
        ),
        DuplicateSubmissionCandidate(
          receiptId: 'n3',
          memberId: 'mem-darto',
          sessionDateYmd: '2026-12-28',
          totalNettoGram: 40000,
          deviceCode: 'AAAA',
        ),
      ]);

      expect(flagged, {'n1', 'n2'});
    });
  });
}
