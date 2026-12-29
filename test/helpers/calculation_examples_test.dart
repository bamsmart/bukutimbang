import 'package:flutter_test/flutter_test.dart';

import 'calculation_examples.dart';

void main() {
  test('loads docs/contoh-hitungan.json and fetches groups by key', () {
    final examples = CalculationExamples.load();

    expect(
      examples.groupKeys,
      containsAll([
        'R2_R3_timbangan',
        'R3_total_nota',
        'R4_bagi_hasil',
        'R5_dua_lahan',
        'R6_batas_potong_utang',
        'R9_penghasilan_bersih',
        'R11_hasil_wajar',
        'R12_capaian',
        'R14_penyelesaian',
        'R15_belum_dijual',
        'R16_poin',
        'R17_tawaran_cicilan',
      ]),
    );

    final r4 = examples.group('R4_bagi_hasil');
    expect(r4, isNotEmpty);
    expect((r4.first['masukan'] as Map)['nilai'], 1330000);
    expect((r4.first['hasil'] as Map)['bagian_pemilik'], 665000);

    expect(() => examples.group('UNKNOWN_KEY'), throwsArgumentError);
  });
}
