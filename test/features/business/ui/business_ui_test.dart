import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/data/collector_home_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryBusinessRepo implements BusinessRepository {
  Business? _business;
  final List<WeighingLocation> _locations = [];
  final List<QualityGrade> _qualities = [];
  final List<ChangeHistoryEntry> _history = [];

  @override
  Future<Business> createBusinessWithDefaults({
    required String ownerAccountId,
    required String deviceCode,
    required String businessName,
    required Commodity commodity,
    required String firstLocationName,
    String defaultQualityName = 'Umum',
    Future<void> Function()? onBeforeCommitForTest,
  }) async {
    _business = Business(
      id: 'biz-1',
      name: businessName.trim(),
      commodity: commodity,
      ownerAccountId: ownerAccountId,
    );
    _locations
      ..clear()
      ..add(
        WeighingLocation(
          id: 'loc-1',
          businessId: 'biz-1',
          name: firstLocationName.trim(),
          isActive: true,
          isUsedInReceipts: true,
        ),
      );
    _qualities
      ..clear()
      ..add(
        QualityGrade(
          id: 'qual-1',
          businessId: 'biz-1',
          name: defaultQualityName.trim(),
          isActive: true,
        ),
      );
    return _business!;
  }

  @override
  Future<Business?> getPrimaryBusiness(String ownerAccountId) async => _business;

  @override
  Future<List<WeighingLocation>> listLocations(String businessId) async =>
      List.unmodifiable(_locations);

  @override
  Future<List<QualityGrade>> listQualities(String businessId) async =>
      List.unmodifiable(_qualities);

  @override
  Future<List<ChangeHistoryEntry>> listChangeHistory(String businessId) async =>
      List.unmodifiable(_history);

  @override
  Future<void> renameBusiness({
    required String businessId,
    required String newName,
    required String actorAccountId,
    required String deviceCode,
    String? reason,
  }) async {
    final oldName = _business!.name;
    _business = Business(
      id: _business!.id,
      name: newName.trim(),
      commodity: _business!.commodity,
      ownerAccountId: _business!.ownerAccountId,
    );
    _history.insert(
      0,
      ChangeHistoryEntry(
        id: 'hist-1',
        table: 'bisnis',
        rowId: businessId,
        column: 'nama',
        oldValue: oldName,
        newValue: newName.trim(),
        createdAt: '2026-12-28T08:00:00Z',
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCollectorHomeRepo implements CollectorHomeRepository {
  @override
  Future<CollectorDailySummary> loadDailySummary({
    required String businessId,
    required String dateIsoYmd,
  }) async {
    return const CollectorDailySummary(
      todayNettoGram: 1284000,
      todayValueRupiah: 17976000,
      todayReceiptCount: 12,
      unpaidReceiptCount: 2,
      unpaidTotalRupiah: 2198000,
    );
  }
}

void main() {
  testWidgets(
    'UC-04-T2, T3, T4: validates name, creates business -> collector home -> settings rename & K2 deactivate-only',
    (tester) async {
      final repo = _InMemoryBusinessRepo();
      const session = UserSession(
        accountId: 'acc-1',
        name: 'Pak Hendra',
        deviceId: 'dev-1',
        deviceCode: 'K7QD',
        activeMode: AppMode.collector,
        signedInAt: '2026-12-01T08:00:00Z',
        consentVersion: currentConsentVersion,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(
              FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0)),
            ),
            businessRepositoryProvider.overrideWithValue(repo),
            collectorHomeRepositoryProvider.overrideWithValue(
              _FakeCollectorHomeRepo(),
            ),
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: session),
            ),
          ],
          child: const BukuTimbangApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Initially no business -> tap "Buat bisnis pertama".
      await tester.tap(find.byKey(const Key('collector_create_business_button')));
      await tester.pumpAndSettle();

      // Save button is disabled when name is empty.
      FilledButton saveButton() => tester.widget<FilledButton>(
        find.byKey(const Key('save_business_button')),
      );
      expect(saveButton().onPressed, isNull);

      // Sawit chip is disabled in Phase 1.
      final palmChip = tester.widget<ChoiceChip>(
        find.byKey(const Key('commodity_palm_oil_chip')),
      );
      expect(palmChip.onSelected, isNull);

      // Fill business name and first location.
      await tester.enterText(
        find.byKey(const Key('business_name_field')),
        'Karet Makmur',
      );
      await tester.enterText(
        find.byKey(const Key('first_location_field')),
        'Rumah Yu Sri',
      );
      await tester.pumpAndSettle();
      expect(saveButton().onPressed, isNotNull);

      // Submit -> navigates to CollectorHomeScreen showing SQLite summary.
      await tester.ensureVisible(find.byKey(const Key('save_business_button')));
      await tester.tap(find.byKey(const Key('save_business_button')));
      await tester.pumpAndSettle();

      expect(find.text('Karet Makmur'), findsOneWidget);
      expect(find.text('1.284 kg'), findsOneWidget);
      expect(find.text('Rp17.976.000'), findsOneWidget);
      expect(find.textContaining('2 nota belum dibayar'), findsOneWidget);

      // Open Business Settings via bottom nav "Atur".
      await tester.tap(find.byKey(const Key('nav_business_settings')));
      await tester.pumpAndSettle();

      // K2: Used location displays only "Nonaktifkan" (no delete button).
      expect(find.byKey(const Key('deactivate_location_loc-1')), findsOneWidget);
      expect(find.byKey(const Key('delete_location_loc-1')), findsNothing);

      // K3: Rename business and verify change history displays.
      await tester.enterText(
        find.byKey(const Key('settings_business_name_field')),
        'Karet Jaya',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_save_name_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Karet Makmur → Karet Jaya'), findsOneWidget);
    },
  );
}
