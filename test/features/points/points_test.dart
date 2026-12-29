import 'dart:convert';
import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/owner_reports/data/owner_report_repository.dart';
import 'package:bukutimbang/features/points/data/points_repository.dart';
import 'package:bukutimbang/features/points/domain/points_calculator.dart';
import 'package:bukutimbang/features/points/ui/points_screen.dart';
import 'package:bukutimbang/features/points/ui/weekly_checkin_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FixedClock implements Clock {
  DateTime current;
  _FixedClock(this.current);

  @override
  DateTime nowUtc() => current;

  @override
  String nowIsoUtc() => current.toUtc().toIso8601String();
}

class _SpyPointsRepository implements PointsRepository {
  final List<({String tenancyId, NoHarvestReason reason})> savedNoHarvest = [];
  final List<({String tenancyId, int bonusMax})> savedBonusRules = [];
  final List<String> paidBonuses = [];
  final List<({String tenancyId, String reason})> declinedBonuses = [];

  @override
  Future<({String kabarId, bool contradictionFlagged, bool threeWeekAlertCreated})>
      submitNoHarvestReport({
    required String plotId,
    required String tenancyId,
    required String weekMondayYmd,
    required NoHarvestReason reason,
    required String actorAccountId,
    required String deviceCode,
    String? note,
  }) async {
    savedNoHarvest.add((tenancyId: tenancyId, reason: reason));
    return (
      kabarId: 'kabar-1',
      contradictionFlagged: false,
      threeWeekAlertCreated: false,
    );
  }

  @override
  Future<String> saveBonusRule({
    required String plotId,
    required String tenancyId,
    required int bonusMaxRupiah,
    required String currentMonthYm,
    required String actorAccountId,
    required String deviceCode,
    bool effectiveImmediatelyForFirstRule = false,
  }) async {
    savedBonusRules.add((tenancyId: tenancyId, bonusMax: bonusMaxRupiah));
    return nextMonthYm(currentMonthYm);
  }

  @override
  Future<String> payBonus({
    required String tenancyId,
    required String monthYm,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    paidBonuses.add('$tenancyId:$monthYm');
    return 'exp-bonus-1';
  }

  @override
  Future<void> declineBonus({
    required String tenancyId,
    required String monthYm,
    required String reason,
    required String actorAccountId,
  }) async {
    declinedBonuses.add((tenancyId: tenancyId, reason: reason));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<PowerSyncDatabase> _openTempDb(Directory dir, String name) async {
  return openLocalDatabase(path: p.join(dir.path, '$name.db'));
}

Future<void> _seedPlotAndTenancy(
  PowerSyncDatabase db, {
  required String plotId,
  required String tenancyId,
  required String ownerId,
  String? workerId,
  String plotName = 'Kebun Utara',
  String startDate = '2026-01-01',
  int remitLimitDays = 3,
  String payMode = 'lewat_penggarap',
}) async {
  await db.execute(
    '''
    INSERT INTO lahan
      (id, dibuat_pada, dibuat_oleh, kode_hp, pemilik_akun_id, nama,
       komoditas, luas_m2, batas_hari_setor, status)
    VALUES (?, '2026-01-01T00:00:00Z', ?, 'hp-1', ?, ?, 'karet', 20000, ?, 'aktif')
    ''',
    [plotId, ownerId, ownerId, plotName, remitLimitDays],
  );
  await db.execute(
    '''
    INSERT INTO garapan
      (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, penggarap_akun_id,
       nama_penggarap, luas_m2, cara_upah, cara_bayar, mulai, status)
    VALUES (?, '2026-01-01T00:00:00Z', ?, 'hp-1', ?, ?, 'Pak Budi',
            20000, 'bagi_hasil', ?, ?, 'aktif')
    ''',
    [tenancyId, ownerId, plotId, workerId, payMode, startDate],
  );
}

void main() {
  group('UC-32-T1 R16 pure domain calculation', () {
    test('matches all R16_poin vectors in docs/contoh-hitungan.json (K1, K2, K9)', () {
      final raw = File('docs/contoh-hitungan.json').readAsStringSync();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final vectors = (json['R16_poin'] as List).cast<Map<String, dynamic>>();
      expect(vectors, hasLength(4));

      for (final v in vectors) {
        final masukan = v['masukan'] as Map<String, dynamic>;
        final keb = masukan['kebiasaan'] as Map<String, dynamic>;
        final bonusMax = masukan['bonus_maks'] as int;
        final hasil = v['hasil'] as Map<String, dynamic>;

        HabitTally parseTally(String key) {
          final m = keb[key] as Map<String, dynamic>;
          return HabitTally(
            onTime: m['tepat'] as int,
            required: m['wajib'] as int,
          );
        }

        final res = calculateMonthlyPointsAndBonusR16(
          habits: MonthlyHabitsInput(
            kabar: parseTally('kabar'),
            panen: parseTally('panen'),
            jual: parseTally('jual'),
            setor: parseTally('setor'),
            kerja: parseTally('kerja'),
            jawab: parseTally('jawab'),
          ),
          bonusMaxRupiah: bonusMax,
        );

        expect(res.score, hasil['nilai']);
        expect(res.bonusRupiah, hasil['bonus']);
      }
    });

    test('K4: splitting 1 harvest into 5 on-time records yields identical score', () {
      final singleHarvest = calculateDiligenceScoreR16(
        const MonthlyHabitsInput(
          kabar: HabitTally(onTime: 4, required: 4),
          panen: HabitTally(onTime: 1, required: 1),
          jual: HabitTally(onTime: 2, required: 2),
          setor: HabitTally(onTime: 2, required: 2),
          kerja: HabitTally(onTime: 0, required: 0),
          jawab: HabitTally(onTime: 0, required: 0),
        ),
      );
      final splitFiveHarvests = calculateDiligenceScoreR16(
        const MonthlyHabitsInput(
          kabar: HabitTally(onTime: 4, required: 4),
          panen: HabitTally(onTime: 5, required: 5),
          jual: HabitTally(onTime: 2, required: 2),
          setor: HabitTally(onTime: 2, required: 2),
          kerja: HabitTally(onTime: 0, required: 0),
          jawab: HabitTally(onTime: 0, required: 0),
        ),
      );
      expect(singleHarvest, 100);
      expect(splitFiveHarvests, singleHarvest);
    });

    test('K6: score 100 with 45% achievement & no accepted reason holds bonus', () {
      final res = calculateMonthlyPointsAndBonusR16(
        habits: const MonthlyHabitsInput(
          kabar: HabitTally(onTime: 4, required: 4),
          panen: HabitTally(onTime: 4, required: 4),
          jual: HabitTally(onTime: 4, required: 4),
          setor: HabitTally(onTime: 4, required: 4),
          kerja: HabitTally(onTime: 1, required: 1),
          jawab: HabitTally(onTime: 0, required: 0),
        ),
        bonusMaxRupiah: 100000,
        achievementPercent: 45,
        lowYieldReasonAccepted: false,
      );
      expect(res.score, 100);
      expect(res.bonusRupiah, 100000);
      expect(res.bonusStatus, MonthlyBonusStatus.held);
    });
  });

  group('UC-32-T2..T6 SQLite repository & acceptance criteria', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('bt_uc32_');
    });

    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('K3, T3: weekly check-in skips plots with harvest, 2-tap hujan is on-time, 3 weeks alerts owner, contradiction flags pemeriksaan', () async {
      final db = await _openTempDb(tempDir, 'checkin');
      addTearDown(db.close);
      final clock = _FixedClock(DateTime.utc(2026, 3, 2, 7, 0));
      final repo = PointsRepository(db: db, clock: clock);

      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-a',
        tenancyId: 'ten-a',
        ownerId: 'owner-1',
        workerId: 'worker-1',
        plotName: 'Kebun A',
      );
      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-b',
        tenancyId: 'ten-b',
        ownerId: 'owner-1',
        workerId: 'worker-1',
        plotName: 'Kebun B',
      );

      // Kebun B had a harvest during week 2026-02-23..2026-03-01
      await db.execute(
        '''
        INSERT INTO panen
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           waktu, foto_path)
        VALUES ('p-1', '2026-02-25T08:00:00Z', 'worker-1', 'hp-w',
                'plot-b', 'ten-b', '2026-02-25T08:00:00Z', '/cam/p1.jpg')
        ''',
      );

      final pending = await repo.listPendingWeeklyCheckins(
        workerAccountId: 'worker-1',
        weekMondayYmd: '2026-02-23',
      );
      expect(pending.map((e) => e.tenancyId).toList(), ['ten-a']);

      // Submit 3 consecutive "tidak panen" weeks on Kebun A
      clock.current = DateTime.utc(2026, 2, 16, 7, 0);
      await repo.submitNoHarvestReport(
        plotId: 'plot-a',
        tenancyId: 'ten-a',
        weekMondayYmd: '2026-02-09',
        reason: NoHarvestReason.rain,
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );
      clock.current = DateTime.utc(2026, 2, 23, 7, 0);
      await repo.submitNoHarvestReport(
        plotId: 'plot-a',
        tenancyId: 'ten-a',
        weekMondayYmd: '2026-02-16',
        reason: NoHarvestReason.rain,
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );
      clock.current = DateTime.utc(2026, 3, 2, 7, 0);
      final third = await repo.submitNoHarvestReport(
        plotId: 'plot-a',
        tenancyId: 'ten-a',
        weekMondayYmd: '2026-02-23',
        reason: NoHarvestReason.sick,
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );
      expect(third.threeWeekAlertCreated, isTrue);
      expect(third.contradictionFlagged, isFalse);

      // Verify owner notification was created
      final notifs = await db.getAll(
        'SELECT * FROM pemberitahuan WHERE akun_id = ?',
        ['owner-1'],
      );
      expect(notifs, hasLength(1));

      // Evaluate 2026-02: the "hujan" reports are counted on-time (K3)
      final rep = await repo.evaluateTenancyMonth(
        tenancyId: 'ten-a',
        monthYm: '2026-02',
      );
      expect(rep!.habits.kabar.onTime, greaterThanOrEqualTo(2));

      // Contradiction: collector receipt exists in week 2026-03-02..08, yet worker claims no harvest
      await db.execute(
        '''
        INSERT INTO nota_lahan
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           nota_id, tanggal, netto_gram, nilai, bagian_pemilik, bagian_penggarap)
        VALUES ('nl-contra', '2026-03-04T09:00:00Z', 'col-1', 'hp-c',
                'plot-a', 'ten-a', 'nota-col-1', '2026-03-04', 50000,
                500000, 250000, 250000)
        ''',
      );
      clock.current = DateTime.utc(2026, 3, 9, 7, 0);
      final contra = await repo.submitNoHarvestReport(
        plotId: 'plot-a',
        tenancyId: 'ten-a',
        weekMondayYmd: '2026-03-02',
        reason: NoHarvestReason.rain,
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );
      expect(contra.contradictionFlagged, isTrue);
    });

    test('K5, T2: remittance uses send date (not confirm date), wrong clock uses server timestamp, disputed fails, terpisah skips setor, accepted excuse excluded', () async {
      final db = await _openTempDb(tempDir, 'edge_t2');
      addTearDown(db.close);
      final clock = _FixedClock(DateTime.utc(2026, 4, 1, 8, 0));
      final repo = PointsRepository(db: db, clock: clock);

      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        ownerId: 'owner-1',
        workerId: 'worker-1',
        remitLimitDays: 3,
      );

      // Receipt 1 (2026-03-10): sent day 2 (03-12), owner confirmed day 9 (03-19) -> K5 ON TIME!
      await db.execute(
        '''
        INSERT INTO nota_lahan
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           nota_id, tanggal, netto_gram, nilai, bagian_pemilik, bagian_penggarap)
        VALUES ('nl-k5', '2026-03-10T10:00:00Z', 'col-1', 'hp-c',
                'plot-1', 'ten-1', 'n-1', '2026-03-10', 100000,
                1000000, 500000, 500000)
        ''',
      );
      await db.execute(
        '''
        INSERT INTO setoran
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           jumlah, untuk_pinjaman, status, dikonfirmasi_pada)
        VALUES ('set-k5', '2026-03-12T10:00:00Z', 'worker-1', 'hp-w',
                'plot-1', 'ten-1', 500000, 0, 'diterima', '2026-03-19T10:00:00Z')
        ''',
      );
      await db.execute(
        '''
        INSERT INTO setoran_nota
          (id, dibuat_pada, dibuat_oleh, kode_hp, setoran_id, nota_lahan_id, jumlah)
        VALUES ('sn-k5', '2026-03-12T10:00:00Z', 'worker-1', 'hp-w',
                'set-k5', 'nl-k5', 500000)
        ''',
      );

      // Receipt 2 (2026-03-15): disputed remittance -> NOT on time
      await db.execute(
        '''
        INSERT INTO nota_lahan
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           nota_id, tanggal, netto_gram, nilai, bagian_pemilik, bagian_penggarap)
        VALUES ('nl-disp', '2026-03-15T10:00:00Z', 'col-1', 'hp-c',
                'plot-1', 'ten-1', 'n-2', '2026-03-15', 100000,
                1000000, 500000, 500000)
        ''',
      );
      await db.execute(
        '''
        INSERT INTO setoran
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           jumlah, untuk_pinjaman, status)
        VALUES ('set-disp', '2026-03-16T10:00:00Z', 'worker-1', 'hp-w',
                'plot-1', 'ten-1', 500000, 0, 'berselisih')
        ''',
      );
      await db.execute(
        '''
        INSERT INTO setoran_nota
          (id, dibuat_pada, dibuat_oleh, kode_hp, setoran_id, nota_lahan_id, jumlah)
        VALUES ('sn-disp', '2026-03-16T10:00:00Z', 'worker-1', 'hp-w',
                'set-disp', 'nl-disp', 500000)
        ''',
      );

      // Harvest with forged device clock (claims same day, server received 3 days late)
      await db.execute(
        '''
        INSERT INTO panen
          (id, dibuat_pada, dibuat_oleh, kode_hp,
           lahan_id, garapan_id, waktu, foto_path)
        VALUES ('p-clk', '2026-03-05T08:00:00Z',
                'worker-1', 'hp-w', 'plot-1', 'ten-1',
                '2026-03-05T08:00:00Z', '/cam/p.jpg')
        ''',
      );

      final normalClockRep = await repo.evaluateTenancyMonth(
        tenancyId: 'ten-1',
        monthYm: '2026-03',
        deviceClockFlaggedWrong: false,
      );
      expect(normalClockRep!.habits.setor.required, 2);
      expect(normalClockRep.habits.setor.onTime, 1); // K5 on-time, disputed NOT on-time
      expect(normalClockRep.habits.panen.onTime, 1);

      final wrongClockRep = await repo.evaluateTenancyMonth(
        tenancyId: 'ten-1',
        monthYm: '2026-03',
        deviceClockFlaggedWrong: true,
        serverReceivedTimestamps: const {'p-clk': '2026-03-08T08:00:00Z'},
      );
      expect(wrongClockRep!.habits.panen.onTime, 0); // server ts is 3 days late

      // Accepted excuse removes disputed receipt from `wajib`
      final excuseId = await repo.submitExcuse(
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        habit: ReportingHabit.setor,
        tableName: 'nota_lahan',
        rowId: 'nl-disp',
        reason: 'Bank desa tutup karena banjir',
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );
      await repo.respondToExcuse(
        excuseId: excuseId,
        accept: true,
        actorAccountId: 'owner-1',
      );
      final excusedRep = await repo.evaluateTenancyMonth(
        tenancyId: 'ten-1',
        monthYm: '2026-03',
      );
      expect(excusedRep!.habits.setor.required, 1);
      expect(excusedRep.habits.setor.onTime, 1);

      // Separate payment mode (`terpisah`) skips `setor` completely
      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-sep',
        tenancyId: 'ten-sep',
        ownerId: 'owner-1',
        workerId: 'worker-1',
        payMode: 'terpisah',
      );
      await db.execute(
        '''
        INSERT INTO nota_lahan
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           nota_id, tanggal, netto_gram, nilai, bagian_pemilik, bagian_penggarap)
        VALUES ('nl-sep', '2026-03-10T10:00:00Z', 'col-1', 'hp-c',
                'plot-sep', 'ten-sep', 'n-sep', '2026-03-10', 100000,
                1000000, 500000, 500000)
        ''',
      );
      final sepRep = await repo.evaluateTenancyMonth(
        tenancyId: 'ten-sep',
        monthYm: '2026-03',
      );
      expect(sepRep!.habits.setor.required, 0);
    });

    test('K7, K8, K9, T5, T6: bonus payment reduces UC-23 owner net income (not worker share), mid-month edit applies next month, idempotent close, owner isolation, <2 weeks insufficient data', () async {
      final db = await _openTempDb(tempDir, 'bonus_and_isolation');
      addTearDown(db.close);
      final clock = _FixedClock(DateTime.utc(2026, 3, 15, 8, 0));
      final repo = PointsRepository(db: db, clock: clock);

      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-o1',
        tenancyId: 'ten-o1',
        ownerId: 'owner-1',
        workerId: 'worker-1',
        startDate: '2026-01-01',
      );
      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-o2',
        tenancyId: 'ten-o2',
        ownerId: 'owner-2',
        workerId: 'worker-1',
        startDate: '2026-03-20', // Only 8 days active in March -> K9
      );

      // K8: owner-1 cannot see owner-2's tenancy points
      final forbidden = await repo.evaluateTenancyMonth(
        tenancyId: 'ten-o2',
        monthYm: '2026-03',
        viewerOwnerAccountId: 'owner-1',
      );
      expect(forbidden, isNull);

      // K9: tenancy active only 8 days in March -> score null ("belum cukup data")
      final tooNew = await repo.evaluateTenancyMonth(
        tenancyId: 'ten-o2',
        monthYm: '2026-03',
        viewerOwnerAccountId: 'owner-2',
      );
      expect(tooNew!.result.score, isNull);
      expect(tooNew.result.tier, DiligenceTier.insufficientData);

      // First bonus rule effective for 2026-03: Rp100.000
      await repo.saveBonusRule(
        plotId: 'plot-o1',
        tenancyId: 'ten-o1',
        bonusMaxRupiah: 100000,
        currentMonthYm: '2026-03',
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o1',
        effectiveImmediatelyForFirstRule: true,
      );

      // Mid-month edit -> applies starting 2026-04 (NOT 2026-03!)
      final effNext = await repo.saveBonusRule(
        plotId: 'plot-o1',
        tenancyId: 'ten-o1',
        bonusMaxRupiah: 200000,
        currentMonthYm: '2026-03',
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o1',
      );
      expect(effNext, '2026-04');

      // Seed 4 on-time weeks + 1 sale receipt for 2026-03 on plot-o1
      for (final mon in [
        '2026-02-23',
        '2026-03-02',
        '2026-03-09',
        '2026-03-16',
        '2026-03-23',
      ]) {
        await db.execute(
          '''
          INSERT INTO kabar_panen
            (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id, minggu, alasan)
          VALUES (?, ?, 'worker-1', 'hp-w', 'plot-o1', 'ten-o1', ?, 'hujan')
          ''',
          ['k-$mon', '${mon}T10:00:00Z', mon],
        );
      }
      await db.execute(
        '''
        INSERT INTO nota_lahan
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           nota_id, tanggal, netto_gram, nilai, bagian_pemilik, bagian_penggarap)
        VALUES ('nl-o1', '2026-03-10T10:00:00Z', 'col-1', 'hp-c',
                'plot-o1', 'ten-o1', 'n-o1', '2026-03-10', 100000,
                1000000, 500000, 500000)
        ''',
      );
      await db.execute(
        '''
        INSERT INTO setoran
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           jumlah, untuk_pinjaman, status, dikonfirmasi_pada)
        VALUES ('set-o1', '2026-03-11T10:00:00Z', 'worker-1', 'hp-w',
                'plot-o1', 'ten-o1', 500000, 0, 'diterima', '2026-03-11T12:00:00Z')
        ''',
      );
      await db.execute(
        '''
        INSERT INTO setoran_nota
          (id, dibuat_pada, dibuat_oleh, kode_hp, setoran_id, nota_lahan_id, jumlah)
        VALUES ('sn-o1', '2026-03-11T10:00:00Z', 'worker-1', 'hp-w',
                'set-o1', 'nl-o1', 500000)
        ''',
      );

      // Close 2026-03 twice -> idempotent (only 1 row in poin_bulanan)
      clock.current = DateTime.utc(2026, 4, 8, 1, 0);
      final closed1 = await repo.closeMonthIdempotent(
        tenancyId: 'ten-o1',
        monthYm: '2026-03',
        actorAccountId: 'system',
        deviceCode: 'server',
      );
      final closed2 = await repo.closeMonthIdempotent(
        tenancyId: 'ten-o1',
        monthYm: '2026-03',
        actorAccountId: 'system',
        deviceCode: 'server',
      );
      expect(closed1.result.score, 100);
      expect(closed1.result.bonusMaxRupiah, 100000); // mid-month 200k did NOT affect March!
      expect(closed1.result.bonusRupiah, 100000);
      expect(closed2.result.score, 100);

      final countRow = await db.get(
        'SELECT COUNT(*) AS c FROM poin_bulanan WHERE garapan_id = ? AND bulan = ?',
        ['ten-o1', '2026-03'],
      );
      expect(countRow['c'], 1);

      // K7: Check UC-23 OwnerReportRepository before and after paying bonus
      final ownerReportRepo = OwnerReportRepository(db: db);
      final beforePay = await ownerReportRepo.loadAnnualReport(
        ownerAccountId: 'owner-1',
        year: 2026,
        plotId: 'plot-o1',
      );
      expect(beforePay.totalNetIncomeRupiah, 500000);

      // Worker cannot pay bonus
      expect(
        () => repo.payBonus(
          tenancyId: 'ten-o1',
          monthYm: '2026-03',
          actorAccountId: 'worker-1',
          deviceCode: 'hp-w',
        ),
        throwsStateError,
      );

      // Owner pays bonus -> writes biaya_kebun (jenis='Bonus', porsi_pemilik_bp=10000)
      final expId = await repo.payBonus(
        tenancyId: 'ten-o1',
        monthYm: '2026-03',
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o1',
      );
      expect(expId, isNotEmpty);

      final afterPay = await ownerReportRepo.loadAnnualReport(
        ownerAccountId: 'owner-1',
        year: 2026,
        plotId: 'plot-o1',
      );
      expect(afterPay.totalNetIncomeRupiah, 400000); // 500k - 100k bonus
      // Worker's share in nota_lahan is untouched!
      final nlRow = await db.get(
        'SELECT bagian_penggarap FROM nota_lahan WHERE id = ?',
        ['nl-o1'],
      );
      expect(nlRow['bagian_penggarap'], 500000);
    });
  });

  group('UC-32-T3 & T4 Widget tests', () {
    testWidgets('T3: 2-tap offline Tidak panen flow saves report and removes plot', (tester) async {
      final spy = _SpyPointsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pointsRepositoryProvider.overrideWithValue(spy),
            sessionControllerProvider.overrideWith(
              () => _FixedSessionController(
                const UserSession(
                  accountId: 'worker-1',
                  name: 'Pak Budi',
                  deviceId: 'dev-w',
                  deviceCode: 'hp-w',
                  signedInAt: '2026-01-01T00:00:00Z',
                  activeMode: AppMode.worker,
                ),
              ),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: WeeklyCheckinScreen(
              args: WeeklyCheckinScreenArgs(
                preloadedItems: [
                  PendingWeeklyCheckinItem(
                    plotId: 'plot-1',
                    plotName: 'Kebun Utara',
                    tenancyId: 'ten-1',
                    weekMondayYmd: '2026-03-02',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap 1: "Tidak panen"
      await tester.tap(find.byKey(const Key('weekly_no_harvest_ten-1')));
      await tester.pumpAndSettle();

      // Tap 2: "Hujan"
      await tester.tap(find.byKey(const Key('weekly_reason_hujan')));
      await tester.pumpAndSettle();

      expect(spy.savedNoHarvest, hasLength(1));
      expect(spy.savedNoHarvest.first.reason, NoHarvestReason.rain);
      expect(find.byKey(const Key('weekly_checkin_empty')), findsOneWidget);
    });

    testWidgets('T4: PointsScreen shows disclaimer, side-by-side achievement, tappable missed item, and NEVER contains curang/jujur/nakal', (tester) async {
      final spy = _SpyPointsRepository();
      const report = TenancyPointsReport(
        plotId: 'plot-1',
        plotName: 'Kebun Utara',
        tenancyId: 'ten-1',
        workerName: 'Pak Budi',
        workerHasAccount: true,
        ownerFarmsOwnPlot: false,
        monthYm: '2026-03',
        isClosed: true,
        habits: MonthlyHabitsInput(
          kabar: HabitTally(onTime: 3, required: 4),
          panen: HabitTally(onTime: 6, required: 8),
          jual: HabitTally(onTime: 4, required: 4),
          setor: HabitTally(onTime: 3, required: 4),
          kerja: HabitTally(onTime: 0, required: 1),
          jawab: HabitTally(onTime: 1, required: 1),
        ),
        result: MonthlyPointsResult(
          score: 75,
          tier: DiligenceTier.diligent,
          bonusMaxRupiah: 100000,
          bonusRupiah: 75000,
          bonusStatus: MonthlyBonusStatus.pending,
          habitBp: {},
        ),
        details: [
          HabitObligationDetail(
            habit: ReportingHabit.setor,
            tableName: 'nota_lahan',
            rowId: 'nl-late-1',
            dateYmd: '2026-03-14',
            isOnTime: false,
            summary: 'Setor nota 2026-03-14',
          ),
        ],
        ownerPromise: OwnerPromiseSummary(
          remittancesConfirmedWithin3Days: 3,
          totalRemittancesConfirmed: 4,
          questionsAnsweredWithin3Days: 1,
          totalQuestionsAnswered: 1,
        ),
        achievementPercent: 45,
        suggestRelaxation: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pointsRepositoryProvider.overrideWithValue(spy),
          ],
          child: const MaterialApp(
            locale: Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PointsScreen(
              args: PointsScreenArgs(
                tenancyId: 'ten-1',
                monthYm: '2026-03',
                isOwner: true,
                preloadedReport: report,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify disclaimer, score 75, tier Rajin, side-by-side 45%
      expect(find.byKey(const Key('points_owner_disclaimer_card')), findsOneWidget);
      expect(find.text('75'), findsOneWidget);
      expect(find.text('Rajin'), findsOneWidget);
      expect(
        find.byKey(const Key('points_achievement_side_by_side')),
        findsOneWidget,
      );

      // Assert NO forbidden words ("curang", "jujur", "nakal") anywhere on screen
      final allTexts = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => (w.data ?? '').toLowerCase())
          .join(' ');
      expect(allTexts.contains('curang'), isFalse);
      expect(allTexts.contains('jujur'), isFalse);
      expect(allTexts.contains('nakal'), isFalse);

      // Tap missed item -> opens detail dialog with record info
      await tester.scrollUntilVisible(
        find.byKey(const Key('points_missed_nota_lahan_nl-late-1')),
        200,
      );
      await tester.tap(
        find.byKey(const Key('points_missed_nota_lahan_nl-late-1')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('points_record_detail_dialog')),
        findsOneWidget,
      );
      expect(find.text('nota_lahan • nl-late-1'), findsOneWidget);
    });
  });
}

class _FixedSessionController extends SessionController {
  final UserSession? initial;
  _FixedSessionController(this.initial);

  @override
  UserSession? build() => initial;
}
