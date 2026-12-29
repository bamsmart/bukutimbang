import 'dart:io';

import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

void main() {
  setUpAll(() async {
    Intl.defaultLocale = 'id_ID';
    await initializeDateFormatting('id_ID');
  });

  test('l10n.yaml points template-arb-file to app_id.arb', () {
    final content = File('l10n.yaml').readAsStringSync();
    expect(content, contains('template-arb-file: app_id.arb'));
    expect(
      AppLocalizations.supportedLocales,
      contains(const Locale('id')),
    );
  });

  testWidgets('app uses Indonesian as the primary locale', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: BukuTimbangApp(),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('BukuTimbang'));
    expect(Localizations.localeOf(context).languageCode, 'id');
  });

  test('dates and rupiah format in Indonesian style', () {
    final date = DateTime(2026, 8, 17);
    final formattedDate = DateFormat.yMMMMd('id_ID').format(date);
    expect(formattedDate, '17 Agustus 2026');

    final formattedRupiah = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    ).format(150000);
    expect(formattedRupiah, 'Rp150.000');
  });
}
