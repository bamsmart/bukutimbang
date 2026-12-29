import 'dart:io';

import 'package:bukutimbang/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('roundHalfUp', () {
    test('handles zero', () {
      expect(roundHalfUp(0, 1), 0);
      expect(roundHalfUp(0, 1000), 0);
      expect(roundHalfUp(0, 10000), 0);
    });

    test('rounds exact halves up', () {
      expect(roundHalfUp(1, 2), 1);
      expect(roundHalfUp(3, 2), 2);
      expect(roundHalfUp(5, 2), 3);
      expect(roundHalfUp(500, 1000), 1);
      expect(roundHalfUp(1500, 1000), 2);
      expect(roundHalfUp(1330001 * 5000, 10000), 665001);
    });

    test('rounds below half down and above half up', () {
      expect(roundHalfUp(1, 4), 0);
      expect(roundHalfUp(2, 4), 1);
      expect(roundHalfUp(3, 4), 1);
      expect(roundHalfUp(1000000, 3), 333333);
      expect(roundHalfUp(2000000, 3), 666667);
    });

    test('handles negative numerators symmetrically', () {
      expect(roundHalfUp(-1, 2), -1);
      expect(roundHalfUp(-1, 4), 0);
      expect(roundHalfUp(-3, 4), -1);
    });

    test('handles very large integers without overflow', () {
      const large = 4000000000000000000; // 4 * 10^18
      expect(roundHalfUp(large, 2), 2000000000000000000);
      expect(roundHalfUp(large + 1, 2), 2000000000000000001);
      expect(roundHalfUp(large, 3), 1333333333333333333);
      expect(roundHalfUp(large + 2, 3), 1333333333333333334);
    });

    test('throws on non-positive denominator', () {
      expect(() => roundHalfUp(10, 0), throwsArgumentError);
      expect(() => roundHalfUp(10, -5), throwsArgumentError);
    });
  });

  group('formatRupiah', () {
    test('formats zero, positive, negative, and large amounts', () {
      expect(formatRupiah(0), 'Rp0');
      expect(formatRupiah(500), 'Rp500');
      expect(formatRupiah(150000), 'Rp150.000');
      expect(formatRupiah(1330000), 'Rp1.330.000');
      expect(formatRupiah(-19000), '-Rp19.000');
      expect(formatRupiah(9000000000000), 'Rp9.000.000.000.000');
    });
  });

  test('money and weight source files do not use double', () {
    final moneySource = File('lib/core/money/money.dart').readAsStringSync();
    final weightSource = File('lib/core/weight/weight.dart').readAsStringSync();
    final doubleToken = RegExp(r'\bdouble\b');

    // Ignore doc comments when checking for double usage.
    String stripComments(String src) => src
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('//'))
        .join('\n');

    expect(doubleToken.hasMatch(stripComments(moneySource)), isFalse);
    expect(doubleToken.hasMatch(stripComments(weightSource)), isFalse);
  });
}
