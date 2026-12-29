import 'package:bukutimbang/core/weight/weight.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatKg', () {
    test('formats zero and whole kilograms', () {
      expect(formatKg(0), '0 kg');
      expect(formatKg(1000), '1 kg');
      expect(formatKg(40000), '40 kg');
      expect(formatKg(1140000), '1.140 kg');
    });

    test('formats fractional kilograms with Indonesian decimal comma', () {
      expect(formatKg(500), '0,5 kg');
      expect(formatKg(50), '0,05 kg');
      expect(formatKg(5), '0,005 kg');
      expect(formatKg(52400), '52,4 kg');
      expect(formatKg(49780), '49,78 kg');
      expect(formatKg(49785), '49,785 kg');
    });

    test('formats negative weights and supports omitting unit', () {
      expect(formatKg(-2500), '-2,5 kg');
      expect(formatKg(125500, withUnit: false), '125,5');
    });
  });

  group('UC-08-T1 & K5: parseKgToGram', () {
    test('parses Indonesian decimal comma, short dot decimal, and 3-digit thousands dot without double', () {
      expect(parseKgToGram('52,4'), 52400);
      expect(parseKgToGram('52.4'), 52400);
      expect(parseKgToGram('0,05'), 50);
      expect(parseKgToGram('1.250'), 1250000);
      expect(parseKgToGram('1.250,5'), 1250500);
      expect(parseKgToGram('1.250.000'), 1250000000);
      expect(parseKgToGram('100'), 100000);
      expect(parseKgToGram('0'), 0);
    });

    test('returns null for empty, negative, letters, or malformed inputs', () {
      expect(parseKgToGram(''), isNull);
      expect(parseKgToGram('   '), isNull);
      expect(parseKgToGram('abc'), isNull);
      expect(parseKgToGram('12,5a'), isNull);
      expect(parseKgToGram('-5'), isNull);
      expect(parseKgToGram('1,2,3'), isNull);
      expect(parseKgToGram('1.2.3'), isNull);
    });
  });
}
