import 'dart:math';

import 'package:bukutimbang/core/identity/device_code.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UuidIdGenerator produces valid UUID v4 strings', () {
    const gen = UuidIdGenerator();
    final id1 = gen.nextId();
    final id2 = gen.nextId();

    final uuidV4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    expect(uuidV4.hasMatch(id1), isTrue);
    expect(uuidV4.hasMatch(id2), isTrue);
    expect(id1, isNot(id2));
  });

  test('SequenceIdGenerator and deviceCodeProvider can be overridden in tests', () {
    final container = ProviderContainer(
      overrides: [
        idGeneratorProvider.overrideWithValue(SequenceIdGenerator()),
        deviceCodeProvider.overrideWithValue('K7QD'),
      ],
    );
    addTearDown(container.dispose);

    final idGen = container.read(idGeneratorProvider);
    expect(idGen.nextId(), '00000000-0000-4000-8000-000000000001');
    expect(idGen.nextId(), '00000000-0000-4000-8000-000000000002');
    expect(container.read(deviceCodeProvider), 'K7QD');
  });

  test('generateDeviceCode produces valid 4-character alphanumeric codes', () {
    final code = generateDeviceCode(Random(42));
    expect(code.length, 4);
    expect(isValidDeviceCode(code), isTrue);
    expect(isValidDeviceCode('abc1'), isFalse);
    expect(isValidDeviceCode('AB1'), isFalse);
    expect(isValidDeviceCode('AB123'), isFalse);
  });
}
