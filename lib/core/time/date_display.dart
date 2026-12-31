import 'package:intl/intl.dart';

/// Shows a stored `YYYY-MM-DD` date the way people say it, for example
/// `10 Januari 2027`. Returns [ymd] unchanged when it cannot be read.
///
/// Month names come from `flutter_localizations`, so call this from widgets
/// under a localized `MaterialApp`.
String formatDateForPeople(String ymd) {
  final parsed = DateTime.tryParse(ymd.trim());
  if (parsed == null) return ymd;
  return DateFormat('d MMMM y', 'id').format(parsed);
}

/// Shows the local date of a stored UTC moment, for example `10 Januari 2027`.
String formatMomentForPeople(String isoUtc) {
  final parsed = DateTime.tryParse(isoUtc.trim());
  if (parsed == null) return isoUtc;
  return DateFormat('d MMMM y', 'id').format(parsed.toLocal());
}

/// Whole calendar days from [today] to [ymd]. Negative when [ymd] has passed,
/// null when [ymd] cannot be read.
int? calendarDaysUntil(String ymd, DateTime today) {
  final parsed = DateTime.tryParse(ymd.trim());
  if (parsed == null) return null;
  return DateTime.utc(parsed.year, parsed.month, parsed.day)
      .difference(DateTime.utc(today.year, today.month, today.day))
      .inDays;
}
