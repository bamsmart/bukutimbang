import 'dart:io';
import 'dart:math';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;
  late SequenceIdGenerator idGen;
  late PlotRepository repo;

  const ownerA = 'acc-owner-a';
  const ownerB = 'acc-owner-b';
  const worker1 = 'acc-worker-1';
  const worker2 = 'acc-worker-2';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bt_uc15_test_');
    db = await openLocalDatabase(path: '${tempDir.path}/uc15.sqlite');
    clock = FixedClock(DateTime.utc(2026, 5, 10, 8, 0, 0));
    idGen = SequenceIdGenerator();
    repo = PlotRepository(db: db, idGenerator: idGen, clock: clock);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'UC-15-T2, K1, K2, K4: all 3 modes (withApp, self, noPhone) and 3 plots for one owner',
    () async {
      // 1. Digarap orang (withApp): waiting, NO kode_lahan yet (K2), 2 ha -> 20000 m² (K1).
      final withApp = await repo.registerPlotWithTenancy(
        ownerAccountId: ownerA,
        ownerName: 'Pak Hendra',
        deviceCode: 'OWN1',
        plotName: 'Kebun Simpang',
        commodity: PlotCommodity.rubber,
        areaM2: parseHectaresToM2('2')!,
        workerSetupMode: WorkerSetupMode.withApp,
        workerName: 'Mas Joko',
        ownerShareBp: sharePresetHalfBp,
        random: Random(10),
      );
      expect(withApp.plot.areaM2, 20000); // K1
      expect(withApp.tenancy.status, TenancyStatus.waiting);
      expect(withApp.plotCode, isNull); // K2
      expect(await repo.getActivePlotCode(withApp.tenancy.id), isNull); // K2
      expect(withApp.inviteRawToken, isNotNull);

      // Worker rejects first -> stays waiting, no code, owner notified.
      await repo.rejectWorkerTenancy(
        tenancyId: withApp.tenancy.id,
        workerAccountId: worker1,
        deviceCode: 'WRK1',
        reason: 'Persentase kurang cocok',
      );
      expect(await repo.getActivePlotCode(withApp.tenancy.id), isNull);
      final notifRows = await db.getAll(
        'SELECT * FROM pemberitahuan WHERE akun_id = ?',
        [ownerA],
      );
      expect(notifRows, hasLength(1));

      // Worker accepts -> tenancy active + kode_lahan issued (T5).
      final code1 = await repo.acceptWorkerTenancy(
        tenancyId: withApp.tenancy.id,
        workerAccountId: worker1,
        deviceCode: 'WRK1',
        random: Random(11),
      );
      expect(code1.code.length, 8);
      expect(code1.code.toLowerCase(), isNot(contains('simpang')));

      // 2. Digarap sendiri (self): active immediately, 100% owner (K4), immediate code.
      final selfWorked = await repo.registerPlotWithTenancy(
        ownerAccountId: ownerA,
        ownerName: 'Pak Hendra',
        deviceCode: 'OWN1',
        plotName: 'Kebun Rumah',
        commodity: PlotCommodity.rubber,
        areaM2: 15000,
        workerSetupMode: WorkerSetupMode.self,
        random: Random(12),
      );
      expect(selfWorked.tenancy.status, TenancyStatus.active);
      expect(selfWorked.shareRule.ownerShareBp, shareFullOwnerBp); // K4
      expect(selfWorked.plotCode, isNotNull);
      expect(selfWorked.inviteRawToken, isNull);
      final splitK4 = calculateShareSplit(
        valueRupiah: 700000,
        ownerShareBp: selfWorked.shareRule.ownerShareBp,
      );
      expect(splitK4.ownerShareRupiah, 700000);

      // 3. Penggarap tanpa HP (noPhone): active without account, paper agreement + photo.
      final noPhone = await repo.registerPlotWithTenancy(
        ownerAccountId: ownerA,
        ownerName: 'Pak Hendra',
        deviceCode: 'OWN1',
        plotName: 'Kebun Bukit',
        commodity: PlotCommodity.oilPalm,
        areaM2: 30000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Pak Karto',
        ownerShareBp: sharePresetThirdBp,
        agreementPhotoPath: 'photos/kertas-karto.jpg',
        random: Random(13),
      );
      expect(noPhone.tenancy.status, TenancyStatus.active);
      expect(noPhone.tenancy.workerAccountId, isNull);
      expect(noPhone.shareRule.workerAgreementMethod, AgreementMethod.paper);
      expect(noPhone.shareRule.agreementPhotoPath, 'photos/kertas-karto.jpg');
      expect(noPhone.plotCode, isNotNull);

      // Same owner now has 3 plots without any limit (`UC-15-T2`).
      final ownerPlots = await repo.listOwnerPlots(ownerA);
      expect(ownerPlots, hasLength(3));
    },
  );

  test(
    'K3, K5, K6, K8, K9, T7: share rule approval, multi-owner worker isolation, same worker 2 plots, wage mode, area history, Lepaskan akun',
    () async {
      // Owner A: Kebun Sungai (karet) worked by worker1 at 50%.
      final plotA1 = await repo.registerPlotWithTenancy(
        ownerAccountId: ownerA,
        ownerName: 'Pemilik A',
        deviceCode: 'OA1',
        plotName: 'Kebun Sungai',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.withApp,
        workerName: 'Pak Darto',
        ownerShareBp: sharePresetHalfBp,
        startDateYmd: '2026-05-01',
        random: Random(20),
      );
      final codeA1 = await repo.acceptWorkerTenancy(
        tenancyId: plotA1.tenancy.id,
        workerAccountId: worker1,
        deviceCode: 'W1',
        random: Random(21),
      );

      // K3: Owner A proposes changing 50% -> 60% (only owner approved).
      final pendingRule = await repo.proposeShareRuleChange(
        plotId: plotA1.plot.id,
        tenancyId: plotA1.tenancy.id,
        newOwnerShareBp: 6000,
        effectiveFromYmd: '2026-05-15',
        proposedByOwner: true,
        actorAccountId: ownerA,
        deviceCode: 'OA1',
      );
      clock.set(DateTime.utc(2026, 5, 20));
      var ownerAPlots = await repo.listOwnerPlots(ownerA);
      expect(ownerAPlots.first.tenancies.first.activeRule?.ownerShareBp, 5000); // K3!

      // Once worker approves 60%, it takes effect.
      await repo.approveShareRuleChange(
        shareRuleId: pendingRule.id,
        approvedByOwner: false,
      );
      ownerAPlots = await repo.listOwnerPlots(ownerA);
      expect(ownerAPlots.first.tenancies.first.activeRule?.ownerShareBp, 6000);

      // K5: Owner B invites the SAME worker1 to Kebun Simpang -> both active,
      // and each owner sees ONLY their own plot.
      final plotB1 = await repo.registerPlotWithTenancy(
        ownerAccountId: ownerB,
        ownerName: 'Pemilik B',
        deviceCode: 'OB1',
        plotName: 'Kebun Simpang',
        commodity: PlotCommodity.oilPalm,
        areaM2: 25000,
        workerSetupMode: WorkerSetupMode.withApp,
        workerName: 'Pak Darto',
        ownerShareBp: sharePresetThirdBp,
        random: Random(22),
      );
      await repo.acceptWorkerTenancy(
        tenancyId: plotB1.tenancy.id,
        workerAccountId: worker1,
        deviceCode: 'W1',
        random: Random(23),
      );

      final workerTenancies = await repo.listWorkerTenancies(worker1);
      expect(workerTenancies, hasLength(2)); // K5: both active!
      expect(
        (await repo.listOwnerPlots(ownerA)).map((e) => e.plot.name),
        ['Kebun Sungai'],
      );
      expect(
        (await repo.listOwnerPlots(ownerB)).map((e) => e.plot.name),
        ['Kebun Simpang'],
      );

      // K6: Owner A adds a second plot Kebun Bukit (sawit) with the SAME known worker
      // -> 2 plots, 2 tenancies, 2 distinct plot codes.
      final known = await repo.listKnownWorkers(ownerA);
      expect(known.map((w) => w.workerName), contains('Pak Darto'));
      final plotA2 = await repo.registerPlotWithTenancy(
        ownerAccountId: ownerA,
        ownerName: 'Pemilik A',
        deviceCode: 'OA1',
        plotName: 'Kebun Bukit',
        commodity: PlotCommodity.oilPalm,
        areaM2: 40000,
        workerSetupMode: WorkerSetupMode.withApp,
        workerName: 'Pak Darto',
        knownWorkerAccountId: worker1,
        wageMode: WageMode.wage, // K8: wage mode -> 100% owner share!
        random: Random(24),
      );
      expect(plotA2.shareRule.ownerShareBp, shareFullOwnerBp); // K8
      final codeA2 = await repo.acceptWorkerTenancy(
        tenancyId: plotA2.tenancy.id,
        workerAccountId: worker1,
        deviceCode: 'W1',
        random: Random(25),
      );
      expect(codeA2.code, isNot(equals(codeA1.code))); // K6: distinct codes!

      // K9: Change Kebun Sungai area 2 ha -> 3 ha in June; May remains 2 ha.
      clock.set(DateTime.utc(2026, 6, 3));
      await repo.updatePlotArea(
        plotId: plotA1.plot.id,
        newAreaM2: 30000,
        effectiveYearMonth: '2026-06',
        reason: 'Tambah beli 1 ha di sebelah timur',
        actorAccountId: ownerA,
        deviceCode: 'OA1',
      );
      final changes = await repo.listPlotAreaChanges(plotA1.plot.id);
      expect(
        effectiveAreaM2ForMonth(
          currentAreaM2: 30000,
          areaChanges: changes,
          targetYearMonth: '2026-05',
        ),
        20000, // K9!
      );
      expect(
        effectiveAreaM2ForMonth(
          currentAreaM2: 30000,
          areaChanges: changes,
          targetYearMonth: '2026-06',
        ),
        30000,
      );

      // T7: Collection point & Lepaskan akun (reuses SAME garapan row!).
      await repo.updateCollectionPoint(
        plotId: plotA1.plot.id,
        collectionLat: -0.4512,
        collectionLng: 101.4421,
      );
      final beforeCount =
          (await db.get('SELECT COUNT(*) AS c FROM garapan WHERE lahan_id = ?', [plotA1.plot.id]))['c']
              as int;
      await repo.detachWorkerAccountAndReinvite(
        tenancyId: plotA1.tenancy.id,
        reason: 'Penggarap ganti akun HP baru',
        actorAccountId: ownerA,
        deviceCode: 'OA1',
      );
      await repo.acceptWorkerTenancy(
        tenancyId: plotA1.tenancy.id,
        workerAccountId: worker2,
        deviceCode: 'W2',
      );
      final afterCount =
          (await db.get('SELECT COUNT(*) AS c FROM garapan WHERE lahan_id = ?', [plotA1.plot.id]))['c']
              as int;
      expect(afterCount, beforeCount); // Garapan count DID NOT increase!
    },
  );
}
