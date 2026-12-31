import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) => ProviderScope(
  overrides: [
    clockProvider.overrideWithValue(FixedClock(DateTime.utc(2027, 1, 5, 4))),
  ],
  child: MaterialApp(
    locale: const Locale('id'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  ),
);

void main() {
  const key = Key('date');

  testWidgets('picks from the calendar and stores YYYY-MM-DD', (tester) async {
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    var changes = 0;
    await tester.pumpWidget(
      _wrap(
        AppDateField(
          key: key,
          controller: ctrl,
          label: 'Tanggal',
          onChanged: () => changes++,
        ),
      ),
    );
    expect(find.text('Pilih tanggal'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);

    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pakai'));
    await tester.pumpAndSettle();

    expect(ctrl.text, '2027-01-10');
    expect(find.text('10 Januari 2027'), findsOneWidget);
    expect(changes, 1);
  });

  testWidgets('cancel keeps the date and clear empties it', (tester) async {
    final ctrl = TextEditingController(text: '2010-03-02');
    addTearDown(ctrl.dispose);
    await tester.pumpWidget(
      _wrap(
        AppDateField(
          key: key,
          controller: ctrl,
          label: 'Tanggal',
          canClear: true,
        ),
      ),
    );
    await tester.tap(find.text('2 Maret 2010'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(ctrl.text, '2010-03-02');

    await tester.tap(find.byTooltip('Kosongkan tanggal'));
    await tester.pumpAndSettle();
    expect(ctrl.text, isEmpty);
    expect(find.text('Pilih tanggal'), findsOneWidget);
  });

  testWidgets('disabled field does not open the calendar', (tester) async {
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await tester.pumpWidget(
      _wrap(
        AppDateField(
          key: key,
          controller: ctrl,
          label: 'Tanggal',
          enabled: false,
        ),
      ),
    );
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    expect(find.text('Pakai'), findsNothing);
  });

  test('calendarDaysUntil counts calendar days and tolerates bad input', () {
    final today = DateTime(2027, 1, 5, 23, 59);
    expect(calendarDaysUntil('2027-01-05', today), 0);
    expect(calendarDaysUntil('2027-01-06', today), 1);
    expect(calendarDaysUntil('2027-01-02', today), -3);
    expect(calendarDaysUntil('bukan tanggal', today), isNull);
  });
}
