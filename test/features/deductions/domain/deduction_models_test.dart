import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/calculation_examples.dart';

DeductionRule _rule({
  required String id,
  String businessId = 'biz-1',
  String? locationId,
  String? qualityId,
  String? memberId,
  required String name,
  DeductionMethod method = DeductionMethod.percent,
  required int value,
  String validFrom = '2026-12-01',
  String? validUntil,
  String createdAt = '2026-12-01T08:00:00Z',
}) {
  return DeductionRule(
    id: id,
    businessId: businessId,
    locationId: locationId,
    qualityId: qualityId,
    memberId: memberId,
    name: name,
    method: method,
    value: value,
    validFrom: validFrom,
    validUntil: validUntil,
    createdAt: createdAt,
  );
}

void main() {
  group('UC-07-T1: calculateDeductions (HitungPotongan R1 & R2)', () {
    test('all R2_R3_timbangan examples in docs/contoh-hitungan.json pass', () {
      final examples = CalculationExamples.load().group('R2_R3_timbangan');
      expect(examples, isNotEmpty);

      for (final example in examples) {
        final name = example['nama'] as String;
        final input = Map<String, dynamic>.from(example['masukan'] as Map);
        final expected = Map<String, dynamic>.from(example['hasil'] as Map);

        final deductions = (input['potongan'] as List).map((raw) {
          final m = Map<String, dynamic>.from(raw as Map);
          return DeductionInput(
            name: m['nama'] as String,
            method: DeductionMethod.fromDbValue(m['cara'] as String),
            value: m['nilai'] as int,
          );
        }).toList();

        final result = calculateDeductions(
          brutoGram: input['bruto_gram'] as int,
          taraGram: input['tara_gram'] as int,
          sackCount: input['jumlah_karung'] as int,
          deductions: deductions,
          roundingGram: input['pembulatan_gram'] as int,
        );

        final expectedDetails = (expected['potongan_rinci_gram'] as List)
            .cast<int>();
        expect(
          result.items.map((e) => e.resultGram).toList(),
          expectedDetails,
          reason: 'potongan_rinci_gram mismatch for "$name"',
        );
        expect(
          result.totalDeductionGram,
          expected['potongan_gram'] as int,
          reason: 'potongan_gram mismatch for "$name"',
        );
        expect(
          result.nettoGram,
          expected['netto_gram'] as int,
          reason: 'netto_gram mismatch for "$name"',
        );

        // Verify R3 nilai consistency for each example too.
        final nilai = roundHalfUp(
          result.nettoGram * (input['harga_per_kg'] as int),
          1000,
        );
        expect(
          nilai,
          expected['nilai'] as int,
          reason: 'nilai mismatch for "$name"',
        );
      }
    });

    test('K1: 100 kg with 5% Air and 0.5 kg/sack x 2 sacks -> 6 kg deduction, 94 kg netto', () {
      final result = calculateDeductions(
        brutoGram: 100000,
        taraGram: 0,
        sackCount: 2,
        deductions: const [
          DeductionInput(
            name: 'Air',
            method: DeductionMethod.percent,
            value: 500,
          ),
          DeductionInput(
            name: 'Karung',
            method: DeductionMethod.gramPerSack,
            value: 500,
          ),
        ],
      );
      expect(result.totalDeductionGram, 6000);
      expect(result.nettoGram, 94000);
    });

    test('rejects tara >= bruto and deduction > weight after tare', () {
      expect(
        () => calculateDeductions(
          brutoGram: 50000,
          taraGram: 50000,
          sackCount: 0,
          deductions: const [],
        ),
        throwsArgumentError,
      );

      expect(
        () => calculateDeductions(
          brutoGram: 50000,
          taraGram: 0,
          sackCount: 0,
          deductions: const [
            DeductionInput(
              name: 'Berlebih',
              method: DeductionMethod.gramPerWeighing,
              value: 60000,
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('exceedsMaxDeductionLimit checks combined deduction against basis points', () {
      // 15% max limit (1500 bp) on 100 kg = 15.000 g max.
      expect(
        exceedsMaxDeductionLimit(
          totalDeductionGram: 15000,
          weightAfterTareGram: 100000,
          maxDeductionBp: 1500,
        ),
        isFalse,
      );
      expect(
        exceedsMaxDeductionLimit(
          totalDeductionGram: 15001,
          weightAfterTareGram: 100000,
          maxDeductionBp: 1500,
        ),
        isTrue,
      );
    });
  });

  group('UC-07-T2: selectDeductionRules (4-level specificity, dates, duplicates)', () {
    test('K2 & 4-level priority: member > quality > location > business', () {
      final rules = [
        _rule(id: 'r-biz', name: 'Air', value: 500),
        _rule(id: 'r-loc', name: 'Air', locationId: 'loc-1', value: 450),
        _rule(id: 'r-qual', name: 'Air', qualityId: 'qual-1', value: 400),
        _rule(id: 'r-mem', name: 'Air', memberId: 'mem-budi', value: 300),
        // Separate deduction name ("Karung") at business level still applies!
        _rule(
          id: 'r-karung',
          name: 'Karung',
          method: DeductionMethod.gramPerSack,
          value: 500,
        ),
      ];

      // Member Pak Budi gets 3% Air + Karung.
      final forBudi = selectDeductionRules(
        rules: rules,
        businessId: 'biz-1',
        dateYmd: '2026-12-28',
        locationId: 'loc-1',
        qualityId: 'qual-1',
        memberId: 'mem-budi',
      );
      expect(forBudi.map((r) => r.id).toSet(), {'r-mem', 'r-karung'});

      // Another member at qual-1 + loc-1 gets quality-level 4% Air.
      final forQual = selectDeductionRules(
        rules: rules,
        businessId: 'biz-1',
        dateYmd: '2026-12-28',
        locationId: 'loc-1',
        qualityId: 'qual-1',
        memberId: 'mem-other',
      );
      expect(forQual.map((r) => r.id).toSet(), {'r-qual', 'r-karung'});

      // Different quality at loc-1 gets location-level 4.5% Air.
      final forLoc = selectDeductionRules(
        rules: rules,
        businessId: 'biz-1',
        dateYmd: '2026-12-28',
        locationId: 'loc-1',
        qualityId: 'qual-other',
        memberId: 'mem-other',
      );
      expect(forLoc.map((r) => r.id).toSet(), {'r-loc', 'r-karung'});

      // Different location & quality falls back to business-level 5% Air.
      final forBiz = selectDeductionRules(
        rules: rules,
        businessId: 'biz-1',
        dateYmd: '2026-12-28',
        locationId: 'loc-other',
        qualityId: 'qual-other',
        memberId: 'mem-other',
      );
      expect(forBiz.map((r) => r.id).toSet(), {'r-biz', 'r-karung'});
    });

    test('respects effective date range and breaks ties by latest validFrom then createdAt', () {
      final rules = [
        _rule(
          id: 'r-old',
          name: 'Air',
          value: 500,
          validFrom: '2026-12-01',
          validUntil: '2026-12-19',
          createdAt: '2026-12-01T08:00:00Z',
        ),
        _rule(
          id: 'r-new-1',
          name: 'Air',
          value: 600,
          validFrom: '2026-12-20',
          createdAt: '2026-12-20T08:00:00Z',
        ),
        _rule(
          id: 'r-new-2',
          name: 'Air',
          value: 650,
          validFrom: '2026-12-20',
          createdAt: '2026-12-20T09:00:00Z',
        ),
        _rule(
          id: 'r-future',
          name: 'Air',
          value: 700,
          validFrom: '2027-01-01',
          createdAt: '2026-12-28T08:00:00Z',
        ),
      ];

      final onDec15 = selectDeductionRules(
        rules: rules,
        businessId: 'biz-1',
        dateYmd: '2026-12-15',
      );
      expect(onDec15.single.id, 'r-old');

      // Duplicate validFrom on Dec 20 -> latest createdAt wins.
      final onDec28 = selectDeductionRules(
        rules: rules,
        businessId: 'biz-1',
        dateYmd: '2026-12-28',
      );
      expect(onDec28.single.id, 'r-new-2');

      // On Jan 1, r-future has latest validFrom -> wins.
      final onJan1 = selectDeductionRules(
        rules: rules,
        businessId: 'biz-1',
        dateYmd: '2027-01-01',
      );
      expect(onJan1.single.id, 'r-future');
    });
  });
}
