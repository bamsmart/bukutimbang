import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/notifications/local_reminder_scheduler.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/data/calendar_repository.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/calendar/ui/calendar_screen.dart';
import 'package:bukutimbang/features/calendar/ui/schedule_settings_screen.dart';
import 'package:bukutimbang/features/calendar/ui/task_detail_screen.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FixedClock implements Clock {
  DateTime _now;
  _FixedClock(this._now);

  void setNow(DateTime dt) => _now = dt;

  @override
  DateTime nowUtc() => _now.toUtc();

  @override
  String nowIsoUtc() => _now.toUtc().toIso8601String();
}

class _SequentialIdGenerator implements IdGenerator {
  int _counter = 0;

  @override
  String nextId() {
    _counter++;
    return 'cal-id-${_counter.toString().padLeft(4, '0')}';
  }
}

void main() {
  group('UC-21-T1 & T2: Domain schedule calculations & defaults', () {
    test('K1: default schedules match exact rules for rubber (4) and oil palm (6)', () {
      final rubber = defaultSchedulesForCommodity(PlotCommodity.rubber);
      expect(rubber.length, 4);
      expect(
        rubber.map((e) => (e.taskName, e.intervalDays)).toList(),
        [
          ('Pemupukan', 182),
          ('Penyiangan', 90),
          ('Periksa hama', 30),
          ('Alat dan jalan', 365),
        ],
      );

      final palm = defaultSchedulesForCommodity(PlotCommodity.oilPalm);
      expect(palm.length, 6);
      expect(
        palm.map((e) => (e.taskName, e.intervalDays)).toList(),
        [
          ('Pemupukan', 182),
          ('Piringan', 60),
          ('Gawangan', 90),
          ('Pangkas pelepah', 240),
          ('Periksa hama', 30),
          ('Alat dan jalan', 365),
        ],
      );
    });

    test('K2: next schedule date calculated from actual completion date (Jul 10, not Jul 1)', () {
      final nextFromActual = calculateNextScheduleDate(
        completedDateYmd: '2026-07-10',
        intervalDays: 182,
      );
      expect(nextFromActual, '2027-01-08');
      expect(
        nextFromActual,
        isNot(calculateNextScheduleDate(completedDateYmd: '2026-07-01', intervalDays: 182)),
      );
    });

    test('T1: overdue after >7 days without update; skipped/done stay terminal', () {
      // Exactly 7 days late -> still scheduled
      expect(
        evaluateEffectiveActivityStatus(
          storedStatus: CareActivityStatus.scheduled,
          plannedDateYmd: '2026-07-01',
          todayYmd: '2026-07-08',
        ),
        CareActivityStatus.scheduled,
      );
      // 8 days late -> overdue
      expect(
        evaluateEffectiveActivityStatus(
          storedStatus: CareActivityStatus.approved,
          plannedDateYmd: '2026-07-01',
          todayYmd: '2026-07-09',
        ),
        CareActivityStatus.overdue,
      );
      // Done & skipped remain unchanged even months later
      expect(
        evaluateEffectiveActivityStatus(
          storedStatus: CareActivityStatus.done,
          plannedDateYmd: '2026-07-01',
          todayYmd: '2026-10-01',
        ),
        CareActivityStatus.done,
      );
      expect(
        evaluateEffectiveActivityStatus(
          storedStatus: CareActivityStatus.skipped,
          plannedDateYmd: '2026-07-01',
          todayYmd: '2026-10-01',
        ),
        CareActivityStatus.skipped,
      );
      // Skip advances from planned date
      expect(
        calculateNextDateAfterSkip(
          plannedDateYmd: '2026-07-01',
          intervalDays: 90,
        ),
        '2026-09-29',
      );
    });

    test('K4: completion validation enforces camera photo or cannotPhotograph+reason & manual fertilizer amount', () {
      // No photo, no toggle -> blocked
      final blocked = validateActivityCompletion(
        taskName: 'Pemupukan',
        photoPath: null,
        fromCamera: true,
        cannotPhotograph: false,
        cannotPhotographReason: null,
        usedQuantity: 5,
      );
      expect(blocked.isValid, isFalse);

      // Gallery photo -> blocked (in-app camera only)
      final gallery = validateActivityCompletion(
        taskName: 'Penyiangan',
        photoPath: 'gallery/x.jpg',
        fromCamera: false,
        cannotPhotograph: false,
        cannotPhotographReason: null,
        usedQuantity: null,
      );
      expect(gallery.isValid, isFalse);

      // Cannot photograph without reason -> blocked
      final noReason = validateActivityCompletion(
        taskName: 'Pemupukan',
        photoPath: null,
        fromCamera: true,
        cannotPhotograph: true,
        cannotPhotographReason: '   ',
        usedQuantity: 5,
      );
      expect(noReason.isValid, isFalse);

      // Cannot photograph with reason, but missing fertilizer quantity -> blocked
      final noQty = validateActivityCompletion(
        taskName: 'Pemupukan',
        photoPath: null,
        fromCamera: true,
        cannotPhotograph: true,
        cannotPhotographReason: 'Kamera retak',
        usedQuantity: null,
      );
      expect(noQty.isValid, isFalse);

      // Valid cannot-photograph with reason + manual fertilizer quantity
      final okNoPhoto = validateActivityCompletion(
        taskName: 'Pemupukan',
        photoPath: null,
        fromCamera: true,
        cannotPhotograph: true,
        cannotPhotographReason: 'Kamera retak',
        usedQuantity: 7,
      );
      expect(okNoPhoto.isValid, isTrue);

      // Photo > 1 km outside plot -> allowed but flagged outside plot
      final outside = validateActivityCompletion(
        taskName: 'Penyiangan',
        photoPath: 'kamera/1.jpg',
        fromCamera: true,
        cannotPhotograph: false,
        cannotPhotographReason: null,
        usedQuantity: null,
        photoLat: 0.50,
        photoLng: 101.40,
        plotLat: 0.52,
        plotLng: 101.40,
      );
      expect(outside.isValid, isTrue);
      expect(outside.photoOutsidePlot, isTrue);
    });

    test('Resting vs closed plot notification rules', () {
      expect(
        shouldSendScheduleNotifications(
          plotStatus: PlotStatus.resting,
          scheduleActive: true,
        ),
        isTrue,
      );
      expect(
        shouldSendScheduleNotifications(
          plotStatus: PlotStatus.resting,
          scheduleActive: false,
        ),
        isFalse,
      );
      expect(
        shouldSendScheduleNotifications(
          plotStatus: PlotStatus.closed,
          scheduleActive: true,
        ),
        isFalse,
      );
    });
  });

  group('UC-21-T3: Local reminder scheduler (offline / airplane mode)', () {
    test('K3: schedules 3 days prior offline, cancels old on change, marks unapproved', () async {
      final adapter = InMemoryLocalNotificationAdapter();
      final scheduler = LocalReminderScheduler(adapter: adapter);

      const sched1 = PlotSchedule(
        id: 'sched-1',
        plotId: 'plot-1',
        taskName: 'Pemupukan',
        intervalDays: 182,
        nextDateYmd: '2026-07-01',
        active: true,
        createdAt: '2026-01-01T00:00:00Z',
      );

      // Unapproved by owner -> still reminds 3 days before with "belum disetujui"
      final rem1 = await scheduler.syncScheduleReminder(
        schedule: sched1,
        plotName: 'Kebun Karet Utara',
        plotStatus: PlotStatus.active,
        ownerApproved: false,
      );
      expect(rem1, isNotNull);
      expect(rem1!.triggerDateYmd, '2026-06-28');
      expect(rem1.title, contains('belum disetujui'));
      expect(adapter.dueOn('2026-06-28').length, 1);

      // Date postponed to 2026-07-15 -> old reminder cancelled and replaced
      const sched2 = PlotSchedule(
        id: 'sched-1',
        plotId: 'plot-1',
        taskName: 'Pemupukan',
        intervalDays: 182,
        nextDateYmd: '2026-07-15',
        active: true,
        createdAt: '2026-01-01T00:00:00Z',
      );
      final rem2 = await scheduler.syncScheduleReminder(
        schedule: sched2,
        plotName: 'Kebun Karet Utara',
        plotStatus: PlotStatus.active,
        ownerApproved: true,
      );
      expect(adapter.cancelledIds, contains(reminderIdForSchedule('sched-1')));
      expect(adapter.dueOn('2026-06-28'), isEmpty);
      expect(adapter.dueOn('2026-07-12').single.title, isNot(contains('belum disetujui')));
      expect(rem2!.triggerDateYmd, '2026-07-12');

      // Plot closed -> reminder cancelled and not re-scheduled
      final remClosed = await scheduler.syncScheduleReminder(
        schedule: sched2,
        plotName: 'Kebun Karet Utara',
        plotStatus: PlotStatus.closed,
        ownerApproved: true,
      );
      expect(remClosed, isNull);
      expect(adapter.active, isEmpty);
    });
  });

  group('UC-21 SQLite repository integration (K1, K2, K4, T1-T4)', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late _FixedClock clock;
    late _SequentialIdGenerator ids;
    late InMemoryLocalNotificationAdapter notifAdapter;
    late PlotRepository plotRepo;
    late CalendarRepository calRepo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('uc21_cal_test_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'uc21.sqlite'));
      clock = _FixedClock(DateTime.utc(2026, 7, 1, 8, 0));
      ids = _SequentialIdGenerator();
      notifAdapter = InMemoryLocalNotificationAdapter();
      plotRepo = PlotRepository(db: db, idGenerator: ids, clock: clock);
      calRepo = CalendarRepository(
        db: db,
        idGenerator: ids,
        clock: clock,
        reminderScheduler: LocalReminderScheduler(adapter: notifAdapter),
      );
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('K1 + K2 + T3 + T4: rubber plot seeds 4 schedules, owner edits, worker blocked from editing interval, completion shifts next date from Jul 10', () async {
      final reg = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-1',
        plotName: 'Kebun Karet A',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.withApp,
        workerName: 'Budi',
        ownerShareBp: 5000,
      );

      // K1: 4 default schedules seeded automatically on rubber plot creation
      final schedules = await calRepo.listSchedulesForPlot(reg.plot.id);
      expect(schedules.length, 4);
      final pupuk = schedules.firstWhere((s) => s.taskName == 'Pemupukan');
      expect(pupuk.intervalDays, 182);
      expect(pupuk.nextDateYmd, isNull);

      // T4: Worker cannot modify recurrence interval
      expect(
        () => calRepo.updateScheduleByOwner(
          scheduleId: pupuk.id,
          actorAccountId: 'worker-1',
          intervalDays: 300,
        ),
        throwsA(isA<OwnerOnlyScheduleException>()),
      );

      // Owner sets first date to 2026-07-01 & estimated cost Rp3.300.000
      final updatedSched = await calRepo.updateScheduleByOwner(
        scheduleId: pupuk.id,
        actorAccountId: 'owner-1',
        nextDateYmd: '2026-07-01',
        estimatedCostRupiah: 3300000,
      );
      expect(updatedSched.nextDateYmd, '2026-07-01');
      expect(notifAdapter.dueOn('2026-06-28').length, 1);

      // Create activity for 2026-07-01 and complete late on 2026-07-10 (K2)
      final act = await calRepo.createActivity(
        plotId: reg.plot.id,
        scheduleId: pupuk.id,
        taskName: 'Pemupukan',
        plannedDateYmd: '2026-07-01',
        actorAccountId: 'owner-1',
        deviceCode: 'dev-1',
      );
      final done = await calRepo.completeActivity(
        activityId: act.id,
        actorAccountId: 'worker-1',
        deviceCode: 'dev-w',
        completedDateYmd: '2026-07-10',
        photoPath: 'kamera/pupuk-jul10.jpg',
        fromCamera: true,
        usedQuantity: 10,
        unit: 'karung',
      );

      // K2: Next schedule date calculated from 2026-07-10 (+182d = 2027-01-08)
      expect(done.nextScheduleDateYmd, '2027-01-08');
      final reloaded = (await calRepo.listSchedulesForPlot(reg.plot.id))
          .firstWhere((s) => s.id == pupuk.id);
      expect(reloaded.nextDateYmd, '2027-01-08');
      // Old reminder (2026-06-28) replaced by new reminder (2027-01-05)
      expect(notifAdapter.dueOn('2026-06-28'), isEmpty);
      expect(notifAdapter.dueOn('2027-01-05').length, 1);

      // Photo enqueued into antrean_foto
      final queue = await db.getAll(
        "SELECT * FROM antrean_foto WHERE tabel = 'kegiatan_kebun' AND baris_id = ?",
        [act.id],
      );
      expect(queue.length, 1);
    });

    test('T1: postpone and skip persist reason and update schedule dates', () async {
      final reg = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-1',
        plotName: 'Kebun Sawit B',
        commodity: PlotCommodity.oilPalm,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.self,
      );
      final schedules = await calRepo.listSchedulesForPlot(reg.plot.id);
      expect(schedules.length, 6);
      final piringan = schedules.firstWhere((s) => s.taskName == 'Piringan');

      final act = await calRepo.createActivity(
        plotId: reg.plot.id,
        scheduleId: piringan.id,
        taskName: 'Piringan',
        plannedDateYmd: '2026-07-01',
        actorAccountId: 'owner-1',
        deviceCode: 'dev-1',
      );

      await calRepo.postponeActivity(
        activityId: act.id,
        newPlannedDateYmd: '2026-07-12',
        reason: 'Hujan deras',
      );
      var list = await calRepo.listActivitiesForPlot(
        reg.plot.id,
        todayYmd: '2026-07-05',
      );
      expect(list.single.status, CareActivityStatus.postponed);
      expect(list.single.plannedDateYmd, '2026-07-12');
      expect(list.single.reason, 'Hujan deras');

      final nextAfterSkip = await calRepo.skipActivity(
        activityId: act.id,
        reason: 'Sudah dibersihkan minggu lalu',
      );
      expect(nextAfterSkip, '2026-09-10'); // 2026-07-12 + 60 days
      list = await calRepo.listActivitiesForPlot(
        reg.plot.id,
        todayYmd: '2026-08-01',
      );
      expect(list.single.status, CareActivityStatus.skipped);
    });

    test('T4: multi-plot worker list sorts tasks across two plots with plot filter', () async {
      final p1 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pemilik 1',
        deviceCode: 'd1',
        plotName: 'Kebun Utara',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.self,
      );
      final p2 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pemilik 1',
        deviceCode: 'd1',
        plotName: 'Kebun Selatan',
        commodity: PlotCommodity.oilPalm,
        areaM2: 15000,
        workerSetupMode: WorkerSetupMode.self,
      );

      await calRepo.createActivity(
        plotId: p1.plot.id,
        taskName: 'Penyiangan',
        plannedDateYmd: '2026-07-20',
        actorAccountId: 'owner-1',
        deviceCode: 'd1',
      );
      await calRepo.createActivity(
        plotId: p2.plot.id,
        taskName: 'Piringan',
        plannedDateYmd: '2026-07-05',
        actorAccountId: 'owner-1',
        deviceCode: 'd1',
      );

      final allTasks = await calRepo.listActivitiesForWorker(
        workerAccountId: 'owner-1',
        todayYmd: '2026-07-01',
      );
      expect(allTasks.length, 2);
      expect(allTasks[0].taskName, 'Piringan');
      expect(allTasks[0].plotName, 'Kebun Selatan');
      expect(allTasks[1].taskName, 'Penyiangan');
      expect(allTasks[1].plotName, 'Kebun Utara');

      final filtered = await calRepo.listActivitiesForWorker(
        workerAccountId: 'owner-1',
        filterPlotId: p1.plot.id,
        todayYmd: '2026-07-01',
      );
      expect(filtered.length, 1);
      expect(filtered.single.plotName, 'Kebun Utara');
    });
  });

  group('UC-21-T4 Widget tests', () {
    Widget wrap(Widget child) {
      return ProviderScope(
        child: MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
      );
    }

    testWidgets('Worker calendar displays tasks from 2 plots sorted by date with working plot filter', (tester) async {
      final activities = [
        const CareActivity(
          id: 'a-late',
          plotId: 'plot-1',
          plotName: 'Kebun Karet A',
          commodity: PlotCommodity.rubber,
          taskName: 'Penyiangan',
          plannedDateYmd: '2026-07-20',
          status: CareActivityStatus.scheduled,
          createdAt: '2026-07-01T00:00:00Z',
        ),
        const CareActivity(
          id: 'a-early',
          plotId: 'plot-2',
          plotName: 'Kebun Sawit B',
          commodity: PlotCommodity.oilPalm,
          taskName: 'Piringan',
          plannedDateYmd: '2026-07-05',
          status: CareActivityStatus.approved,
          createdAt: '2026-07-01T00:00:00Z',
        ),
      ];

      await tester.pumpWidget(
        wrap(
          CalendarScreen(
            args: const CalendarScreenArgs(
              isOwner: false,
              actorAccountId: 'worker-1',
              deviceCode: 'dev-w',
            ),
            preloadedActivities: activities,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Worker has no owner settings button
      expect(find.byKey(const Key('open_schedule_settings_button')), findsNothing);
      // Both plots shown with plot names
      expect(find.text('Kebun Sawit B'), findsWidgets);
      expect(find.text('Kebun Karet A'), findsWidgets);
      // Filter to plot-1 only
      await tester.tap(find.byKey(const Key('calendar_filter_plot_plot-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('calendar_activity_a-late')), findsOneWidget);
      expect(find.byKey(const Key('calendar_activity_a-early')), findsNothing);
    });

    testWidgets('ScheduleSettingsScreen disables interval editing for worker', (tester) async {
      const sched = PlotSchedule(
        id: 's1',
        plotId: 'plot-1',
        taskName: 'Pemupukan',
        intervalDays: 182,
        nextDateYmd: '2026-07-01',
        active: true,
        createdAt: '2026-01-01T00:00:00Z',
      );
      await tester.pumpWidget(
        wrap(
          const ScheduleSettingsScreen(
            args: ScheduleSettingsArgs(
              schedule: sched,
              isOwner: false,
              actorAccountId: 'worker-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('owner_only_interval_notice')), findsOneWidget);
      expect(find.byKey(const Key('schedule_save_button')), findsNothing);
      final tf = tester.widget<TextField>(
        find.byKey(const Key('schedule_interval_field')),
      );
      expect(tf.enabled, isFalse);
    });

    testWidgets('K4: TaskDetailScreen blocks fertilizing completion without photo until cannotPhotograph+reason & quantity filled', (tester) async {
      ActivityCompletionSubmission? submitted;
      const act = CareActivity(
        id: 'act-pupuk',
        plotId: 'plot-1',
        plotName: 'Kebun Karet A',
        commodity: PlotCommodity.rubber,
        taskName: 'Pemupukan',
        plannedDateYmd: '2026-07-01',
        status: CareActivityStatus.approved,
        createdAt: '2026-06-20T00:00:00Z',
      );

      await tester.pumpWidget(
        wrap(
          TaskDetailScreen(
            args: const TaskDetailArgs(
              activity: act,
              isOwner: false,
              actorAccountId: 'worker-1',
              deviceCode: 'dev-w',
            ),
            onCompleteOverride: (s) async => submitted = s,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Selesai with no photo -> blocked with error
      await tester.ensureVisible(find.byKey(const Key('task_complete_button')));
      await tester.tap(find.byKey(const Key('task_complete_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('task_completion_error')), findsOneWidget);
      expect(submitted, isNull);

      // Enter manual fertilizer quantity, toggle "Tidak bisa memotret", fill reason
      await tester.enterText(find.byKey(const Key('fertilizer_amount_field')), '7');
      await tester.tap(find.byKey(const Key('task_cannot_photograph_switch')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('task_cannot_photograph_reason_field')),
        'HP basah hujan',
      );
      await tester.ensureVisible(find.byKey(const Key('task_complete_button')));
      await tester.tap(find.byKey(const Key('task_complete_button')));
      await tester.pumpAndSettle();

      expect(submitted, isNotNull);
      expect(submitted!.cannotPhotograph, isTrue);
      expect(submitted!.cannotPhotographReason, 'HP basah hujan');
      expect(submitted!.usedQuantity, 7);
    });
  });

  group('UC-21-T5 & T6: Edge Function & RLS verification', () {
    test('kabar-jadwal-kebun handles 14-day deduped approval & 7-day overdue', () {
      final fn = File('supabase/functions/kabar-jadwal-kebun/index.ts')
          .readAsStringSync();
      expect(fn, contains('OWNER_APPROVAL_LEAD_DAYS = 14'));
      expect(fn, contains('OVERDUE_GRACE_DAYS = 7'));
      expect(fn, contains('jadwal_setuju:'));
      expect(fn, contains('log_kabar_harian'));
      expect(fn, contains("plot.status === 'berhenti'"));
    });

    test('UC-21 RLS SQL enforces cross-plot isolation and owner-only jadwal_kebun writes', () {
      final sql = File(
        'supabase/migrations/20261229000013_uc21_calendar_rls.sql',
      ).readAsStringSync();
      expect(sql, contains('ENABLE ROW LEVEL SECURITY'));
      expect(sql, contains('jadwal_kebun_insert_owner_only'));
      expect(sql, contains('jadwal_kebun_update_owner_only'));
      expect(sql, contains('kegiatan_kebun_select_owner_or_worker'));
    });
  });
}
