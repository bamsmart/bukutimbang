import 'dart:math' as math;

import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/app/home_screen.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = math.max(a.computeLuminance(), b.computeLuminance());
  final l2 = math.min(a.computeLuminance(), b.computeLuminance());
  return (l1 + 0.05) / (l2 + 0.05);
}

void main() {
  testWidgets('app opens on sign-in screen without counter template', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: BukuTimbangApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('BukuTimbang'), findsOneWidget);
    expect(find.byKey(const Key('sign_in_google_button')), findsOneWidget);
    expect(find.byIcon(Icons.add), findsNothing);

    final buttonSize = tester.getSize(
      find.byKey(const Key('sign_in_google_button')),
    );
    expect(
      buttonSize.height,
      greaterThanOrEqualTo(AppTheme.primaryButtonMinHeight),
    );
  });

  test('light theme provides high contrast for outdoor readability', () {
    final theme = AppTheme.light();
    final scheme = theme.colorScheme;

    expect(scheme.brightness, Brightness.light);
    expect(
      _contrastRatio(scheme.onSurface, scheme.surface),
      greaterThanOrEqualTo(7.0),
    );
    expect(
      _contrastRatio(scheme.onPrimary, scheme.primary),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(scheme.onError, scheme.error),
      greaterThanOrEqualTo(4.5),
    );
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets(
      'sample screen stays intact at ${scale}x system font scale',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HomeScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final numberFinder = find.byKey(const Key('sample_weight_number'));
        final buttonFinder = find.byKey(const Key('primary_start_button'));

        await tester.ensureVisible(numberFinder);
        final numberRect = tester.getRect(numberFinder);
        expect(numberRect.left, greaterThanOrEqualTo(0));
        expect(numberRect.right, lessThanOrEqualTo(360));

        await tester.ensureVisible(buttonFinder);
        await tester.pumpAndSettle();
        final buttonRect = tester.getRect(buttonFinder);
        expect(buttonRect.left, greaterThanOrEqualTo(0));
        expect(buttonRect.right, lessThanOrEqualTo(360));
        expect(
          buttonRect.height,
          greaterThanOrEqualTo(AppTheme.primaryButtonMinHeight),
        );
      },
    );
  }
}
