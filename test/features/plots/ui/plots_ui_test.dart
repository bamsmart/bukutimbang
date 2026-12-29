import 'dart:math';

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/ui/register_plot_screen.dart';
import 'package:bukutimbang/features/plots/ui/worker_agreement_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePlotRepository implements PlotRepository {
  int registerCalls = 0;
  int? lastOwnerShareBp;
  int? lastAreaM2;
  int acceptCalls = 0;
  WorkerTenancyOverview? overview;

  @override
  Future<List<KnownWorkerOption>> listKnownWorkers(
    String ownerAccountId,
  ) async => const [];

  @override
  Future<PlotRegistrationResult> registerPlotWithTenancy({
    required String ownerAccountId,
    required String ownerName,
    required String deviceCode,
    required String plotName,
    required PlotCommodity commodity,
    required int areaM2,
    int? plantingYear,
    bool alreadyProducing = true,
    int maxIdleDays = defaultMaxIdleDays,
    int maxRemitDays = defaultMaxRemitDays,
    double? lat,
    double? lng,
    double? collectionLat,
    double? collectionLng,
    required WorkerSetupMode workerSetupMode,
    String? workerName,
    String? knownWorkerAccountId,
    WageMode wageMode = WageMode.shareCrop,
    int? ownerShareBp,
    SharePaymentMethod paymentMethod = SharePaymentMethod.viaWorker,
    String? agreementPhotoPath,
    String? startDateYmd,
    Random? random,
  }) async {
    registerCalls++;
    lastOwnerShareBp = ownerShareBp;
    lastAreaM2 = areaM2;
    return PlotRegistrationResult(
      plot: Plot(
        id: 'p1',
        ownerAccountId: ownerAccountId,
        name: plotName,
        commodity: commodity,
        areaM2: areaM2,
        alreadyProducing: alreadyProducing,
        maxIdleDays: maxIdleDays,
        maxRemitDays: maxRemitDays,
        status: PlotStatus.active,
        createdAt: '2026-12-28T08:00:00Z',
      ),
      tenancy: Tenancy(
        id: 'g1',
        plotId: 'p1',
        workerName: workerName ?? ownerName,
        wageMode: wageMode,
        paymentMethod: paymentMethod,
        startDateYmd: '2026-12-28',
        status: TenancyStatus.waiting,
        createdAt: '2026-12-28T08:00:00Z',
      ),
      shareRule: ShareRule(
        id: 'r1',
        plotId: 'p1',
        tenancyId: 'g1',
        ownerShareBp: ownerShareBp ?? 10000,
        effectiveFromYmd: '2026-12-28',
        ownerApprovedAt: '2026-12-28T08:00:00Z',
        createdAt: '2026-12-28T08:00:00Z',
      ),
    );
  }

  @override
  Future<WorkerTenancyOverview?> getTenancyOverview(String tenancyId) async =>
      overview;

  @override
  Future<PlotCode> acceptWorkerTenancy({
    required String tenancyId,
    required String workerAccountId,
    required String deviceCode,
    Random? random,
  }) async {
    acceptCalls++;
    return const PlotCode(
      id: 'c1',
      plotId: 'p1',
      tenancyId: 'g1',
      code: 'K7Q9M2X4',
      active: true,
      createdAt: '2026-12-28T08:05:00Z',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const session = UserSession(
    accountId: 'acc-1',
    name: 'Pak Hendra',
    deviceId: 'dev-1',
    deviceCode: 'OWN1',
    activeMode: AppMode.owner,
    signedInAt: '2026-12-28T07:00:00Z',
    consentVersion: currentConsentVersion,
    consentAcceptedAt: '2026-12-28T07:00:00Z',
  );

  Widget wrap(_FakePlotRepository repo, Widget child) {
    return ProviderScope(
      overrides: [
        plotRepositoryProvider.overrideWithValue(repo),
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
    'UC-15-T3: RegisterPlotScreen blocks saving when share percentage is missing, then allows saving with Bagi tiga',
    (tester) async {
      final repo = _FakePlotRepository();
      await tester.pumpWidget(wrap(repo, const RegisterPlotScreen()));
      await tester.pumpAndSettle();

      // Step 1: Fill plot name & area (2 ha -> 20000 m²).
      await tester.enterText(
        find.byKey(const Key('plot_name_field')),
        'Kebun Simpang',
      );
      await tester.enterText(find.byKey(const Key('plot_area_field')), '2');
      await tester.tap(find.byKey(const Key('register_plot_primary_button')));
      await tester.pumpAndSettle();

      // Step 2: Default mode is withApp; enter worker name and continue.
      await tester.enterText(
        find.byKey(const Key('plot_worker_name_field')),
        'Mas Joko',
      );
      await tester.tap(find.byKey(const Key('register_plot_primary_button')));
      await tester.pumpAndSettle();

      // Step 3: No default percentage -> tapping primary button MUST fail!
      await tester.tap(find.byKey(const Key('register_plot_primary_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('register_plot_error')), findsOneWidget);
      expect(repo.registerCalls, 0);

      // Select Bagi tiga (1/3 = 3333 bp) -> now saving succeeds!
      await tester.tap(find.byKey(const Key('preset_third')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('register_plot_primary_button')));
      await tester.pumpAndSettle();

      expect(repo.registerCalls, 1);
      expect(repo.lastAreaM2, 20000);
      expect(repo.lastOwnerShareBp, sharePresetThirdBp);
    },
  );

  testWidgets(
    'UC-15-T3: WorkerAgreementScreen discloses monitoring, remit days, photo location, and random checks before acceptance',
    (tester) async {
      final repo = _FakePlotRepository()
        ..overview = const WorkerTenancyOverview(
          plot: Plot(
            id: 'p1',
            ownerAccountId: 'acc-owner',
            name: 'Kebun Simpang',
            commodity: PlotCommodity.rubber,
            areaM2: 20000,
            alreadyProducing: true,
            maxIdleDays: 14,
            maxRemitDays: 3,
            status: PlotStatus.active,
            createdAt: '2026-12-28T08:00:00Z',
          ),
          tenancy: Tenancy(
            id: 'g1',
            plotId: 'p1',
            workerName: 'Mas Joko',
            wageMode: WageMode.shareCrop,
            paymentMethod: SharePaymentMethod.viaWorker,
            startDateYmd: '2026-12-28',
            status: TenancyStatus.waiting,
            createdAt: '2026-12-28T08:00:00Z',
          ),
          pendingRule: ShareRule(
            id: 'r1',
            plotId: 'p1',
            tenancyId: 'g1',
            ownerShareBp: 5000,
            effectiveFromYmd: '2026-12-28',
            ownerApprovedAt: '2026-12-28T08:00:00Z',
            createdAt: '2026-12-28T08:00:00Z',
          ),
        );

      await tester.pumpWidget(
        wrap(repo, const WorkerAgreementScreen(tenancyId: 'g1')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('worker_monitoring_disclosure')),
        findsOneWidget,
      );
      expect(find.textContaining('3 hari'), findsOneWidget);
      expect(find.textContaining('14 hari'), findsOneWidget);
      expect(find.textContaining('cek acak'), findsOneWidget);

      await tester.tap(find.byKey(const Key('worker_accept_button')));
      await tester.pumpAndSettle();
      expect(repo.acceptCalls, 1);
    },
  );
}
