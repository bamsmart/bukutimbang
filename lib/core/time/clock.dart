import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Injectable clock abstraction so domain logic and tests never depend on
/// `DateTime.now()` directly.
abstract interface class Clock {
  DateTime nowUtc();

  String nowIsoUtc() => nowUtc().toUtc().toIso8601String();
}

/// Calendar date in the phone's own time zone. A receipt weighed at 05:00 WIB
/// belongs to that day, while the UTC date is still yesterday.
extension ClockLocalDay on Clock {
  /// Midnight UTC carrying the LOCAL year, month and day, ready for `YYYY-MM-DD`
  /// formatting and day arithmetic. Not a timestamp.
  DateTime localToday() {
    final local = nowUtc().toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }
}

/// Calendar day (`YYYY-MM-DD`) of a stored UTC timestamp in the phone's time
/// zone. A plain `YYYY-MM-DD` date is returned unchanged.
String localDayOf(String isoOrYmd) {
  if (isoOrYmd.length <= 10) return isoOrYmd;
  final parsed = DateTime.tryParse(isoOrYmd);
  if (parsed == null) return isoOrYmd.substring(0, 10);
  return parsed.toLocal().toIso8601String().substring(0, 10);
}

/// Shows a stored UTC timestamp as `YYYY-MM-DD HH:mm` in the phone's time zone.
String formatLocalTimestamp(String iso) {
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  return parsed
      .toLocal()
      .toIso8601String()
      .substring(0, 16)
      .replaceFirst('T', ' ');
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
