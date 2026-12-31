import 'package:bukutimbang/core/sync/sync_status_badge.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/ui/worker_home_screen.dart';
import 'package:bukutimbang/features/points/data/points_repository.dart';
import 'package:bukutimbang/features/remittances/data/owed_remittance_query.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Garden implements GardenRepository {
  _Garden({this.tasks = const []});
  final List<WorkerUpcomingTask> tasks;

  @override
  Future<List<WorkerUpcomingTask>> listUpcomingTasks(List<String> _) async =>
      tasks;

  @override
  Future<({int totalWorkerShareRupiah, int pendingOwnerShareRupiah})>
  getWorkerShareSummary(List<String> _) async =>
      (totalWorkerShareRupiah: 12450000, pendingOwnerShareRupiah: 0);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Points implements PointsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

WorkerTenancyOverview _tenancy(
  String id,
  String plotName, {
  TenancyStatus status = TenancyStatus.active,
}) => WorkerTenancyOverview(
  plot: Plot(
    id: 'plot-$id',
    ownerAccountId: 'owner',
    name: plotName,
    commodity: PlotCommodity.rubber,
    areaM2: 20000,
    alreadyProducing: true,
    maxIdleDays: 14,
    maxRemitDays: 3,
    status: PlotStatus.active,
    createdAt: '2026-01-01T00:00:00Z',
  ),
  tenancy: Tenancy(
    id: 'ten-$id',
    plotId: 'plot-$id',
    workerAccountId: 'worker',
    workerName: 'Budi',
    wageMode: WageMode.shareCrop,
    paymentMethod: SharePaymentMethod.viaWorker,
    startDateYmd: '2026-01-01',
    status: status,
    createdAt: '2026-01-01T00:00:00Z',
  ),
);

OwedRemittance _owed(String id, String date, {String? owner}) => OwedRemittance(
  plotReceiptId: id,
  tenancyId: 'ten-1',
  plotId: 'plot-1',
  plotName: 'Kebun Hulu',
  ownerName: owner,
  saleDateYmd: date,
  remitLimitDays: 3,
  remainingRupiah: 1250000,
);

Widget _app({
  required List<WorkerTenancyOverview> tenancies,
  List<WorkerUpcomingTask> tasks = const [],
  OwedRemittanceLoader? owed,
  SyncIndicatorState sync = const SyncIndicatorState(),
}) => ProviderScope(
  overrides: [
    clockProvider.overrideWithValue(FixedClock(DateTime.utc(2027, 1, 5, 4))),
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
    syncIndicatorProvider.overrideWith(
      () => SyncIndicatorController(initialState: sync),
    ),
    workerTenanciesProvider.overrideWith((_) async => tenancies),
    gardenRepositoryProvider.overrideWithValue(_Garden(tasks: tasks)),
    pointsRepositoryProvider.overrideWithValue(_Points()),
    owedRemittanceLoaderProvider.overrideWithValue(
      owed ?? (_) async => const [],
    ),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('id'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const WorkerHomeScreen(),
  ),
);

const _tasks = [
  WorkerUpcomingTask(
    id: 'a',
    plotId: 'plot-1',
    plotName: 'Kebun Hulu',
    taskName: 'Pupuk',
    nextDateYmd: '2027-01-02',
  ),
  WorkerUpcomingTask(
    id: 'b',
    plotId: 'plot-1',
    plotName: 'Kebun Hulu',
    taskName: 'Semprot rumput',
    nextDateYmd: '2027-01-06',
  ),
];

void main() {
  void phone(WidgetTester tester, {double textScale = 1}) {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  }

  testWidgets('home shows two main jobs and the to-do list', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      _app(
        tenancies: [_tenancy('1', 'Kebun Hulu')],
        tasks: _tasks,
        owed: (_) async => [
          _owed('n1', '2026-12-30', owner: 'Pak Rahmat'),
          _owed('n2', '2027-01-04'),
        ],
      ),
    );
    await tester.pumpAndSettle();

    for (final k in ['worker_harvest_button', 'worker_sell_button']) {
      expect(tester.getSize(find.byKey(Key(k))).height, greaterThan(100));
      expect(tester.getBottomLeft(find.byKey(Key(k))).dy, lessThan(740 - 80));
    }
    expect(find.text('Kirim Rp1.250.000 ke Pak Rahmat'), findsOneWidget);
    expect(find.text('Kebun Hulu, terlambat 3 hari'), findsWidgets);
    expect(
      find.text('Kirim Rp1.250.000 ke pemilik Kebun Hulu'),
      findsOneWidget,
    );
    expect(find.text('Kebun Hulu, dijual 4 Januari 2027'), findsOneWidget);
    // The rarely used menus moved off the first screen.
    expect(find.byKey(const Key('worker_settlement_button')), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Kebun Hulu, besok'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
  });

  testWidgets('every former menu is reachable from the bottom bar', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(_app(tenancies: [_tenancy('1', 'Kebun Hulu')]));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('worker_history_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('worker_nav_money')));
    await tester.pumpAndSettle();
    for (final k in [
      'worker_share_summary_card',
      'worker_kasbon_button',
      'worker_expenses_button',
      'worker_settlement_button',
    ]) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    expect(find.text('Rp12.450.000'), findsOneWidget);

    await tester.tap(find.byKey(const Key('worker_nav_plots')));
    await tester.pumpAndSettle();
    for (final k in [
      'worker_tenancy_ten-1',
      'worker_calendar_button',
      'worker_weekly_checkin_button',
      'worker_points_button',
    ]) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
  });

  testWidgets('waiting agreement: no harvest button, asks for an answer', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(
      _app(
        tenancies: [_tenancy('1', 'Kebun Hulu', status: TenancyStatus.waiting)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('worker_harvest_button')), findsNothing);
    expect(find.text('Lihat aturan Kebun Hulu'), findsOneWidget);
  });

  testWidgets('an unreadable section never claims that all is done', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(
      _app(
        tenancies: [_tenancy('1', 'Kebun Hulu')],
        owed: (_) async => throw StateError('unreadable'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Semua sudah beres'), findsNothing);
    expect(find.textContaining('Belum bisa dibaca'), findsOneWidget);
    expect(find.byKey(const Key('worker_harvest_button')), findsOneWidget);
  });

  testWidgets('all tabs fit a small phone with double-size text', (
    tester,
  ) async {
    phone(tester, textScale: 2);
    await tester.pumpWidget(
      _app(
        tenancies: [_tenancy('1', 'Kebun Hulu Sungai Batanghari')],
        tasks: _tasks,
        owed: (_) async => [_owed('n1', '2026-12-30', owner: 'Pak Rahmat')],
        sync: const SyncIndicatorState(rejectedCount: 1),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final k in ['worker_nav_money', 'worker_nav_plots']) {
      await tester.tap(find.byKey(Key(k)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: k);
    }
  });
}
