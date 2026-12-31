import 'dart:async';

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/garden/ui/record_harvest_screen.dart';
import 'package:bukutimbang/features/garden/ui/record_sale_screen.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Records the arguments of each save and never completes it.
class _Repo implements GardenRepository {
  Map<Symbol, dynamic>? harvest;
  Map<Symbol, dynamic>? sale;

  @override
  Future<int?> getLastDeductionForCollector({
    required String plotId,
    required String collectorName,
  }) async => 2500;

  @override
  Future<({String plotReceiptId, String collectorName, int nettoGram})?>
  findExistingCollectorSaleOnDate({
    required String plotId,
    required String dateYmd,
  }) async => null;

  @override
  dynamic noSuchMethod(Invocation i) {
    if (i.memberName == #recordHarvest) {
      harvest = i.namedArguments;
      return Completer<HarvestRecord>().future;
    }
    if (i.memberName == #recordExternalSale) {
      sale = i.namedArguments;
      return Completer<RecordedExternalSaleResult>().future;
    }
    return super.noSuchMethod(i);
  }
}

class _Camera implements HarvestCameraCapture {
  @override
  Future<CapturedHarvestPhoto?> captureFromCamera() async =>
      const CapturedHarvestPhoto(localPath: '/none/panen.jpg');
}

WorkerTenancyOverview _tenancy(
  String id,
  String name,
  int ownerShareBp, {
  PlotCommodity commodity = PlotCommodity.rubber,
}) => WorkerTenancyOverview(
      plot: Plot(
        id: id,
        ownerAccountId: 'owner',
        name: name,
        commodity: commodity,
        areaM2: 10000,
        alreadyProducing: true,
        maxIdleDays: 14,
        maxRemitDays: 3,
        status: PlotStatus.active,
        createdAt: '2026-01-01T00:00:00Z',
      ),
      tenancy: Tenancy(
        id: 'ten-$id',
        plotId: id,
        workerAccountId: 'worker',
        workerName: 'Budi',
        wageMode: WageMode.shareCrop,
        paymentMethod: SharePaymentMethod.viaWorker,
        startDateYmd: '2026-01-01',
        status: TenancyStatus.active,
        createdAt: '2026-01-01T00:00:00Z',
      ),
      activeRule: ShareRule(
        id: 'rule-$id',
        plotId: id,
        tenancyId: 'ten-$id',
        ownerShareBp: ownerShareBp,
        effectiveFromYmd: '2026-01-01',
        createdAt: '2026-01-01T00:00:00Z',
      ),
    );

final _simpang = _tenancy('simpang', 'Kebun Simpang', 5000);
final _hulu = _tenancy('hulu', 'Kebun Hulu', 4000);

void main() {
  late _Repo repo;
  setUp(() => repo = _Repo());

  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(
            FixedClock(DateTime.utc(2027, 1, 5, 4)),
          ),
          gardenRepositoryProvider.overrideWithValue(repo),
          harvestCameraCaptureProvider.overrideWithValue(_Camera()),
          sessionControllerProvider.overrideWith(
            () => SessionController(
              initialSession: const UserSession(
                accountId: 'worker',
                deviceId: 'd',
                deviceCode: 'W1',
                name: 'Budi',
                activeMode: AppMode.worker,
                consentVersion: '1',
                signedInAt: '2026-05-12T08:00:00Z',
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final target = find.byKey(Key(key));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.enterText(find.byKey(Key(key)), text);
    await tester.pumpAndSettle();
  }

  String? textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data;

  Widget harvest() =>
      RecordHarvestScreen(args: RecordHarvestArgs(tenancy: _simpang));

  Widget sale(List<WorkerTenancyOverview> all) => RecordSaleScreen(
    args: RecordSaleArgs(primaryTenancy: all.first, allActiveTenancies: all),
  );

  group('harvest', () {
    testWidgets('photo then save, with nothing else to fill in', (
      tester,
    ) async {
      await show(tester, harvest());
      expect(find.byType(TextField), findsNothing);
      await tap(tester, 'harvest_capture_photo_button');
      await tap(tester, 'harvest_save_button');
      expect(repo.harvest![#photoPath], '/none/panen.jpg');
      expect(repo.harvest![#state], HarvestState.diKebun);
      expect(repo.harvest![#fieldWeightGram], isNull);
    });

    testWidgets('weight is optional but never dropped silently', (
      tester,
    ) async {
      await show(tester, harvest());
      await tap(tester, 'harvest_capture_photo_button');
      await tap(tester, 'harvest_more_section');
      await type(tester, 'harvest_weight_field', '52,4,1');
      await tap(tester, 'harvest_save_button');
      expect(repo.harvest, isNull);
      expect(find.textContaining('Beratnya belum terbaca'), findsOneWidget);

      await type(tester, 'harvest_weight_field', '52,4');
      await tap(tester, 'harvest_held_switch');
      await tap(tester, 'harvest_save_button');
      expect(repo.harvest![#fieldWeightGram], 52400);
      expect(repo.harvest![#state], HarvestState.ditahan);
    });

    testWidgets('scale photo is offered once a weight is typed (T11)', (
      tester,
    ) async {
      await show(tester, harvest());
      await tap(tester, 'harvest_capture_photo_button');
      await tap(tester, 'harvest_more_section');
      expect(
        find.byKey(const Key('harvest_scale_photo_button')),
        findsNothing,
      );
      await type(tester, 'harvest_weight_field', '52,4');
      await tap(tester, 'harvest_scale_photo_button');
      await tap(tester, 'harvest_save_button');
      expect(repo.harvest![#scalePhotoPath], '/none/panen.jpg');
    });

    testWidgets('broken camera needs a reason (K8)', (tester) async {
      await show(tester, harvest());
      await tap(tester, 'harvest_no_photo_switch');
      await tap(tester, 'harvest_save_button');
      expect(repo.harvest, isNull);
      await type(tester, 'harvest_no_photo_reason_field', 'Kamera rusak');
      await tap(tester, 'harvest_save_button');
      expect(repo.harvest![#lateReason], 'Kamera rusak');
      expect(repo.harvest![#photoPath], isNull);
    });

    testWidgets('lost harvest needs a photo or a story', (tester) async {
      await show(tester, harvest());
      await tap(tester, 'harvest_lost_button');
      await tap(tester, 'harvest_save_button');
      expect(repo.harvest, isNull);
      await type(tester, 'harvest_note_field', 'Dibawa Joko, dirampas');
      await tap(tester, 'harvest_save_button');
      expect(repo.harvest![#state], HarvestState.hilang);
      expect(repo.harvest![#note], 'Dibawa Joko, dirampas');
    });
  });

  group('sale', () {
    Future<void> fillNumbers(WidgetTester tester) async {
      await type(tester, 'sale_collector_field', 'UD Sumber Rejeki');
      await type(tester, 'sale_netto_field', '95');
      await type(tester, 'sale_price_field', '14000');
      await type(tester, 'sale_total_on_receipt_field', '1330000');
    }

    testWidgets('one plot: numbers, check, send', (tester) async {
      await show(tester, sale([_simpang]));
      await fillNumbers(tester);
      expect(find.text('14.000'), findsOneWidget);
      expect(find.byKey(const Key('sale_calculation_match')), findsOneWidget);

      await tap(tester, 'sale_next_button');
      expect(
        textOf(tester, 'sale_summary_text'),
        'UD Sumber Rejeki • 95 kg • 5 Januari 2027',
      );
      // Rp1.330.000 split evenly between worker and owner.
      expect(find.text('Rp665.000'), findsNWidgets(2));

      await tap(tester, 'sale_submit_button');
      expect(repo.sale![#pricePerKg], 14000);
      expect(repo.sale![#totalOnReceiptRupiah], 1330000);
      expect(repo.sale![#adjustmentRupiah], 0);
      expect(repo.sale![#dateYmd], '2027-01-05');
    });

    for (final commodity in PlotCommodity.values) {
      final isPalm = commodity != PlotCommodity.rubber;
      testWidgets('unripe fruit offered for ${commodity.name}: $isPalm (T11)', (
        tester,
      ) async {
        await show(
          tester,
          sale([_tenancy('k', 'Kebun', 5000, commodity: commodity)]),
        );
        await tap(tester, 'sale_other_section');
        await tap(tester, 'sale_quality_reason_dropdown');
        expect(
          find.text('Buah mentah'),
          isPalm ? findsWidgets : findsNothing,
        );
      });
    }

    testWidgets('missing fields are named one by one', (tester) async {
      await show(tester, sale([_simpang]));
      await type(tester, 'sale_netto_field', '95');
      await tap(tester, 'sale_next_button');
      expect(textOf(tester, 'sale_error_text'), 'Isi nama pengepulnya dulu.');
      await type(tester, 'sale_netto_field', '');
      await type(tester, 'sale_collector_field', 'UD Sumber');
      await tap(tester, 'sale_next_button');
      expect(textOf(tester, 'sale_error_text'), contains('Isi berat bersih'));
      expect(find.byKey(const Key('sale_submit_button')), findsNothing);
    });

    testWidgets('transport cost is typed without a minus sign (K7)', (
      tester,
    ) async {
      await show(tester, sale([_simpang]));
      await fillNumbers(tester);
      await type(tester, 'sale_total_on_receipt_field', '1311000');
      expect(
        find.byKey(const Key('sale_calculation_mismatch_banner')),
        findsOneWidget,
      );
      await tap(tester, 'sale_other_section');
      await type(tester, 'sale_adjustment_field', '19000');
      expect(find.byKey(const Key('sale_calculation_match')), findsOneWidget);
      await tap(tester, 'sale_last_deduction_chip');
      expect(find.text('2,5'), findsOneWidget);

      await tap(tester, 'sale_next_button');
      await tap(tester, 'sale_submit_button');
      expect(repo.sale![#adjustmentRupiah], -19000);
      expect(repo.sale![#deductionGram], 2500);
    });

    testWidgets('two plots: live remainder and shares (K5)', (tester) async {
      await show(tester, sale([_simpang, _hulu]));
      await fillNumbers(tester);
      await tap(tester, 'sale_next_button');
      await tap(tester, 'sale_multi_plot_switch');
      await tap(tester, 'sale_plot_check_hulu');
      await type(tester, 'sale_plot_kg_simpang', '60');
      expect(textOf(tester, 'sale_split_rest_text'), 'Masih kurang 35 kg');
      expect(find.byKey(const Key('sale_share_card')), findsNothing);
      await tap(tester, 'sale_submit_button');
      expect(repo.sale, isNull);

      await type(tester, 'sale_plot_kg_hulu', '35');
      expect(textOf(tester, 'sale_split_rest_text'), 'Pas 95 kg');
      // 840.000 at 50% and 490.000 at 40% for the owners.
      expect(find.text('Rp420.000'), findsOneWidget);
      expect(find.text('Rp196.000'), findsOneWidget);
      expect(find.text('Rp714.000'), findsOneWidget);

      await tap(tester, 'sale_submit_button');
      final slices = repo.sale![#plotSlices] as List<ExternalSalePlotSlice>;
      expect(slices.map((s) => s.nettoGram), [60000, 35000]);
    });

    testWidgets('suggested weights with grams keep their decimals', (
      tester,
    ) async {
      await show(tester, sale([_simpang, _hulu]));
      await fillNumbers(tester);
      await type(tester, 'sale_netto_field', '120,25');
      await tap(tester, 'sale_next_button');
      await tap(tester, 'sale_multi_plot_switch');
      await tap(tester, 'sale_plot_check_hulu');
      await tap(tester, 'sale_suggest_estimated_kg_button');
      expect(find.text('60,125'), findsNWidgets(2));
      expect(textOf(tester, 'sale_split_rest_text'), 'Pas 120,25 kg');
    });

    testWidgets('no price yet, and back returns to the numbers', (
      tester,
    ) async {
      await show(tester, sale([_simpang]));
      await type(tester, 'sale_collector_field', 'UD Sumber');
      await type(tester, 'sale_netto_field', '95');
      await tap(tester, 'sale_next_button');
      expect(find.byKey(const Key('sale_share_pending')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('UD Sumber'), findsOneWidget);
      expect(find.byKey(const Key('sale_next_button')), findsOneWidget);
    });
  });

  testWidgets('both screens fit a small phone with double-size text', (
    tester,
  ) async {
    await show(tester, harvest(), textScale: 2);
    await tap(tester, 'harvest_capture_photo_button');
    await tap(tester, 'harvest_more_section');
    expect(tester.takeException(), isNull);

    await show(tester, sale([_simpang, _hulu]), textScale: 2);
    await tap(tester, 'sale_other_section');
    await type(tester, 'sale_collector_field', 'UD Sumber Rejeki');
    await type(tester, 'sale_netto_field', '95');
    await type(tester, 'sale_price_field', '14000');
    await tap(tester, 'sale_next_button');
    await tap(tester, 'sale_multi_plot_switch');
    expect(tester.takeException(), isNull);
  });
}
