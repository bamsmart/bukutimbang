import 'dart:io';

import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/features/expenses/ui/work_rates_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _args = AddExpenseArgs(
  plotId: 'p1',
  plotShareOwnerBp: 5000,
  isOwner: true,
  actorAccountId: 'acc-1',
  deviceCode: 'OWN1',
);

void main() {
  // 05:00 on the phone. In WIB the UTC date is still 30 December.
  final dawn = DateTime(2026, 12, 31, 5).toUtc();

  for (final (name, screen) in <(String, Widget)>[
    ('expense', const AddExpenseScreen(args: _args)),
    ('work rate', const AddWorkRateScreen(args: _args)),
  ]) {
    testWidgets('$name form starts on the phone date at dawn', (tester) async {
      tester.view.physicalSize = const Size(1200, 6000);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clockProvider.overrideWithValue(FixedClock(dawn))],
          child: MaterialApp(
            locale: const Locale('id'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (screen is AddExpenseScreen) {
        await tester.tap(find.byKey(const Key('expense_category_pupuk')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('expense_amount_field')),
          '150000',
        );
        for (final key in ['expense_next_button', 'expense_more_button']) {
          await tester.tap(find.byKey(Key(key)));
          await tester.pumpAndSettle();
        }
      }
      final dates = tester
          .widgetList<AppDateField>(find.byType(AppDateField))
          .map((field) => field.controller.text);
      expect(dates, contains('2026-12-31'));
    });
  }

  test('a stored moment belongs to the phone date, a plain date stays', () {
    expect(localDayOf(dawn.toIso8601String()), '2026-12-31');
    expect(localDayOf('2026-12-31'), '2026-12-31');
    expect(localDayOf(''), '');
  });

  testWidgets('closing the calendar does not bring the keyboard back', (
    tester,
  ) async {
    final date = TextEditingController(text: '2026-12-31');
    addTearDown(date.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clockProvider.overrideWithValue(FixedClock(dawn))],
        child: MaterialApp(
          locale: const Locale('id'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Column(
              children: [
                const TextField(),
                AppDateField(controller: date, label: 'Tanggal'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.byType(AppDateField));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pakai'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  // formatYmdUtc converts back to UTC, so toLocal() inside it has no effect.
  // This holds in every time zone, unlike the screen tests above.
  test('no screen formats today through formatYmdUtc(...toLocal())', () {
    final pattern = RegExp(r'formatYmdUtc\([^;]*?toLocal\(\)');
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            pattern.hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(offenders, isEmpty);
  });
}
