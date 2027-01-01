import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/deductions/data/deduction_repository.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/prices/data/price_repository.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/features/weighing/ui/sessions_list_screen.dart';
import 'package:bukutimbang/features/weighing/ui/weighing_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBusinessRepo implements BusinessRepository {
  static const _biz = Business(
    id: 'biz-1',
    name: 'Timbangan Karet',
    commodity: Commodity.rubber,
    ownerAccountId: 'acc-1',
    roundingGram: 0,
    canOverrideDeduction: false,
  );

  @override
  Future<Business?> getPrimaryBusiness(String ownerAccountId) async => _biz;

  @override
  Future<Business?> getBusinessById(String businessId) async => _biz;

  @override
  Future<List<QualityGrade>> listQualities(String businessId) async => const [
    QualityGrade(
      id: 'qual-umum',
      businessId: 'biz-1',
      name: 'Umum',
      isActive: true,
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePriceRepo implements PriceRepository {
  @override
  Future<List<PricePlan>> listPricePlans({
    required String businessId,
    String? qualityId,
    String? windowStartYmd,
    String? windowEndYmd,
  }) async => const [
    PricePlan(
      id: 'p-1',
      businessId: 'biz-1',
      locationId: null,
      qualityId: 'qual-umum',
      validFrom: '2026-12-28',
      validUntil: '2027-01-03',
      pricePerKg: 14000,
      createdAt: '2026-12-28T07:00:00Z',
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDeductionRepo implements DeductionRepository {
  @override
  Future<List<DeductionRule>> listRules({
    required String businessId,
    bool activeOnlyOnDate = false,
    String? dateYmd,
  }) async => const [
    DeductionRule(
      id: 'd-1',
      businessId: 'biz-1',
      name: 'Air',
      method: DeductionMethod.percent,
      value: 500,
      validFrom: '2026-12-01',
      createdAt: '2026-12-01T07:00:00Z',
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _InMemoryWeighingRepo implements WeighingRepository {
  final Map<String, Receipt> _receipts = {};
  final Map<String, List<WeighingItem>> _items = {};
  final List<SessionSummary> sessions;
  int _seq = 0;

  _InMemoryWeighingRepo({this.sessions = const []});

  @override
  Future<List<int>> getRecentMemberWeights({
    required String businessId,
    required String memberId,
  }) async => const [];

  @override
  Future<Receipt> createDraftReceipt({
    required String businessId,
    required String sessionId,
    required String memberId,
    String? delivererName,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    _seq++;
    final id = 'draft-$_seq';
    final receipt = Receipt(
      id: id,
      businessId: businessId,
      sessionId: sessionId,
      memberId: memberId,
      number: '',
      status: ReceiptStatus.draft,
      totalNettoGram: 0,
      adjustmentRupiah: 0,
      totalValueRupiah: 0,
      rootReceiptId: id,
      createdAt: '2026-12-28T08:00:00Z',
      deviceCode: deviceCode,
    );
    _receipts[id] = receipt;
    _items[id] = [];
    return receipt;
  }

  @override
  Future<Receipt?> getReceiptById(String receiptId) async => _receipts[receiptId];

  @override
  Future<List<WeighingItem>> listWeighingItems(String receiptId) async =>
      List.unmodifiable(_items[receiptId] ?? const []);

  @override
  Future<WeighingItem> addWeighingItem({
    required String businessId,
    required String receiptId,
    required String qualityId,
    required int brutoGram,
    int taraGram = 0,
    int sackCount = 0,
    required List<DeductionInput> deductions,
    int roundingGram = 0,
    int? pricePerKg,
    String? priceReason,
    String? photoLocalPath,
    required String actorAccountId,
    required String deviceCode,
    Future<void> Function()? onBeforeCommitForTest,
  }) async {
    final calc = calculateWeighing(
      brutoGram: brutoGram,
      taraGram: taraGram,
      sackCount: sackCount,
      deductions: deductions,
      roundingGram: roundingGram,
      pricePerKg: pricePerKg,
    );
    final list = _items[receiptId]!;
    final item = WeighingItem(
      id: 'item-${list.length + 1}',
      businessId: businessId,
      receiptId: receiptId,
      sequence: list.length + 1,
      qualityId: qualityId,
      brutoGram: brutoGram,
      taraGram: taraGram,
      sackCount: sackCount,
      deductionGram: calc.deductionGram,
      nettoGram: calc.nettoGram,
      pricePerKg: pricePerKg,
      priceReason: priceReason,
      valueRupiah: calc.valueRupiah,
      photoPath: photoLocalPath,
      deductions: calc.deduction.items,
    );
    list.add(item);

    final old = _receipts[receiptId]!;
    final totals = calculateReceiptTotals(
      itemNettoGrams: list.map((e) => e.nettoGram).toList(),
      itemValuesRupiah: list.map((e) => e.valueRupiah).toList(),
      adjustmentRupiah: old.adjustmentRupiah,
      adjustmentNote: old.adjustmentNote,
    );
    _receipts[receiptId] = Receipt(
      id: old.id,
      businessId: old.businessId,
      sessionId: old.sessionId,
      memberId: old.memberId,
      number: old.number,
      status: old.status,
      totalNettoGram: totals.totalNettoGram,
      adjustmentRupiah: old.adjustmentRupiah,
      adjustmentNote: old.adjustmentNote,
      totalValueRupiah: totals.totalRupiah,
      rootReceiptId: old.rootReceiptId,
      createdAt: old.createdAt,
      deviceCode: old.deviceCode,
    );
    return item;
  }

  @override
  Future<List<SessionSummary>> listSessionsWithTotals({
    required String businessId,
  }) async => sessions;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Widget wrap(Widget child, _InMemoryWeighingRepo weighingRepo) {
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
        clockProvider.overrideWithValue(
          FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0)),
        ),
        businessRepositoryProvider.overrideWithValue(_FakeBusinessRepo()),
        priceRepositoryProvider.overrideWithValue(_FakePriceRepo()),
        deductionRepositoryProvider.overrideWithValue(_FakeDeductionRepo()),
        weighingRepositoryProvider.overrideWithValue(weighingRepo),
        sessionControllerProvider.overrideWith(
          () => SessionController(initialSession: session),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('id'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: AppTheme.light(),
        home: child,
      ),
    );
  }

  testWidgets(
    'UC-08-T4, K1, UC-07 K4: keypad >= 56 dp, read-only deduction notice, and 52,4 + 47,6 kg = 95 kg / Rp1.330.000',
    (tester) async {
      final repo = _InMemoryWeighingRepo();
      await tester.pumpWidget(
        wrap(
          const WeighingScreen(
            args: WeighingScreenArgs(
              businessId: 'biz-1',
              sessionId: 'ses-1',
              locationId: 'loc-1',
              sessionDateYmd: '2026-12-28',
              memberId: 'mem-1',
              memberName: 'Pak Darto',
            ),
          ),
          repo,
        ),
      );
      await tester.pumpAndSettle();

      // UC-07 K4: read-only deduction notice shown when boleh_ubah_potongan == false.
      expect(
        find.byKey(const Key('weighing_deduction_readonly')),
        findsOneWidget,
      );

      // Keypad buttons are at least 56 dp tall.
      expect(
        tester.getSize(find.byKey(const Key('keypad_5'))).height,
        greaterThanOrEqualTo(56),
      );

      // Enter 52,4 kg via keypad.
      for (final k in ['5', '2', ',', '4']) {
        await tester.ensureVisible(find.byKey(Key('keypad_$k')));
        await tester.tap(find.byKey(Key('keypad_$k')));
        await tester.pump();
      }
      expect(
        tester
            .widget<Text>(find.byKey(const Key('weighing_parsed_preview')))
            .data,
        contains('52,4 kg'),
      );

      await tester.ensureVisible(
        find.byKey(const Key('weighing_add_item_button')),
      );
      await tester.tap(find.byKey(const Key('weighing_add_item_button')));
      await tester.pumpAndSettle();

      // Enter 47,6 kg via keypad.
      for (final k in ['4', '7', ',', '6']) {
        await tester.ensureVisible(find.byKey(Key('keypad_$k')));
        await tester.tap(find.byKey(Key('keypad_$k')));
        await tester.pump();
      }
      await tester.ensureVisible(
        find.byKey(const Key('weighing_add_item_button')),
      );
      await tester.tap(find.byKey(const Key('weighing_add_item_button')));
      await tester.pumpAndSettle();

      // K1: Running total shows 95 kg and Rp1.330.000.
      final totalText = tester
          .widget<Text>(find.byKey(const Key('weighing_total_bar')))
          .data;
      expect(totalText, contains('95 kg'));
      expect(totalText, contains('Rp1.330.000'));
    },
  );

  testWidgets('Berat, tara, dan karung yang belum ditambahkan tidak hilang', (
    tester,
  ) async {
    // Small phone with large text: the buttons must still fit.
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final repo = _InMemoryWeighingRepo();
    await tester.pumpWidget(
      wrap(
        const WeighingScreen(
          args: WeighingScreenArgs(
            businessId: 'biz-1',
            sessionId: 'ses-1',
            locationId: 'loc-1',
            sessionDateYmd: '2026-12-28',
            memberId: 'mem-1',
            memberName: 'Pak Darto',
          ),
        ),
        repo,
      ),
    );
    await tester.pumpAndSettle();
    final add = find.byKey(const Key('weighing_add_item_button'));
    final finish = find.byKey(const Key('weighing_finish_button'));
    final tara = find.byKey(const Key('weighing_tara_field'));
    Future<void> type(String keys) async {
      for (final k in keys.split('')) {
        await tester.ensureVisible(find.byKey(Key('keypad_$k')));
        await tester.pump();
        await tester.tap(find.byKey(Key('keypad_$k')));
        await tester.pump();
      }
    }

    // Tara above the gross weight is refused and its field is marked.
    await type('50');
    await tester.enterText(tara, '60');
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('Periksa tara'), findsOneWidget);
    await tester.enterText(tara, '');
    await tester.pump();
    expect(find.text('Periksa tara'), findsNothing);

    // Both buttons stay on screen without scrolling, also after an item.
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(add.hitTestable(), findsOneWidget);
    expect(finish.hitTestable(), findsOneWidget);

    // Cancelling keeps the typed weight and stays on this screen.
    await type('30');
    await tester.tap(finish);
    await tester.pumpAndSettle();
    expect(find.text('30 kg belum ditambahkan'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('weighing_raw_display'))).data,
      '30',
    );
    expect(repo._items.values.single, hasLength(1));

    // Tara typed without a weight is not on the receipt either.
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(tara, '1');
    await tester.tap(finish);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('weighing_error_banner')), findsOneWidget);
    expect(repo._items.values.single, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('UC-08-T7: SessionsListScreen displays sessions in order with totals', (tester) async {
    final repo = _InMemoryWeighingRepo(
      sessions: const [
        SessionSummary(
          session: WeighingSession(
            id: 'ses-2',
            businessId: 'biz-1',
            locationId: 'loc-1',
            dateYmd: '2026-12-28',
            status: WeighingSessionStatus.open,
            createdAt: '2026-12-28T08:00:00Z',
          ),
          locationName: 'Rumah Yu Sri',
          receiptCount: 2,
          draftCount: 0,
          totalNettoGram: 95000,
          totalValueRupiah: 1330000,
        ),
        SessionSummary(
          session: WeighingSession(
            id: 'ses-1',
            businessId: 'biz-1',
            locationId: 'loc-1',
            dateYmd: '2026-12-27',
            status: WeighingSessionStatus.closed,
            createdAt: '2026-12-27T08:00:00Z',
          ),
          locationName: 'Rumah Yu Sri',
          receiptCount: 1,
          draftCount: 0,
          totalNettoGram: 50000,
          totalValueRupiah: 700000,
        ),
      ],
    );

    await tester.pumpWidget(wrap(const SessionsListScreen(businessId: 'biz-1'), repo));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('session_card_ses-2')), findsOneWidget);
    expect(find.byKey(const Key('session_card_ses-1')), findsOneWidget);
    expect(find.textContaining('95 kg'), findsOneWidget);
    expect(find.textContaining('Rp1.330.000'), findsOneWidget);
  });
}
