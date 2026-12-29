import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Injectable clock abstraction so domain logic and tests never depend on
/// `DateTime.now()` directly.
abstract interface class Clock {
  DateTime nowUtc();

  String nowIsoUtc() => nowUtc().toUtc().toIso8601String();
}

/// Real device clock returning UTC timestamps.
class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime nowUtc() => DateTime.now().toUtc();

  @override
  String nowIsoUtc() => nowUtc().toIso8601String();
}

/// Deterministic clock for unit and widget tests.
class FixedClock implements Clock {
  DateTime _current;

  FixedClock(DateTime initial) : _current = initial.toUtc();

  @override
  DateTime nowUtc() => _current;

  @override
  String nowIsoUtc() => _current.toIso8601String();

  void advance(Duration delta) {
    _current = _current.add(delta);
  }

  void set(DateTime value) {
    _current = value.toUtc();
  }
}

final clockProvider = Provider<Clock>((ref) => const SystemClock());
