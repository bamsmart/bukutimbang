import 'package:bukutimbang/core/photo/evidence_photo.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Always hands over the same photo and remembers how it was asked.
class FakeEvidencePicker implements EvidencePhotoPicker {
  final List<bool> fromCameraCalls = [];

  @override
  Future<TakenPhoto?> pick({required bool fromCamera}) async {
    fromCameraCalls.add(fromCamera);
    return TakenPhoto(
      localPath: '/photos/${fromCameraCalls.length}.jpg',
      bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
    );
  }
}

/// A smartphone 360 dp wide, the size most workers have.
const Size smallPhone = Size(360, 740);

class ScreenHarness {
  final WidgetTester tester;
  final FakeEvidencePicker picker = FakeEvidencePicker();

  ScreenHarness(this.tester);

  /// Opens [screen] on top of an empty page, so closing it can be checked.
  Future<void> open(
    Widget screen, {
    List<Override> overrides = const [],
    double textScale = 1,
    Size size = const Size(400, 2400),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          evidencePhotoPickerProvider.overrideWithValue(picker),
          evidencePhotoResolverProvider.overrideWithValue((_) async => null),
          clockProvider.overrideWithValue(
            FixedClock(DateTime.utc(2026, 7, 15, 3)),
          ),
          ...overrides,
        ],
        child: MaterialApp(
          navigatorKey: navigator,
          locale: const Locale('id'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const Scaffold(body: Text('halaman awal')),
        ),
      ),
    );
    navigator.currentState!.push<void>(
      MaterialPageRoute(builder: (_) => screen),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(String key) async {
    final target = find.byKey(Key(key));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> type(String key, String text) async {
    await tester.enterText(find.byKey(Key(key)), text);
    await tester.pumpAndSettle();
  }

  String? get error {
    final found = find.byKey(const Key('form_error_text'));
    return found.evaluate().isEmpty
        ? null
        : tester.widget<Text>(found).data;
  }

  /// No overflow, no small main button at 1.3x and 2x text on a small phone.
  Future<void> expectFits(
    Widget Function() screen, {
    List<Override> overrides = const [],
  }) async {
    for (final scale in [1.3, 2.0]) {
      await open(
        screen(),
        overrides: overrides,
        textScale: scale,
        size: smallPhone,
      );
      expect(tester.takeException(), isNull, reason: 'huruf ${scale}x');
      final list = find.byType(Scrollable);
      if (list.evaluate().isNotEmpty) {
        await tester.drag(list.first, const Offset(0, -4000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'huruf ${scale}x');
      }
    }
  }
}
