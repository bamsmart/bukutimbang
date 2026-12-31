import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/data/collector_home_repository.dart';
import 'package:bukutimbang/features/prices/data/price_repository.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../../helpers/date_field.dart';

class _FakeBusinessRepo implements BusinessRepository {
  static const _business = Business(
    id: 'biz-1',
    name: 'Timbangan Karet',
    commodity: Commodity.rubber,
    ownerAccountId: 'acc-1',
  );

  static const _locations = [
    WeighingLocation(
      id: 'loc-yusri',
      businessId: 'biz-1',
      name: 'Rumah Yu Sri',
      isActive: true,
    ),
    WeighingLocation(
      id: 'loc-gudang',
      businessId: 'biz-1',
      name: 'Gudang Utama',
      isActive: true,
    ),
  ];

  static const _qualities = [
    QualityGrade(
      id: 'qual-umum',
      businessId: 'biz-1',
      name: 'Umum',
      isActive: true,
    ),
  ];

  @override
  Future<Business?> getPrimaryBusiness(String ownerAccountId) async =>
      _business;

  @override
  Future<List<WeighingLocation>> listLocations(String businessId) async =>
      _locations;

  @override
  Future<List<QualityGrade>> listQualities(String businessId) async =>
      _qualities;

  @override
  Future<List<ChangeHistoryEntry>> listChangeHistory(String businessId) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCollectorHomeRepo implements CollectorHomeRepository {
  @override
  Future<CollectorDailySummary> loadDailySummary({
    required String businessId,
    required String dateIsoYmd,
  }) async {
    return const CollectorDailySummary();
  }
}

class _InMemoryPriceRepo implements PriceRepository {
  final FixedClock clock;
  final List<PricePlan> _plans = [];
  int _seq = 0;

  _InMemoryPriceRepo(this.clock);

  List<PricePlan> get plans => List.unmodifiable(_plans);

  @override
  Future<List<PricePlan>> savePricePlans({
    required String businessId,
    required String? locationId,
    required String validFrom,
    required String validUntil,
    required List<QualityPriceInput> qualityPrices,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final validation = validatePriceDateRange(
      validFrom: validFrom,
      validUntil: validUntil,
    );
    if (!validation.isValid) {
      throw InvalidPriceRangeException(
        validation.error!,
        inclusiveDays: validation.inclusiveDays,
      );
    }
    clock.advance(const Duration(seconds: 1));
    final now = clock.nowIsoUtc();
    final created = <PricePlan>[];
    for (final input in qualityPrices) {
      _seq++;
      final plan = PricePlan(
        id: 'price-$_seq',
        businessId: businessId,
        locationId: locationId,
        qualityId: input.qualityId,
        validFrom: validFrom,
        validUntil: validUntil,
        pricePerKg: input.pricePerKg,
        createdAt: now,
      );
      _plans.add(plan);
      created.add(plan);
    }
    return created;
  }

  @override
  Future<List<PricePlan>> listPricePlans({
    required String businessId,
    String? qualityId,
    String? windowStartYmd,
    String? windowEndYmd,
  }) async {
    return _plans.where((p) {
      if (p.businessId != businessId) return false;
      if (qualityId != null && p.qualityId != qualityId) return false;
      if (windowStartYmd != null && p.validUntil.compareTo(windowStartYmd) < 0) {
        return false;
      }
      if (windowEndYmd != null && p.validFrom.compareTo(windowEndYmd) > 0) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  @override
  Future<PricePlan?> getLastPriceForQuality({
    required String businessId,
    required String qualityId,
  }) async {
    final matching = _plans
        .where((p) => p.businessId == businessId && p.qualityId == qualityId)
        .toList();
    if (matching.isEmpty) return null;
    matching.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return matching.first;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  Widget buildApp({
    required FixedClock clock,
    required _InMemoryPriceRepo priceRepo,
  }) {
    final session = UserSession(
      accountId: 'acc-1',
      name: 'Pak Budi',
      deviceId: 'dev-1',
      deviceCode: 'K7QD',
      activeMode: AppMode.collector,
      signedInAt: '2026-12-28T07:00:00Z',
      consentVersion: currentConsentVersion,
      consentAcceptedAt: '2026-12-28T07:00:00Z',
    );

    return ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(clock),
        businessRepositoryProvider.overrideWithValue(_FakeBusinessRepo()),
        collectorHomeRepositoryProvider.overrideWithValue(
          _FakeCollectorHomeRepo(),
        ),
        priceRepositoryProvider.overrideWithValue(priceRepo),
        sessionControllerProvider.overrideWith(
          () => SessionController(initialSession: session),
        ),
      ],
      child: const BukuTimbangApp(),
    );
  }

  Future<void> openPriceCalendar(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav_business_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_open_prices_tile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('price_calendar_screen')), findsOneWidget);
  }

  testWidgets(
    'UC-06-T3: rejects 5-day range (K2), accepts 7-day range, and prompts on >20% outlier (K4)',
    (tester) async {
      final clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
      final priceRepo = _InMemoryPriceRepo(clock);

      await tester.pumpWidget(buildApp(clock: clock, priceRepo: priceRepo));
      await openPriceCalendar(tester);

      // Open price form.
      await tester.tap(find.byKey(const Key('prices_add_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('price_form_screen')), findsOneWidget);

      // Switch to range mode ("Minimal 7 hari").
      await tester.tap(find.byKey(const Key('price_mode_range')));
      await tester.pumpAndSettle();

      // K2: Enter a 5-day range (2026-12-28 .. 2027-01-01) -> must be rejected.
      await setDateField(
        tester,
        find.byKey(const Key('price_end_date_field')),
        '2027-01-01',
      );
      await tester.enterText(
        find.byKey(const Key('price_input_qual-umum')),
        '14000',
      );
      await tester.tap(find.byKey(const Key('price_save_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('price_form_error')), findsOneWidget);
      expect(priceRepo.plans, isEmpty);

      // Change end date to 7-day range (2026-12-28 .. 2027-01-03) -> accepted!
      await setDateField(
        tester,
        find.byKey(const Key('price_end_date_field')),
        '2027-01-03',
      );
      await tester.tap(find.byKey(const Key('price_save_button')));
      await tester.pumpAndSettle();

      expect(priceRepo.plans, hasLength(1));
      expect(priceRepo.plans.single.pricePerKg, 14000);
      expect(find.byKey(const Key('price_calendar_screen')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('effective_price_qual-umum')))
            .data,
        'Rp14.000/kg',
      );

      // Re-open price form: overlapping range warning appears, and K4 outlier
      // (Rp1.400 vs Rp14.000) shows confirmation dialog with both prices.
      await tester.tap(find.byKey(const Key('prices_add_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('price_overlap_warning')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('price_input_qual-umum')),
        '1400',
      );
      await tester.tap(find.byKey(const Key('price_save_button')));
      await tester.pumpAndSettle();

      // Outlier dialog displays old price (Rp14.000) and new price (Rp1.400).
      expect(find.byKey(const Key('price_outlier_dialog')), findsOneWidget);
      expect(find.text('Rp14.000'), findsOneWidget);
      expect(find.text('Rp1.400'), findsOneWidget);

      // Cancel does not save.
      await tester.tap(find.byKey(const Key('price_outlier_cancel_button')));
      await tester.pumpAndSettle();
      expect(priceRepo.plans, hasLength(1));

      // Saving again and confirming saves the outlier price.
      await tester.tap(find.byKey(const Key('price_save_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('price_outlier_confirm_button')));
      await tester.pumpAndSettle();

      expect(priceRepo.plans, hasLength(2));
      expect(priceRepo.plans.last.pricePerKg, 1400);
    },
  );

  testWidgets(
    'UC-06-T3 & K1: location-specific price overrides all-locations price on calendar',
    (tester) async {
      final clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
      final priceRepo = _InMemoryPriceRepo(clock);

      await priceRepo.savePricePlans(
        businessId: 'biz-1',
        locationId: null,
        validFrom: '2026-12-28',
        validUntil: '2027-01-03',
        qualityPrices: const [
          QualityPriceInput(qualityId: 'qual-umum', pricePerKg: 14000),
        ],
        actorAccountId: 'acc-1',
        deviceCode: 'K7QD',
      );

      await tester.pumpWidget(buildApp(clock: clock, priceRepo: priceRepo));
      await openPriceCalendar(tester);

      // Add location-specific price Rp14.200 for Rumah Yu Sri (today).
      await tester.tap(find.byKey(const Key('prices_add_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('price_location_loc-yusri')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('price_input_qual-umum')),
        '14200',
      );
      await tester.tap(find.byKey(const Key('price_save_button')));
      await tester.pumpAndSettle();

      // All-locations filter still shows Rp14.000/kg.
      expect(
        tester
            .widget<Text>(find.byKey(const Key('effective_price_qual-umum')))
            .data,
        'Rp14.000/kg',
      );

      // Selecting Rumah Yu Sri shows Rp14.200/kg (K1).
      await tester.tap(find.byKey(const Key('calendar_location_loc-yusri')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('effective_price_qual-umum')))
            .data,
        'Rp14.200/kg',
      );
    },
  );
}
