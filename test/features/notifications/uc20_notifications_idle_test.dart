import 'dart:async';
import 'dart:io';

import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/notifications/notification_token_manager.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/notifications/data/notification_repository.dart';
import 'package:bukutimbang/features/notifications/domain/idle_schedule.dart';
import 'package:bukutimbang/features/notifications/domain/notification_models.dart';
import 'package:bukutimbang/features/notifications/ui/answer_idle_screen.dart';
import 'package:bukutimbang/features/notifications/ui/notifications_screen.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

import '../../helpers/date_field.dart';

class _SeqId implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'u20-${++_n}';
}

class _FixedClock implements Clock {
  final String iso;
  const _FixedClock(this.iso);
  @override
  DateTime nowUtc() => DateTime.parse(iso).toUtc();
  @override
  String nowIsoUtc() => iso;
}

class _FakePushAdapter implements PushMessagingAdapter {
  String? currentToken;
  bool deleted = false;
  final StreamController<String> _refresh = StreamController<String>.broadcast();

  _FakePushAdapter(this.currentToken);

  void emitRefresh(String newToken) {
    currentToken = newToken;
    _refresh.add(newToken);
  }

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<String?> getToken() async => currentToken;

  @override
  Stream<String> get onTokenRefresh => _refresh.stream;

  @override
  Future<void> deleteToken() async {
    deleted = true;
    currentToken = null;
  }

  Future<void> close() => _refresh.close();
}

Future<({PowerSyncDatabase db, Directory tempDir})> _openTempDb() async {
  final dir = await Directory.systemTemp.createTemp('bt_uc20_');
  final db = await openLocalDatabase(path: p.join(dir.path, 'test.db'));
  return (db: db, tempDir: dir);
}

Widget _wrapUi(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      locale: const Locale('id'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  group('UC-20-T1: Push token sync, refresh, and clearing on sign-out', () {
    test('saves initial token, updates on refresh, and clears token_kabar to NULL on sign-out', () async {
      final setup = await _openTempDb();
      final adapter = _FakePushAdapter('fcm-token-v1');
      addTearDown(() async {
        await adapter.close();
        await setup.db.close();
        await setup.tempDir.delete(recursive: true);
      });

      await setup.db.execute(
        '''
        INSERT INTO perangkat (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          akun_id, token_kabar, nama_hp, terakhir_tersambung
        ) VALUES ('dev-1', '2026-06-01T00:00:00Z', 'acc-1', 'hp-1', 'acc-1', NULL, 'Redmi', '2026-06-01T00:00:00Z')
        ''',
      );

      final manager = NotificationTokenManager(db: setup.db, adapter: adapter);
      await manager.syncTokenForDevice('dev-1');
      expect(await manager.readStoredToken('dev-1'), 'fcm-token-v1');

      // Token refresh updates SQLite
      adapter.emitRefresh('fcm-token-v2');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await manager.readStoredToken('dev-1'), 'fcm-token-v2');

      // Sign-out clears token_kabar to NULL and calls deleteToken
      await manager.clearTokenForDevice('dev-1');
      expect(await manager.readStoredToken('dev-1'), isNull);
      expect(adapter.deleted, isTrue);
    });
  });

  group('UC-20-T2: Lock-screen privacy (NO money amounts) & plot name always included', () {
    test('strips Rupiah/IDR/money figures and guarantees plot name in body', () {
      final payload = buildSafeNotificationPayload(
        recipientAccountId: 'owner-1',
        type: NotificationType.remittanceSent,
        plotName: 'Kebun Simpang',
        title: 'Setoran Rp665.000 dikirim',
        body: 'Penggarap mengirim Rp 665.000 atau 665.000 rupiah hari ini.',
      );
      expect(containsMoneyAmount(payload.title), isFalse);
      expect(containsMoneyAmount(payload.body), isFalse);
      expect(payload.body, contains('Kebun Simpang'));
    });

    test('kirim-kabar Edge Function sanitizes money amounts and checks revoked devices', () {
      final ts =
          File('supabase/functions/kirim-kabar/index.ts').readAsStringSync();
      expect(ts, contains('sanitizeLockScreenText'));
      expect(ts, contains('MONEY_REGEX'));
      expect(ts, contains('dikeluarkan_pada'));
      expect(ts, contains('pemberitahuan'));
    });
  });

  group('UC-20-T3: Idle schedule day 14/15/17, K1–K5, deduplication, remittance & unsold reminders', () {
    test('day 14 no alert, K1 day 15 worker only, K2 day 17 owner once without duplicates', () {
      // Day 14 (2026-06-01 -> 2026-06-15 = 14 days, limit 14) -> NO alert
      final day14 = evaluateIdleScheduleAlerts(
        todayUtc: DateTime.utc(2026, 6, 15),
        tenancies: const [
          TenancyIdleCheckInput(
            plotId: 'p-1',
            plotName: 'Kebun Simpang',
            plotStatus: PlotStatus.active,
            maxIdleDays: 14,
            tenancyId: 't-1',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-1',
            workerAccountId: 'worker-1',
            referenceDateYmd: '2026-06-01',
          ),
        ],
      );
      expect(day14, isEmpty);

      // K1: Day 15 (2026-06-16) -> ONLY worker gets alert, phrased as question with plot name
      final day15 = evaluateIdleScheduleAlerts(
        todayUtc: DateTime.utc(2026, 6, 16),
        tenancies: const [
          TenancyIdleCheckInput(
            plotId: 'p-1',
            plotName: 'Kebun Simpang',
            plotStatus: PlotStatus.active,
            maxIdleDays: 14,
            tenancyId: 't-1',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-1',
            workerAccountId: 'worker-1',
            referenceDateYmd: '2026-06-01',
          ),
        ],
      );
      expect(day15.length, 1);
      expect(day15.first.payload.recipientAccountId, 'worker-1');
      expect(day15.first.payload.type, NotificationType.idleScheduleWorker);
      expect(day15.first.payload.body, contains('Kebun Simpang'));
      expect(day15.first.payload.body, contains('?'));

      // K2: Day 17 (2 days after worker reminded on 2026-06-16, no answer) -> ONE owner alert
      final day17 = evaluateIdleScheduleAlerts(
        todayUtc: DateTime.utc(2026, 6, 18),
        tenancies: [
          TenancyIdleCheckInput(
            plotId: 'p-1',
            plotName: 'Kebun Simpang',
            plotStatus: PlotStatus.active,
            maxIdleDays: 14,
            tenancyId: 't-1',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-1',
            workerAccountId: 'worker-1',
            referenceDateYmd: '2026-06-01',
            workerRemindedDateYmd: '2026-06-16',
            sentNotificationKeys: {day15.first.dedupKey},
          ),
        ],
      );
      expect(day17.length, 1);
      expect(day17.first.payload.recipientAccountId, 'owner-1');
      expect(day17.first.payload.type, NotificationType.idleScheduleOwner);

      // Deduplication: running day 18 with owner dedupKey already sent -> ZERO new alerts!
      final day18 = evaluateIdleScheduleAlerts(
        todayUtc: DateTime.utc(2026, 6, 19),
        tenancies: [
          TenancyIdleCheckInput(
            plotId: 'p-1',
            plotName: 'Kebun Simpang',
            plotStatus: PlotStatus.active,
            maxIdleDays: 14,
            tenancyId: 't-1',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-1',
            workerAccountId: 'worker-1',
            referenceDateYmd: '2026-06-01',
            workerRemindedDateYmd: '2026-06-16',
            sentNotificationKeys: {day15.first.dedupKey, day17.first.dedupKey},
          ),
        ],
      );
      expect(day18, isEmpty);
    });

    test('K3 resting/closed plot gets no alert; K4 two plots & K5 two workers alert ONLY idle tenancy', () {
      final alerts = evaluateIdleScheduleAlerts(
        todayUtc: DateTime.utc(2026, 6, 20),
        tenancies: const [
          // K3: resting plot -> skipped
          TenancyIdleCheckInput(
            plotId: 'p-rest',
            plotName: 'Kebun Istirahat',
            plotStatus: PlotStatus.resting,
            maxIdleDays: 14,
            tenancyId: 't-rest',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-1',
            workerAccountId: 'worker-1',
            referenceDateYmd: '2026-05-01',
          ),
          // K4: worker-1 has 2 plots: p-active sold June 18 (not idle), p-idle sold June 1 (idle!)
          TenancyIdleCheckInput(
            plotId: 'p-active',
            plotName: 'Kebun Aktif',
            plotStatus: PlotStatus.active,
            maxIdleDays: 14,
            tenancyId: 't-active',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-1',
            workerAccountId: 'worker-1',
            referenceDateYmd: '2026-06-18',
          ),
          TenancyIdleCheckInput(
            plotId: 'p-idle',
            plotName: 'Kebun Kosong',
            plotStatus: PlotStatus.active,
            maxIdleDays: 14,
            tenancyId: 't-idle',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-1',
            workerAccountId: 'worker-1',
            referenceDateYmd: '2026-06-01',
          ),
          // K5: same plot p-shared has worker-a (sold June 18) and worker-b (sold June 1 -> idle!)
          TenancyIdleCheckInput(
            plotId: 'p-shared',
            plotName: 'Kebun Bersama',
            plotStatus: PlotStatus.active,
            maxIdleDays: 14,
            tenancyId: 't-wa',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-1',
            workerAccountId: 'worker-a',
            referenceDateYmd: '2026-06-18',
          ),
          TenancyIdleCheckInput(
            plotId: 'p-shared',
            plotName: 'Kebun Bersama',
            plotStatus: PlotStatus.active,
            maxIdleDays: 14,
            tenancyId: 't-wb',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-1',
            workerAccountId: 'worker-b',
            referenceDateYmd: '2026-06-01',
          ),
          // Worker without account -> direct owner alert
          TenancyIdleCheckInput(
            plotId: 'p-noapp',
            plotName: 'Kebun Tanpa HP',
            plotStatus: PlotStatus.active,
            maxIdleDays: 14,
            tenancyId: 't-noapp',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-2',
            workerAccountId: null,
            referenceDateYmd: '2026-06-01',
          ),
        ],
      );

      expect(alerts.length, 3);
      expect(
        alerts.map((a) => (a.payload.recipientAccountId, a.payload.type)).toSet(),
        {
          ('worker-1', NotificationType.idleScheduleWorker),
          ('worker-b', NotificationType.idleScheduleWorker),
          ('owner-2', NotificationType.idleScheduleOwner),
        },
      );
      // Verify Kebun Aktif and Kebun Istirahat are NEVER mentioned
      for (final a in alerts) {
        expect(a.payload.body, isNot(contains('Kebun Aktif')));
        expect(a.payload.body, isNot(contains('Kebun Istirahat')));
      }
    });

    test('remittance reminders and >7d unsold harvest reminders contain zero money amounts', () {
      final remAlerts = evaluateRemittanceReminders(
        todayUtc: DateTime.utc(2026, 6, 4),
        items: const [
          // Day 3 of limit 3 -> worker due today
          RemittanceReminderInput(
            plotReceiptId: 'nl-due',
            plotName: 'Kebun A',
            ownerAccountId: 'o-1',
            workerAccountId: 'w-1',
            deadlineStartYmd: '2026-06-01',
            maxRemitDays: 3,
            remainingOwnerShareRupiah: 665000,
          ),
          // Day 4 of limit 3 -> owner overdue
          RemittanceReminderInput(
            plotReceiptId: 'nl-late',
            plotName: 'Kebun B',
            ownerAccountId: 'o-1',
            workerAccountId: 'w-1',
            deadlineStartYmd: '2026-05-31',
            maxRemitDays: 3,
            remainingOwnerShareRupiah: 500000,
          ),
        ],
      );
      expect(remAlerts.length, 2);
      for (final a in remAlerts) {
        expect(containsMoneyAmount(a.payload.body), isFalse);
      }

      final unsoldAlerts = evaluateUnsoldHarvestReminders(
        todayUtc: DateTime.utc(2026, 6, 15),
        unsoldHarvests: const [
          (
            harvestId: 'h-old',
            plotName: 'Kebun Simpang',
            workerAccountId: 'w-1',
            harvestDateYmd: '2026-06-05',
          ),
        ],
      );
      expect(unsoldAlerts.length, 1);
      expect(unsoldAlerts.first.payload.type, NotificationType.unsoldHarvestPrompt);
    });

    test('SQL migration schedules pg_cron at 08:00 Asia/Jakarta (0 1 * * * UTC) and cek-harian exists', () {
      final sql = File(
        'supabase/migrations/20261229000012_uc20_notifications_and_idle_cron.sql',
      ).readAsStringSync();
      expect(sql, contains('log_kabar_harian'));
      expect(sql, contains("cron.schedule"));
      expect(sql, contains("'0 1 * * *'"));
      expect(sql, contains('pemberitahuan_select_own'));
      expect(sql, contains('kabar_panen_insert_worker'));

      final cronFn =
          File('supabase/functions/cek-harian/index.ts').readAsStringSync();
      expect(cronFn, contains('log_kabar_harian'));
      expect(cronFn, contains('jadwal_kosong_penggarap'));
      expect(cronFn, contains('jadwal_kosong_pemilik'));
    });
  });

  group('UC-20-T4 & T5: Route resolution, NotificationRepository, and UI screens', () {
    test('every NotificationType resolves to a valid GoRouter path', () {
      for (final type in NotificationType.values) {
        final route = defaultRouteForNotificationType(type);
        expect(route, startsWith('/'));
      }
      expect(
        resolveNotificationRoute(
          const NotificationItem(
            id: 'n-1',
            accountId: 'w-1',
            type: NotificationType.idleScheduleWorker,
            title: 'Kabar',
            body: 'Kebun Simpang',
            createdAt: '2026-06-16T01:00:00Z',
          ),
        ),
        answerIdleRoute,
      );
    });

    test('answering idle schedule writes kabar_panen and stops day-17 owner escalation', () async {
      final setup = await _openTempDb();
      addTearDown(() async {
        await setup.db.close();
        await setup.tempDir.delete(recursive: true);
      });

      final repo = NotificationRepository(
        db: setup.db,
        clock: const _FixedClock('2026-06-16T10:00:00Z'),
        idGenerator: _SeqId(),
      );

      final ans = await repo.answerIdleSchedule(
        plotId: 'p-1',
        tenancyId: 't-1',
        actorAccountId: 'w-1',
        deviceCode: 'hp-w',
        answer: IdleScheduleAnswer.held,
        heldUntilDateYmd: '2026-06-25',
        note: 'Menunggu harga naik',
      );
      expect(ans.answer, IdleScheduleAnswer.held);
      expect(
        await repo.hasAnsweredIdleSince(tenancyId: 't-1', sinceYmd: '2026-06-01'),
        isTrue,
      );

      // Day 17 check with answeredForCurrentWindow: true -> owner gets ZERO alerts!
      final day17 = evaluateIdleScheduleAlerts(
        todayUtc: DateTime.utc(2026, 6, 18),
        tenancies: const [
          TenancyIdleCheckInput(
            plotId: 'p-1',
            plotName: 'Kebun Simpang',
            plotStatus: PlotStatus.active,
            maxIdleDays: 14,
            tenancyId: 't-1',
            tenancyStatus: TenancyStatus.active,
            ownerAccountId: 'owner-1',
            workerAccountId: 'w-1',
            referenceDateYmd: '2026-06-01',
            workerRemindedDateYmd: '2026-06-16',
            answeredForCurrentWindow: true,
          ),
        ],
      );
      expect(day17, isEmpty);
    });

    testWidgets('NotificationsScreen renders items offline and navigates to resolved route on tap', (tester) async {
      String? navigated;
      await tester.pumpWidget(
        _wrapUi(
          NotificationsScreen(
            preloadedItems: const [
              NotificationItem(
                id: 'n-idle',
                accountId: 'w-1',
                type: NotificationType.idleScheduleWorker,
                title: 'Kabar panen kebun',
                body: 'Kebun Simpang belum ada penjualan 14 hari. Apakah panen ditunda?',
                createdAt: '2026-06-16T01:00:00Z',
              ),
            ],
            onNavigateRoute: (r) => navigated = r,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notif_item_n-idle')), findsOneWidget);
      await tester.tap(find.byKey(const Key('notif_item_n-idle')));
      await tester.pumpAndSettle();
      expect(navigated, answerIdleRoute);
    });

    testWidgets('AnswerIdleScreen allows choosing Ditahan with target date and submitting', (tester) async {
      IdleScheduleAnswer? submittedAnswer;
      String? submittedDate;
      await tester.pumpWidget(
        _wrapUi(
          AnswerIdleScreen(
            args: AnswerIdleArgs(
              plotId: 'p-1',
              tenancyId: 't-1',
              plotName: 'Kebun Simpang',
              idleDays: 15,
              onSubmitAnswer: (ans, date, note) async {
                submittedAnswer = ans;
                submittedDate = date;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('idle_opt_ditahan')));
      await tester.pumpAndSettle();
      await setDateField(
        tester,
        find.byKey(const Key('idle_target_date_field')),
        '2026-06-25',
      );
      await tester.tap(find.byKey(const Key('idle_submit_button')));
      await tester.pumpAndSettle();
      expect(submittedAnswer, IdleScheduleAnswer.held);
      expect(submittedDate, '2026-06-25');
    });
  });
}
