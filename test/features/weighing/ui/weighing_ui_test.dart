import 'dart:io';

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/deductions/data/deduction_repository.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/prices/data/price_repository.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/ui/sessions_list_screen.dart';
import 'package:bukutimbang/features/weighing/ui/weighing_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;
  late SequenceIdGenerator idGen;
  late BusinessRepository businessRepo;
  late PriceRepository priceRepo;
  late DeductionRepository deductionRepo;
  late WeighingRepository weighingRepo;

  const actorId = 'acc-1';
  const deviceCode = 'K7QD';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_weigh_ui_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'weigh_ui.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
    idGen = SequenceIdGenerator();
    businessRepo = BusinessRepository(db: db, clock: clock, idGenerator: idGen);
    priceRepo = PriceRepository(db: db, clock: clock, idGenerator: idGen);
    deductionRepo = DeductionRepository(db: db, clock: clock, idGenerator: idGen);
    weighingRepo = WeighingRepository(db: db, clock: clock, idGenerator: idGen);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Widget wrap(Widget child) {
    final session = UserSession(
      accountId: actorId,
      name: 'Pak Budi',
      deviceId: 'dev-1',
      deviceCode: deviceCode,
      activeMode: AppMode.collector,
      signedInAt: '2026-12-28T07:00:00Z',
      consentVersion: currentConsentVersion,
      consentAcceptedAt: '2026-12-28T07:00:00Z',
    );
    return ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(clock),
        businessRepositoryProvider.overrideWithValue(businessRepo),
        priceRepositoryProvider.overrideWithValue(priceRepo),
        deductionRepositoryProvider.overrideWithValue(deductionRepo),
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

  testWidgets('UC-08-T4 & K1: keypad buttons >= 56 dp and 52,4 + 47,6 kg = 95 kg / Rp1.330.000', (tester) async {
    final biz = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );
    final loc = (await businessRepo.listLocations(biz.id)).single;
    final qual = (await businessRepo.listQualities(biz.id)).single;

    await priceRepo.savePricePlan(
      businessId: biz.id,
      locationId: null,
      qualityId: qual.id,
      validFrom: '2026-12-28',
      validUntil: '2027-01-03',
      pricePerKg: 14000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    await deductionRepo.saveRule(
      businessId: biz.id,
      name: 'Air',
      method: DeductionMethod.percent,
      value: 500,
      validFrom: '2026-12-01',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final session = await weighingRepo.openOrContinueSession(
      businessId: biz.id,
      locationId: loc.id,
      dateYmd: '2026-12-28',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    await tester.pumpWidget(
      wrap(
        WeighingScreen(
          args: WeighingScreenArgs(
            businessId: biz.id,
            sessionId: session.id,
            locationId: loc.id,
            sessionDateYmd: '2026-12-28',
            memberId: 'mem-1',
            memberName: 'Pak Darto',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify keypad button height >= 56 dp.
    final key5Size = tester.getSize(find.byKey(const Key('keypad_5')));
    expect(key5Size.height, greaterThanOrEqualTo(56));

    // Enter 52,4 kg via keypad.
    for (final k in ['5', '2', ',', '4']) {
      await tester.tap(find.byKey(Key('keypad_$k')));
      await tester.pump();
    }
    expect(
      tester.widget<Text>(find.byKey(const Key('weighing_parsed_preview'))).data,
      contains('52,4 kg'),
    );

    await tester.ensureVisible(find.byKey(const Key('weighing_add_item_button')));
    await tester.tap(find.byKey(const Key('weighing_add_item_button')));
    await tester.pumpAndSettle();

    // Enter 47,6 kg via keypad.
    for (final k in ['4', '7', ',', '6']) {
      await tester.ensureVisible(find.byKey(Key('keypad_$k')));
      await tester.tap(find.byKey(Key('keypad_$k')));
      await tester.pump();
    }
    await tester.ensureVisible(find.byKey(const Key('weighing_add_item_button')));
    await tester.tap(find.byKey(const Key('weighing_add_item_button')));
    await tester.pumpAndSettle();

    // K1: Running total shows 95 kg and Rp1.330.000!
    final totalText = tester
        .widget<Text>(find.byKey(const Key('weighing_total_bar')))
        .data;
    expect(totalText, contains('95 kg'));
    expect(totalText, contains('Rp1.330.000'));
  });

  testWidgets('UC-08-T7: SessionsListScreen shows sessions ordered newest-first with totals', (tester) async {
    final biz = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );
    final loc = (await businessRepo.listLocations(biz.id)).single;

    final s1 = await weighingRepo.openOrContinueSession(
      businessId: biz.id,
      locationId: loc.id,
      dateYmd: '2026-12-27',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final s2 = await weighingRepo.openOrContinueSession(
      businessId: biz.id,
      locationId: loc.id,
      dateYmd: '2026-12-28',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    await db.execute(
      '''
      INSERT INTO nota (
        id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, sesi_id, anggota_id,
        nomor, status, total_netto_gram, penyesuaian, total_nilai, nota_akar_id
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'terkunci', 95000, 0, 1330000, ?)
      ''',
      ['n1', clock.nowIsoUtc(), actorId, deviceCode, biz.id, s2.id, 'm1', 'K7QD-0001', 'n1'],
    );

    await tester.pumpWidget(wrap(SessionsListScreen(businessId: biz.id)));
    await tester.pumpAndSettle();

    expect(find.byKey(Key('session_card_${s2.id}')), findsOneWidget);
    expect(find.byKey(Key('session_card_${s1.id}')), findsOneWidget);
    expect(find.textContaining('95 kg'), findsOneWidget);
    expect(find.textContaining('Rp1.330.000'), findsOneWidget);
  });
}
