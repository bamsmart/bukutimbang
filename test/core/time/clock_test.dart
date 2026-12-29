import 'package:bukutimbang/core/time/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FixedClock provides deterministic UTC time via Riverpod', () {
    final fixed = FixedClock(DateTime.utc(2026, 8, 17, 10, 30, 0));
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(fixed)],
    );
    addTearDown(container.dispose);

    final clock = container.read(clockProvider);
    expect(clock.nowUtc(), DateTime.utc(2026, 8, 17, 10, 30, 0));
    expect(clock.nowIsoUtc(), '2026-08-17T10:30:00.000Z');

    fixed.advance(const Duration(minutes: 15));
    expect(clock.nowIsoUtc(), '2026-08-17T10:45:00.000Z');
  });
}
