import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sets an [AppDateField] as if [ymd] was picked, without driving the calendar
/// month by month. The calendar itself is covered by `app_date_field_test.dart`.
Future<void> setDateField(WidgetTester tester, Finder field, String ymd) async {
  final widget = tester.widget<AppDateField>(field);
  widget.controller.text = ymd;
  widget.onChanged?.call();
  await tester.pump();
}
