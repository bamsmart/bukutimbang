import 'dart:io';

import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/notifications/local_reminder_scheduler.dart';
import 'package:bukutimbang/core/photo/evidence_photo.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/calendar/data/calendar_repository.dart';
import 'package:bukutimbang/features/calendar/data/worker_reminder_lifecycle.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/data/report_inspection_loader.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/garden/domain/proof_status.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/remittances/data/remittance_repository.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart' show PowerSyncDatabase;

const _ids = UuidIdGenerator();
final _clock = FixedClock(DateTime.utc(2027, 6, 10, 8));

UserSession _session(String accountId, AppMode mode) => UserSession(
  accountId: accountId,
  name: accountId,
  deviceId: 'dev-$accountId',
  deviceCode: 'HP01',
  activeMode: mode,
  signedInAt: '2027-06-10T07:00:00Z',
  consentVersion: currentConsentVersion,
  consentAcceptedAt: '2027-06-10T07:00:00Z',
);

/// One plot, one sale of Rp1.000.000, and Rp500.000 sent to the owner.
class _Garden {
  final PowerSyncDatabase db;
  final String plotId;
  final String tenancyId;
  final String receiptId;
  final String remittanceId;

  _Garden(
    this.db,
    this.plotId,
    this.tenancyId,
    this.receiptId,
    this.remittanceId,
  );

  static Future<_Garden> plant(PowerSyncDatabase db) async {
    final plots = PlotRepository(db: db, idGenerator: _ids, clock: _clock);
    final reg = await plots.registerPlotWithTenancy(
      ownerAccountId: 'owner',
      ownerName: 'Ratna',
      deviceCode: 'HP01',
      plotName: 'Kebun Simpang',
      commodity: PlotCommodity.rubber,
      areaM2: 20000,
      workerSetupMode: WorkerSetupMode.withApp,
      workerName: 'Dadan',
      ownerShareBp: 5000,
      startDateYmd: '2027-01-01',
    );
    await plots.acceptWorkerTenancy(
      tenancyId: reg.tenancy.id,
      workerAccountId: 'worker',
      deviceCode: 'HP02',
    );
    final sale =
        await GardenRepository(
          db: db,
          idGenerator: _ids,
          clock: _clock,
        ).recordExternalSale(
          collectorName: 'Toke Ahmad',
          dateYmd: '2027-06-08',
          receiptTotalNettoGram: 100000,
          pricePerKg: 10000,
          totalOnReceiptRupiah: 1000000,
          photoPath: '/hp/nota.jpg',
          plotSlices: [
            ExternalSalePlotSlice(
              plotId: reg.plot.id,
              tenancyId: reg.tenancy.id,
              plotName: reg.plot.name,
              commodity: PlotCommodity.rubber,
              ownerShareBp: 5000,
              nettoGram: 100000,
            ),
          ],
          actorAccountId: 'worker',
          deviceCode: 'HP02',
        );
    final sent =
        await RemittanceRepository(
          db: db,
          idGenerator: _ids,
          clock: _clock,
        ).sendRemittance(
          plotId: reg.plot.id,
          tenancyId: reg.tenancy.id,
          actorAccountId: 'worker',
          deviceCode: 'HP02',
          amountRupiah: 500000,
          method: RemittanceMethod.transfer,
          proofPath: '/hp/bukti.jpg',
          receiptAllocations: [
            RemittanceReceiptAllocation(
              plotReceiptId: sale.plotReceiptIds.single,
              amountRupiah: 500000,
            ),
          ],
        );
    return _Garden(
      db,
      reg.plot.id,
      reg.tenancy.id,
      sale.plotReceiptIds.single,
      sent.id,
    );
  }
}

void main() {
  late Directory dir;
  late PowerSyncDatabase db;
  late _Garden garden;

  Future<void> open() async {
    dir = await Directory.systemTemp.createTemp('bukutimbang_links_');
    db = await openLocalDatabase(path: p.join(dir.path, 'links.db'));
    garden = await _Garden.plant(db);
  }

  tearDown(() async {
    // A failed widget test can leave a query waiting on the paused clock.
    await db.close().timeout(const Duration(seconds: 2), onTimeout: () {});
    await dir.delete(recursive: true);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<ProviderContainer> start(WidgetTester tester, UserSession as) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(_clock),
          evidencePhotoResolverProvider.overrideWithValue((_) async => null),
          sessionControllerProvider.overrideWith(
            () => SessionController(initialSession: as),
          ),
        ],
        child: const BukuTimbangApp(),
      ),
    );
    await settle(tester);
    return ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
      listen: false,
    );
  }

  /// Removes the app so its database listeners stop before the file closes.
  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
  }

  testWidgets('UC-18: the owner finds the money, checks it, and confirms it', (
    tester,
  ) async {
    await tester.runAsync(open);
    await start(tester, _session('owner', AppMode.owner));

    await tester.tap(find.byKey(const Key('remittances_to_check_card')));
    await settle(tester);
    expect(find.text('Rp500.000'), findsWidgets);
    expect(find.text('Dari Dadan, Kebun Simpang'), findsOneWidget);
    expect(find.text('8 Juni 2027'), findsOneWidget);

    // Ask first: both statements stay on record and the money stays open.
    final question = find.byKey(const Key('check_remittance_question'));
    await tester.scrollUntilVisible(question, 200);
    await tester.tap(question);
    await settle(tester);
    await tester.tap(find.byKey(const Key('check_remittance_reason_save')));
    await tester.pump();
    expect(find.text('Tulis dulu keterangannya.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('check_remittance_reason_field')),
      'Belum masuk',
    );
    await tester.tap(find.byKey(const Key('check_remittance_reason_save')));
    await settle(tester);
    expect(question, findsNothing);

    final received = find.byKey(const Key('check_remittance_received'));
    await tester.scrollUntilVisible(received, 200);
    await tester.tap(received);
    await settle(tester);
    final row = await tester.runAsync(
      () => db.get('SELECT status FROM setoran'),
    );
    expect(row!['status'], 'diterima');
    final balance = await tester.runAsync(
      () => db.get(
        "SELECT SUM(efek_bagian) AS sisa FROM buku_kas WHERE buku = 'penggarap_pemilik'",
      ),
    );
    expect(balance!['sisa'], 0);
    expect(find.byKey(const Key('check_remittance_undo')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await stop(tester);
  });

  testWidgets('UC-18: the worker may only cancel before it is confirmed', (
    tester,
  ) async {
    await tester.runAsync(open);
    final app = await start(tester, _session('worker', AppMode.worker));
    app
        .read(routerProvider)
        .push(checkRemittancePath(garden.remittanceId))
        .ignore();
    await settle(tester);
    expect(find.byKey(const Key('check_remittance_received')), findsNothing);
    final cancel = find.byKey(const Key('check_remittance_cancel'));
    await tester.scrollUntilVisible(cancel, 200);
    await tester.tap(cancel);
    await settle(tester);
    expect(find.text('Setoran ini dibatalkan'), findsOneWidget);
    expect(cancel, findsNothing);
    await stop(tester);
  });

  testWidgets('UC-20-T4: every link in a notification opens its page', (
    tester,
  ) async {
    await tester.runAsync(open);
    Future<void> check(
      UserSession as,
      Map<String, String> screenByRoute,
    ) async {
      final app = await start(tester, as);
      final router = app.read(routerProvider);
      for (final MapEntry(key: route, value: screen) in screenByRoute.entries) {
        router.push(route).ignore();
        await settle(tester);
        expect(find.byKey(Key(screen)), findsOneWidget, reason: route);
        expect(
          find.byKey(const Key('route_fallback_screen')),
          findsNothing,
          reason: route,
        );
        router.pop();
        await settle(tester);
      }
      await stop(tester);
    }

    await check(_session('owner', AppMode.owner), {
      '/remittances/check/${garden.remittanceId}': 'check_remittance_screen',
      '/garden/inspect?receiptId=${garden.receiptId}': 'inspect_report_screen',
      '/garden/calendar?plotId=${garden.plotId}': 'calendar_screen',
      '/garden/tenancy/stop?tenancyId=${garden.tenancyId}':
          'stop_tenancy_screen',
      '/owner/plots/${garden.plotId}': 'plot_detail_screen',
    });
    await check(_session('worker', AppMode.worker), {
      '/garden/answer-idle?tenancyId=${garden.tenancyId}': 'answer_idle_screen',
      '/garden/answer-idle': 'answer_idle_screen',
      '/garden/calendar?plotId=${garden.plotId}': 'calendar_screen',
    });
  });

  test('UC-18: the report page gets the money, deadline, and checks', () async {
    await open();
    Future<void> confirm() =>
        RemittanceRepository(
          db: db,
          idGenerator: _ids,
          clock: _clock,
        ).confirmRemittanceReceived(
          remittanceId: garden.remittanceId,
          actorAccountId: 'owner',
          deviceCode: 'HP01',
        );
    Future<dynamic> load(String accountId, DateTime now) =>
        loadInspectReportArgs(
          db,
          plotReceiptId: garden.receiptId,
          accountId: accountId,
          nowUtc: now,
        );

    final late = await load('owner', DateTime.utc(2027, 6, 13));
    expect(late.isOwner, isTrue);
    expect(late.pendingRemittance.id, garden.remittanceId);
    expect(late.deadline.daysLate, 2);
    expect(late.proofStatus.status, ProofStatus.sufficientProof);
    expect((await load('worker', _clock.nowUtc())).isOwner, isFalse);

    await confirm();
    final done = await load('owner', DateTime.utc(2027, 6, 13));
    expect(done.deadline.isLate, isFalse);
    expect(done.proofStatus.status, ProofStatus.verified);

    // K7: the worker never learns about the owner's price reference.
    await db.execute(
      "INSERT INTO acuan_harga (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, tanggal, harga_per_kg) VALUES ('a', '2027-06-01T00:00:00Z', 'owner', 'HP01', ?, '2027-06-01', 20000)",
      [garden.plotId],
    );
    bool hasReference(dynamic args) =>
        (args.findings as List).any((f) => f.type == 'harga_berbeda_acuan');
    expect(hasReference(await load('owner', _clock.nowUtc())), isTrue);
    expect(hasReference(await load('worker', _clock.nowUtc())), isFalse);
  });

  test('UC-21 K3: only plots the account works on keep a reminder', () async {
    await open();
    final adapter = InMemoryLocalNotificationAdapter();
    final calendar = CalendarRepository(
      db: db,
      clock: _clock,
      idGenerator: _ids,
      reminderScheduler: LocalReminderScheduler(adapter: adapter),
    );
    final schedules = await calendar.seedDefaultSchedulesForPlot(
      plotId: garden.plotId,
      commodity: PlotCommodity.rubber,
      actorAccountId: 'owner',
      deviceCode: 'HP01',
    );
    await db.execute(
      "UPDATE jadwal_kebun SET tanggal_berikutnya = '2027-07-01' WHERE id = ?",
      [schedules.first.id],
    );
    Future<void> refresh(String accountId) => refreshWorkerReminders(
      calendar: calendar,
      adapter: adapter,
      accountId: accountId,
    );

    await refresh('worker');
    expect(adapter.active.values.single.triggerDateYmd, '2027-06-28');
    await refresh('owner');
    expect(adapter.active, isEmpty);
    await refresh('worker');
    await db.execute("UPDATE garapan SET status = 'selesai'");
    await refresh('worker');
    expect(adapter.active, isEmpty);
  });

  test('UC-21: Android is allowed to fire scheduled reminders', () async {
    await open();
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('.ScheduledNotificationReceiver"'));
    expect(manifest, contains('.ScheduledNotificationBootReceiver"'));
    expect(manifest, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
  });
}
