import 'dart:io';

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/ui/plot_settings_screen.dart';
import 'package:bukutimbang/features/plots/ui/worker_agreement_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart' show PowerSyncDatabase;

class _WhatsappSpy implements WhatsappLauncher {
  final messages = <String>[];

  @override
  Future<bool> openInvite({
    String? whatsappNumber,
    required String message,
  }) async {
    messages.add(message);
    return true;
  }
}

class _CameraStub extends PhotoCaptureService {
  String? result;

  @override
  Future<String?> captureAndQueue({
    required String table,
    required String rowId,
    bool fromCamera = true,
    bool aggressiveShrink = false,
  }) async => result;
}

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

void main() {
  late Directory dir;
  late PowerSyncDatabase db;
  late PlotRepository repo;
  late _WhatsappSpy whatsapp;
  late _CameraStub camera;
  final clock = FixedClock(DateTime.utc(2027, 6, 10, 8));

  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<void> open(WidgetTester tester) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('bukutimbang_plot_');
      db = await openLocalDatabase(path: p.join(dir.path, 'plot.db'));
    });
    repo = PlotRepository(
      db: db,
      idGenerator: const UuidIdGenerator(),
      clock: clock,
    );
    whatsapp = _WhatsappSpy();
    camera = _CameraStub();
  }

  Future<PlotRegistrationResult> register(
    WidgetTester tester,
    WorkerSetupMode mode,
  ) async => (await tester.runAsync(
    () => repo.registerPlotWithTenancy(
      ownerAccountId: 'owner',
      ownerName: 'Ratna',
      deviceCode: 'HP01',
      plotName: 'Kebun Simpang',
      commodity: PlotCommodity.rubber,
      areaM2: 20000,
      workerSetupMode: mode,
      workerName: 'Dadan',
      ownerShareBp: 5000,
      startDateYmd: '2027-01-01',
    ),
  ))!;

  Future<PlotDetail> load(WidgetTester tester) async =>
      (await tester.runAsync(() => repo.listOwnerPlots('owner')))!.single;

  // SQLite answers in real time, one query per turn, so a transaction started
  // by a tap needs many short turns before it lets go of the database.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    required UserSession as,
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          plotRepositoryProvider.overrideWithValue(repo),
          clockProvider.overrideWithValue(clock),
          whatsappLauncherProvider.overrideWithValue(whatsapp),
          photoCaptureServiceProvider.overrideWithValue(camera),
          sessionControllerProvider.overrideWith(
            () => SessionController(initialSession: as),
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
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  final owner = _session('owner', AppMode.owner);

  testWidgets('UC-15 K3: a new share waits for the worker, who can accept it', (
    tester,
  ) async {
    await open(tester);
    final reg = await register(tester, WorkerSetupMode.withApp);
    final tenancyId = reg.tenancy.id;
    await tester.runAsync(
      () => repo.acceptWorkerTenancy(
        tenancyId: tenancyId,
        workerAccountId: 'worker',
        deviceCode: 'HP02',
      ),
    );

    await show(tester, PlotSettingsScreen(plotId: reg.plot.id), as: owner);
    await tap(tester, 'plot_settings_share_$tenancyId');
    // Nothing is preselected, so saving right away asks for a choice.
    await tap(tester, 'plot_settings_share_save');
    expect(
      find.text('Pilih atau isi persentase bagi hasil terlebih dahulu.'),
      findsOneWidget,
    );
    await tap(tester, 'share_choice_4000');
    await tap(tester, 'plot_settings_share_save');

    var tenancy = (await load(tester)).tenancies.single;
    expect(tenancy.activeRule!.ownerShareBp, 5000);
    expect(tenancy.pendingRule!.ownerShareBp, 4000);
    expect(
      find.text('Usulan 40% menunggu persetujuan Dadan'),
      findsOneWidget,
    );
    // One open proposal at a time.
    expect(find.byKey(Key('plot_settings_share_$tenancyId')), findsNothing);
    final notice = await tester.runAsync(
      () => db.get(
        "SELECT akun_id FROM pemberitahuan WHERE jenis = 'bagi_hasil_diusulkan'",
      ),
    );
    expect(notice!['akun_id'], 'worker');

    final worker = _session('worker', AppMode.worker);
    await show(tester, WorkerAgreementScreen(tenancyId: tenancyId), as: worker);
    expect(find.text('Sekarang: Anda 50%, pemilik 50%'), findsOneWidget);
    expect(find.text('Usulan: Anda 60%, pemilik 40%'), findsOneWidget);

    await tap(tester, 'share_change_decline');
    tenancy = (await load(tester)).tenancies.single;
    expect(tenancy.activeRule!.ownerShareBp, 5000);

    await show(tester, WorkerAgreementScreen(tenancyId: tenancyId), as: worker);
    await tap(tester, 'share_change_accept');
    tenancy = (await load(tester)).tenancies.single;
    expect(tenancy.activeRule!.ownerShareBp, 4000);
    expect(tenancy.pendingRule, isNull);
  });

  testWidgets('UC-15: a worker on paper needs a photo of the new agreement', (
    tester,
  ) async {
    await open(tester);
    final reg = await register(tester, WorkerSetupMode.noPhone);
    final tenancyId = reg.tenancy.id;
    await show(tester, PlotSettingsScreen(plotId: reg.plot.id), as: owner);

    Future<void> choose() async {
      await tap(tester, 'plot_settings_share_$tenancyId');
      await tap(tester, 'share_choice_4000');
      await tap(tester, 'plot_settings_share_save');
    }

    await choose();
    expect(
      (await load(tester)).tenancies.single.activeRule!.ownerShareBp,
      5000,
    );

    camera.result = '/tmp/perjanjian.jpg';
    await choose();
    final rule = (await load(tester)).tenancies.single.activeRule!;
    expect(rule.ownerShareBp, 4000);
    expect(rule.workerAgreementMethod, AgreementMethod.paper);
    expect(rule.agreementPhotoPath, '/tmp/perjanjian.jpg');
  });

  testWidgets('UC-15-T7: area, second worker, and changing the account', (
    tester,
  ) async {
    await open(tester);
    final reg = await register(tester, WorkerSetupMode.withApp);
    final tenancyId = reg.tenancy.id;
    await show(tester, PlotSettingsScreen(plotId: reg.plot.id), as: owner);

    await tap(tester, 'plot_settings_area_button');
    await tester.enterText(
      find.byKey(const Key('plot_settings_area_field')),
      '3',
    );
    await tester.tap(find.text('Kebun bertambah'));
    await tap(tester, 'plot_settings_area_save');
    expect((await load(tester)).plot.areaM2, 30000);
    final changes = await tester.runAsync(
      () => repo.listPlotAreaChanges(reg.plot.id),
    );
    expect(changes!.single.effectiveYearMonth, '2027-06');

    // Waiting worker: a fresh link that opens the confirmation page.
    await tap(tester, 'plot_settings_invite_$tenancyId');
    expect(whatsapp.messages.single, contains('undangan.html?token='));

    await tap(tester, 'plot_settings_add_worker_button');
    await tap(tester, 'new_worker_next');
    expect(find.text('Nama penggarap belum diisi.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('new_worker_name_field')),
      'Sari',
    );
    await tap(tester, 'new_worker_mode_noPhone');
    await tap(tester, 'new_worker_next');
    await tap(tester, 'share_choice_2500');
    await tap(tester, 'new_worker_next');
    final tenancies = (await load(tester)).tenancies;
    expect(tenancies, hasLength(2));
    expect(tenancies.last.tenancy.workerName, 'Sari');
    expect(tenancies.last.activeRule!.ownerShareBp, 2500);
    expect(tenancies.last.activeCode, isNotNull);

    // Linked account: ask first, then keep the same tenancy.
    await tester.runAsync(
      () => repo.acceptWorkerTenancy(
        tenancyId: tenancyId,
        workerAccountId: 'worker',
        deviceCode: 'HP02',
      ),
    );
    await show(tester, PlotSettingsScreen(plotId: reg.plot.id), as: owner);
    await tap(tester, 'plot_settings_invite_$tenancyId');
    await tap(tester, 'plot_settings_detach_confirm');
    final after = (await load(tester)).tenancies;
    expect(after, hasLength(2));
    expect(after.first.tenancy.id, tenancyId);
    expect(after.first.tenancy.workerAccountId, isNull);
    expect(whatsapp.messages, hasLength(2));
  });
}
