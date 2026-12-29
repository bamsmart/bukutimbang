import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_cards.dart';
import 'package:bukutimbang/app/widgets/app_motion.dart';
import 'package:bukutimbang/app/widgets/visible_route_builder.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppTheme.light configures Geist font, tabular figures, and M3 polish', () {
    final theme = AppTheme.light();

    expect(theme.textTheme.titleLarge?.fontFamily, AppTheme.fontFamily);
    expect(theme.textTheme.bodyLarge?.fontFamily, AppTheme.fontFamily);
    expect(
      AppTheme.weightNumberStyle.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    expect(
      theme.textTheme.bodyLarge?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    expect(theme.snackBarTheme.behavior, SnackBarBehavior.floating);

    final border = theme.inputDecorationTheme.border as OutlineInputBorder;
    expect(border.borderRadius, BorderRadius.circular(AppTheme.buttonRadius));
  });

  testWidgets(
    'AppSurfaceCard provides real Material ancestor for RadioListTile on colored background',
    (tester) async {
      String selected = 'a';
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return AppSurfaceCard(
                  backgroundColor: AppTheme.warningBackgroundColor,
                  borderRadius: 14,
                  shadows: const [],
                  child: RadioGroup<String>(
                    groupValue: selected,
                    onChanged: (v) {
                      if (v != null) setState(() => selected = v);
                    },
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RadioListTile<String>(
                          key: Key('opt_a'),
                          value: 'a',
                          title: Text('Option A'),
                        ),
                        RadioListTile<String>(
                          key: Key('opt_b'),
                          value: 'b',
                          title: Text('Option B'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('opt_b')));
      await tester.pumpAndSettle();

      expect(selected, 'b');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('AppPressable triggers onTap and settles cleanly', (
    tester,
  ) async {
    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AppPressable(
            key: const Key('pressable_card'),
            onTap: () => tapped++,
            child: const AppSurfaceCard(
              child: Text('Tap me'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('pressable_card')));
    await tester.pumpAndSettle();

    expect(tapped, 1);
  });

  testWidgets(
    'VisibleRouteBuilder skips rebuilds while covered and refreshes on pop',
    (tester) async {
      final counter = ValueNotifier<int>(0);
      addTearDown(counter.dispose);

      var builds = 0;
      late BuildContext rootContext;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) {
              rootContext = context;
              return Scaffold(
                body: VisibleRouteBuilder(
                  listenable: counter,
                  builder: (_) {
                    builds++;
                    return Text('count:${counter.value}');
                  },
                ),
              );
            },
          ),
        ),
      );

      expect(find.text('count:0'), findsOneWidget);
      final initialBuilds = builds;

      // Push an opaque route over the home screen.
      Navigator.of(rootContext).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('top')),
        ),
      );
      await tester.pumpAndSettle();
      final buildsWhileCoveredStart = builds;

      // Updates while covered should NOT rebuild the hidden route.
      counter.value = 1;
      counter.value = 2;
      await tester.pump();
      expect(builds, buildsWhileCoveredStart);
      expect(builds, greaterThanOrEqualTo(initialBuilds));

      // Popping brings the route back to top and shows the latest value.
      Navigator.of(rootContext).pop();
      await tester.pumpAndSettle();
      expect(find.text('count:2'), findsOneWidget);
      expect(builds, greaterThan(buildsWhileCoveredStart));
    },
  );
}
