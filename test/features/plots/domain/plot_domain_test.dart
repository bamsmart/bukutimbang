import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:bukutimbang/features/plots/domain/plot_code.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UC-15-T1 & T7: R4_bagi_hasil from docs/contoh-hitungan.json', () {
    test('passes every row of R4_bagi_hasil including K4, K7, K8', () {
      final raw = File('docs/contoh-hitungan.json').readAsStringSync();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final cases = (json['R4_bagi_hasil'] as List).cast<Map<String, dynamic>>();
      expect(cases, hasLength(6));

      for (final c in cases) {
        final input = c['masukan'] as Map<String, dynamic>;
        final expected = c['hasil'] as Map<String, dynamic>;
        final result = calculateShareSplit(
          valueRupiah: input['nilai'] as int,
          ownerShareBp: input['bagian_pemilik_bp'] as int,
        );
        expect(
          result.ownerShareRupiah,
          expected['bagian_pemilik'] as int,
          reason: 'Mismatch owner share for $input',
        );
        expect(
          result.workerShareRupiah,
          expected['bagian_penggarap'] as int,
          reason: 'Mismatch worker share for $input',
        );
      }

      // K4: Self-worked plot (100% owner) with Rp700.000 -> Rp700.000 / Rp0.
      final k4 = calculateShareSplit(
        valueRupiah: 700000,
        ownerShareBp: shareFullOwnerBp,
      );
      expect(k4.ownerShareRupiah, 700000);
      expect(k4.workerShareRupiah, 0);

      // K7: Bagi tiga (3333 -> exact 1/3) with Rp1.330.000 -> Rp443.333 / Rp886.667.
      final k7 = calculateShareSplit(
        valueRupiah: 1330000,
        ownerShareBp: sharePresetThirdBp,
      );
      expect(k7.ownerShareRupiah, 443333);
      expect(k7.workerShareRupiah, 886667);

      // K8: Wage mode (100% owner) with Rp1.330.000 -> Rp1.330.000 / Rp0.
      final k8 = calculateShareSplit(
        valueRupiah: 1330000,
        ownerShareBp: shareFullOwnerBp,
      );
      expect(k8.ownerShareRupiah, 1330000);
      expect(k8.workerShareRupiah, 0);
    });
  });

  group('UC-15-T1: parsing, active share rule selection, and area history', () {
    test('K1: parseHectaresToM2 converts hectares to integer m² without double', () {
      expect(parseHectaresToM2('2'), 20000);
      expect(parseHectaresToM2('1,5'), 15000);
      expect(parseHectaresToM2('0.25'), 2500);
      expect(parseHectaresToM2('0'), isNull);
      expect(parseHectaresToM2('-1'), isNull);
      expect(parseHectaresToM2('abc'), isNull);
      expect(formatM2AsHectares(20000), '2 ha');
      expect(formatM2AsHectares(15000), '1,5 ha');
    });

    test('parsePercentToBp validates 0..100 with up to 2 decimals', () {
      expect(parsePercentToBp('50'), 5000);
      expect(parsePercentToBp('33,33'), 3333);
      expect(parsePercentToBp('100'), 10000);
      expect(parsePercentToBp('0'), 0);
      expect(parsePercentToBp('100.01'), isNull);
      expect(parsePercentToBp('-5'), isNull);
      expect(parsePercentToBp(''), isNull);
    });

    test('K3: unapproved 60% rule does not replace mutually approved 50% rule', () {
      const rules = [
        ShareRule(
          id: 'r-50',
          plotId: 'p1',
          tenancyId: 'g1',
          ownerShareBp: 5000,
          effectiveFromYmd: '2026-01-01',
          ownerApprovedAt: '2026-01-01T00:00:00Z',
          workerApprovedAt: '2026-01-01T01:00:00Z',
          createdAt: '2026-01-01T00:00:00Z',
        ),
        ShareRule(
          id: 'r-60-pending',
          plotId: 'p1',
          tenancyId: 'g1',
          ownerShareBp: 6000,
          effectiveFromYmd: '2026-06-01',
          ownerApprovedAt: '2026-06-01T00:00:00Z',
          workerApprovedAt: null, // Worker has NOT agreed yet!
          createdAt: '2026-06-01T00:00:00Z',
        ),
      ];

      final active = selectActiveShareRule(rules, targetDateYmd: '2026-06-15');
      expect(active?.id, 'r-50');
      expect(active?.ownerShareBp, 5000);
    });

    test('K9: area change in June does not alter May effective area', () {
      const changes = [
        AreaChangeRecord(
          oldAreaM2: 20000,
          newAreaM2: 30000,
          effectiveYearMonth: '2026-06',
          changedAt: '2026-06-05T08:00:00Z',
        ),
      ];

      expect(
        effectiveAreaM2ForMonth(
          currentAreaM2: 30000,
          areaChanges: changes,
          targetYearMonth: '2026-05',
        ),
        20000,
      );
      expect(
        effectiveAreaM2ForMonth(
          currentAreaM2: 30000,
          areaChanges: changes,
          targetYearMonth: '2026-06',
        ),
        30000,
      );
    });
  });

  group('UC-15-T5: random plot code generation', () {
    test('generates 8-10 char random alphanumeric code without plot name or ambiguous chars', () {
      final code1 = generatePlotCode(length: 8, random: Random(1));
      final code2 = generatePlotCode(length: 8, random: Random(2));

      expect(code1.length, 8);
      expect(code1, isNot(equals(code2)));
      expect(RegExp(r'^[2-9A-HJ-NP-Z]{8,10}$').hasMatch(code1), isTrue);
      expect(code1.toLowerCase(), isNot(contains('simpang')));
      expect(code1.toLowerCase(), isNot(contains('kebun')));
    });
  });
}
