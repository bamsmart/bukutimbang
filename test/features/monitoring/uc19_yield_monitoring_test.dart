import 'dart:convert';
import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/monitoring/data/monitoring_repository.dart';
import 'package:bukutimbang/features/monitoring/domain/yield_monitoring.dart';
import 'package:bukutimbang/features/monitoring/ui/plot_detail_screen.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/ui/owner_plots_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _SeqId implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'u19-${++_n}';
}

class _FixedClock implements Clock {
  final String iso;
  const _FixedClock(this.iso);
  @override
  DateTime nowUtc() => DateTime.parse(iso).toUtc();
  @override
  String nowIsoUtc() => iso;
}

Future<({PowerSyncDatabase db, Directory tempDir})> _openTempDb() async {
  final dir = await Directory.systemTemp.createTemp('bt_uc19_');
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

PlotDetail _fakePlotDetail({
  required String id,
  required String name,
  PlotCommodity commodity = PlotCommodity.rubber,
  int areaM2 = 20000,
  bool alreadyProducing = true,
  PlotStatus status = PlotStatus.active,
  String? restingUntil,
  String workerName = 'Budi',
}) {
  return PlotDetail(
    plot: Plot(
      id: id,
      ownerAccountId: 'o-1',
      name: name,
      commodity: commodity,
      areaM2: areaM2,
      alreadyProducing: alreadyProducing,
      maxIdleDays: 14,
      maxRemitDays: 3,
      status: status,
      restingUntilYmd: restingUntil,
      createdAt: '2026-01-01T00:00:00Z',
    ),
    tenancies: [
      TenancyDetail(
        tenancy: Tenancy(
          id: 'ten-$id',
          plotId: id,
          workerAccountId: 'w-1',
          workerName: workerName,
          areaM2: areaM2,
          wageMode: WageMode.shareCrop,
          paymentMethod: SharePaymentMethod.viaWorker,
          maxCashAdvanceRupiah: 0,
          startDateYmd: '2026-01-01',
          status: TenancyStatus.active,
          createdAt: '2026-01-01T00:00:00Z',
        ),
        shareRules: const [],
      ),
    ],
  );
}

void main() {
  final vectors = jsonDecode(
    File('docs/contoh-hitungan.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  group('UC-19-T1 & T6: JSON vectors R11_hasil_wajar, R12_capaian, R15_belum_dijual', () {
    test('R11_hasil_wajar vectors all match docs/contoh-hitungan.json', () {
      final cases = vectors['R11_hasil_wajar'] as List<dynamic>;
      for (final raw in cases) {
        final c = raw as Map<String, dynamic>;
        final input = c['masukan'] as Map<String, dynamic>;
        final expected = (c['hasil'] as Map<String, dynamic>)['wajar_gram'] as int;

        if (input.containsKey('komoditas')) {
          final commodity = input['komoditas'] == 'karet'
              ? PlotCommodity.rubber
              : PlotCommodity.oilPalm;
          final res = calculateFairYield(
            alreadyProducing: true,
            commodity: commodity,
            areaM2: input['luas_m2'] as int,
            activeDays: 30,
            totalDaysInMonth: 30,
          );
          expect(res!.proratedGram, expected);
        } else if (input.containsKey('tiga_bulan_gram')) {
          final grams = (input['tiga_bulan_gram'] as List<dynamic>).cast<int>();
          final history = [
            for (var i = 0; i < grams.length; i++)
              HistoricalYieldMonth(
                monthYm: '2026-0${i + 1}',
                actualGram: grams[i],
                achievementPercent: 95,
                activeDays: 30,
                totalDaysInMonth: 30,
              ),
          ];
          final res = calculateFairYield(
            alreadyProducing: true,
            commodity: PlotCommodity.rubber,
            areaM2: 20000,
            activeDays: 30,
            totalDaysInMonth: 30,
            recentMonthsNewestFirst: history,
          );
          expect(res!.source, FairYieldSource.threeMonths);
          expect(res.proratedGram, expected);
        } else {
          final res = calculateFairYield(
            alreadyProducing: true,
            commodity: PlotCommodity.rubber,
            areaM2: 20000,
            ownerOverrideFullMonthGram: input['wajar_penuh_gram'] as int,
            activeDays: input['hari_aktif'] as int,
            totalDaysInMonth: input['hari_bulan'] as int,
          );
          expect(res!.proratedGram, expected);
        }
      }
    });

    test('R12_capaian vectors all match docs/contoh-hitungan.json', () {
      final cases = vectors['R12_capaian'] as List<dynamic>;
      for (final raw in cases) {
        final c = raw as Map<String, dynamic>;
        final input = c['masukan'] as Map<String, dynamic>;
        final expected = c['hasil'] as Map<String, dynamic>;

        final res = calculateAchievement(
          actualGram: input['realita_gram'] as int,
          fairGram: input['wajar_gram'] as int,
        );
        expect(res.achievementPercent, expected['capaian'] as int);
        expect(res.status.dbValue, expected['status'] as String);
      }
    });

    test('R15_belum_dijual vectors all match docs/contoh-hitungan.json (K6)', () {
      final cases = vectors['R15_belum_dijual'] as List<dynamic>;
      for (final raw in cases) {
        final c = raw as Map<String, dynamic>;
        final input = c['masukan'] as Map<String, dynamic>;
        final expected = c['hasil'] as Map<String, dynamic>;

        final res = calculateAchievement(
          actualGram: input['realita_gram'] as int,
          fairGram: input['wajar_gram'] as int,
          unsoldHarvestGram: input['belum_dijual_gram'] as int,
        );
        expect(res.achievementPercent, expected['capaian'] as int);
        expect(
          res.achievementWithUnsoldPercent,
          expected['capaian_dengan_panen'] as int,
        );
        final expectedStatus = expected['status'] == 'menunggu dijual'
            ? AchievementStatus.waitingSale
            : AchievementStatus.farBelow;
        expect(res.status, expectedStatus);
      }
    });

    test('R11 excludes red months (<65%) unless owner accepted reason, and excludes <half-month active', () {
      final redUnaccepted = const HistoricalYieldMonth(
        monthYm: '2025-06',
        actualGram: 120000,
        achievementPercent: 40,
        lowYieldReasonAccepted: false,
        activeDays: 30,
        totalDaysInMonth: 30,
      );
      expect(redUnaccepted.isUsableForBenchmark, isFalse);

      final redAccepted = const HistoricalYieldMonth(
        monthYm: '2025-06',
        actualGram: 120000,
        achievementPercent: 40,
        lowYieldReasonAccepted: true,
        activeDays: 30,
        totalDaysInMonth: 30,
      );
      expect(redAccepted.isUsableForBenchmark, isTrue);

      final lessThanHalf = const HistoricalYieldMonth(
        monthYm: '2026-05',
        actualGram: 150000,
        achievementPercent: 90,
        activeDays: 14,
        totalDaysInMonth: 30,
      );
      expect(lessThanHalf.isUsableForBenchmark, isFalse);

      // K3: not producing -> null fair yield
      expect(
        calculateFairYield(
          alreadyProducing: false,
          commodity: PlotCommodity.rubber,
          areaM2: 20000,
          activeDays: 30,
          totalDaysInMonth: 30,
        ),
        isNull,
      );

      // K5: tenancy starts day 20 of 30-day month -> 11 active days -> 121 kg
      final activeK5 = countActiveDaysInMonth(
        year: 2026,
        month: 6,
        asOfDateUtc: DateTime.utc(2026, 6, 30),
        tenancyIntervals: const [(startYmd: '2026-06-20', endYmd: null)],
      );
      expect(activeK5, 11);
      final fairK5 = calculateFairYield(
        alreadyProducing: true,
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        activeDays: activeK5,
        totalDaysInMonth: 30,
      );
      expect(fairK5!.proratedGram, 121000);
    });
  });

  group('UC-19-T2, T5, T6: MonitoringRepository SQLite queries', () {
    test('excludes cancelled, rejected, duplicate, and other plots; handles K1, K4, K6, reasons & markers', () async {
      final setup = await _openTempDb();
      addTearDown(() async {
        await setup.db.close();
        await setup.tempDir.delete(recursive: true);
      });

      const clock = _FixedClock('2026-06-30T10:00:00Z');
      final plotRepo = PlotRepository(
        db: setup.db,
        clock: clock,
        idGenerator: _SeqId(),
      );
      final repo = MonitoringRepository(
        db: setup.db,
        clock: clock,
        idGenerator: _SeqId(),
        plotRepository: plotRepo,
      );

      // Seed 3 plots for K4: 2 rubber (p1 low, p2 high) + 1 oil palm (p3)
      for (final (id, name, comm, area) in [
        ('p-1', 'Kebun Simpang', 'karet', 20000),
        ('p-2', 'Kebun Atas', 'karet', 20000),
        ('p-3', 'Kebun Sawit', 'sawit', 10000),
      ]) {
        await setup.db.execute(
          '''
          INSERT INTO lahan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            pemilik_akun_id, nama, komoditas, luas_m2,
            sudah_menghasilkan, batas_hari_kosong, batas_hari_setor, status
          ) VALUES (?, '2026-01-01T00:00:00Z', 'o-1', 'hp-o', 'o-1', ?, ?, ?, 1, 14, 3, 'aktif')
          ''',
          [id, name, comm, area],
        );
        await setup.db.execute(
          '''
          INSERT INTO garapan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, penggarap_akun_id, nama_penggarap,
            luas_m2, cara_upah, cara_bayar, batas_kasbon, mulai, status
          ) VALUES (?, '2026-01-01T00:00:00Z', 'o-1', 'hp-o', ?, 'w-1', 'Budi', ?, 'bagi_hasil', 'lewat_penggarap', 0, '2026-01-01', 'aktif')
          ''',
          ['t-$id', id, area],
        );
      }

      // p-1 valid receipt: 149 kg (K1: 45% of 330 kg!)
      await setup.db.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, tanggal, nama_pengepul,
          bruto_gram, potongan_gram, netto_gram, kg_perkiraan,
          harga_per_kg, penyesuaian, nilai, bagian_pemilik, bagian_penggarap,
          label_sumber, pihak_sama, dihubungkan_susulan, foto_path
        ) VALUES ('nl-valid', '2026-06-10T10:00:00Z', 'w-1', 'hp-w',
          'p-1', 't-p-1', '2026-06-10', 'Pak Jaya',
          149000, 0, 149000, 0, 14000, 0, 2086000, 1043000, 1043000,
          'dicatat_sendiri', 0, 0, '/tmp/a.jpg')
        ''',
      );
      // Excluded rows on p-1: cancelled, worker-rejected, duplicate
      await setup.db.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, tanggal, nama_pengepul,
          bruto_gram, potongan_gram, netto_gram, kg_perkiraan,
          harga_per_kg, penyesuaian, nilai, bagian_pemilik, bagian_penggarap,
          label_sumber, pihak_sama, dihubungkan_susulan, dibatalkan_pada
        ) VALUES ('nl-cancel', '2026-06-11T10:00:00Z', 'w-1', 'hp-w',
          'p-1', 't-p-1', '2026-06-11', 'Pak Jaya',
          100000, 0, 100000, 0, 14000, 0, 1400000, 700000, 700000,
          'dicatat_sendiri', 0, 0, '2026-06-11T12:00:00Z')
        ''',
      );
      await setup.db.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, tanggal, nama_pengepul,
          bruto_gram, potongan_gram, netto_gram, kg_perkiraan,
          harga_per_kg, penyesuaian, nilai, bagian_pemilik, bagian_penggarap,
          label_sumber, pihak_sama, dihubungkan_susulan, ditolak_penggarap_pada
        ) VALUES ('nl-rej', '2026-06-12T10:00:00Z', 'w-1', 'hp-w',
          'p-1', 't-p-1', '2026-06-12', 'Pak Jaya',
          100000, 0, 100000, 0, 14000, 0, 1400000, 700000, 700000,
          'dari_pengepul', 0, 0, '2026-06-12T12:00:00Z')
        ''',
      );
      await setup.db.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, tanggal, nama_pengepul,
          bruto_gram, potongan_gram, netto_gram, kg_perkiraan,
          harga_per_kg, penyesuaian, nilai, bagian_pemilik, bagian_penggarap,
          label_sumber, pihak_sama, dihubungkan_susulan, ganda_dari_id
        ) VALUES ('nl-dup', '2026-06-10T11:00:00Z', 'w-1', 'hp-w',
          'p-1', 't-p-1', '2026-06-10', 'Pak Jaya',
          149000, 0, 149000, 0, 14000, 0, 2086000, 1043000, 1043000,
          'dicatat_sendiri', 0, 0, 'nl-valid')
        ''',
      );

      // p-2 high rubber: 360 kg (>100% -> triggers cross-plot shift note with p-1!)
      await setup.db.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, tanggal, nama_pengepul,
          bruto_gram, potongan_gram, netto_gram, kg_perkiraan,
          harga_per_kg, penyesuaian, nilai, bagian_pemilik, bagian_penggarap,
          label_sumber, pihak_sama, dihubungkan_susulan, foto_path
        ) VALUES ('nl-p2', '2026-06-15T10:00:00Z', 'w-1', 'hp-w',
          'p-2', 't-p-2', '2026-06-15', 'Pak Jaya',
          360000, 0, 360000, 0, 14000, 0, 5040000, 2520000, 2520000,
          'dicatat_sendiri', 0, 0, '/tmp/b.jpg')
        ''',
      );

      // p-3 oil palm: 1100 kg
      await setup.db.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, tanggal, nama_pengepul,
          bruto_gram, potongan_gram, netto_gram, kg_perkiraan,
          harga_per_kg, penyesuaian, nilai, bagian_pemilik, bagian_penggarap,
          label_sumber, pihak_sama, dihubungkan_susulan, foto_path
        ) VALUES ('nl-p3', '2026-06-18T10:00:00Z', 'w-1', 'hp-w',
          'p-3', 't-p-3', '2026-06-18', 'Pak Jaya',
          1100000, 0, 1100000, 0, 2600, 0, 2860000, 1430000, 1430000,
          'dicatat_sendiri', 0, 0, '/tmp/c.jpg')
        ''',
      );

      final summary = await repo.loadOwnerHomeSummary(
        ownerAccountId: 'o-1',
        monthYm: '2026-06',
      );
      // K4: 3 cards, 1 total Rupiah, 2 separate kg totals
      expect(summary.plots.length, 3);
      expect(summary.totalOwnerShareRupiah, 1043000 + 2520000 + 1430000);
      expect(summary.totalRubberGram, 149000 + 360000);
      expect(summary.totalOilPalmGram, 1100000);

      // K1: lowest achievement (p-1, 45%, jauh_di_bawah) is FIRST!
      expect(summary.plots.first.plotDetail.plot.id, 'p-1');
      expect(summary.plots.first.achievement!.achievementPercent, 45);
      expect(summary.plots.first.achievement!.status, AchievementStatus.farBelow);

      // Cross-plot shift suspected because same owner & same worker (p-1 low, p-2 high)
      expect(summary.plots.first.crossPlotShiftSuspected, isTrue);

      // K6: Add unsold 90 kg harvest on p-1 -> stays 45% with status waitingSale!
      await setup.db.execute(
        '''
        INSERT INTO panen (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, waktu, berat_kebun_gram, lokasi_tiruan, keadaan
        ) VALUES ('pan-unsold', '2026-06-25T10:00:00Z', 'w-1', 'hp-w',
          'p-1', 't-p-1', '2026-06-25T10:00:00Z', 90000, 0, 'ditahan')
        ''',
      );
      final summaryK6 = await repo.loadOwnerHomeSummary(
        ownerAccountId: 'o-1',
        monthYm: '2026-06',
      );
      expect(summaryK6.plots.first.achievement!.achievementPercent, 45);
      expect(summaryK6.plots.first.achievement!.status, AchievementStatus.waitingSale);

      // UC-19-T5: hama without camera photo is rejected; with camera photo succeeds and owner can accept
      await expectLater(
        () => repo.submitLowYieldReason(
          plotId: 'p-1',
          monthYm: '2026-06',
          currentFairGram: 330000,
          reason: LowYieldReason.pest,
          actorAccountId: 'w-1',
          deviceCode: 'hp-w',
          cameraPhotoPath: null,
          isFromAppCamera: false,
        ),
        throwsArgumentError,
      );
      await repo.submitLowYieldReason(
        plotId: 'p-1',
        monthYm: '2026-06',
        currentFairGram: 330000,
        reason: LowYieldReason.pest,
        actorAccountId: 'w-1',
        deviceCode: 'hp-w',
        cameraPhotoPath: '/local/hama.jpg',
        isFromAppCamera: true,
      );
      final accepted = await repo.respondToLowYieldReason(
        plotId: 'p-1',
        monthYm: '2026-06',
        accepted: true,
      );
      expect(accepted.reasonAccepted, isTrue);

      // Owner fair yield override -> saved as diisi_pemilik
      final override = await repo.saveOwnerFairYieldOverride(
        plotId: 'p-1',
        monthYm: '2026-06',
        fairGram: 300000,
        actorAccountId: 'o-1',
        deviceCode: 'hp-o',
      );
      expect(override.source, FairYieldSource.ownerOverride);
      expect(override.fairGram, 300000);

      // Chart markers (kegiatan_kebun pemupukan + garapan mulai)
      await setup.db.execute(
        '''
        INSERT INTO kegiatan_kebun (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, pekerjaan, rencana, selesai, status, lokasi_tiruan
        ) VALUES ('keg-1', '2026-06-05T08:00:00Z', 'w-1', 'hp-w',
          'p-1', 'Pemupukan NPK', '2026-06-05', '2026-06-05', 'selesai', 0)
        ''',
      );
      final series = await repo.loadMonthlySeries(
        plotDetail: summary.plots.first.plotDetail,
        endMonthYm: '2026-06',
        monthCount: 2,
      );
      expect(series.last.hasFertilizingMarker, isTrue);
    });
  });

  group('UC-19-T3, T4, T5: UI widget tests', () {
    testWidgets('OwnerPlotsScreen shows K4 separate kg totals, K1 ordering, resting & K3 not-producing', (tester) async {
      final lowCard = PlotMonitoringCard(
        plotDetail: _fakePlotDetail(id: 'p-low', name: 'Kebun Rendah'),
        monthYm: '2026-06',
        actualGram: 149000,
        unverifiedGram: 0,
        ownerShareRupiah: 1000000,
        unsoldGram: 0,
        unsoldHarvestCount: 0,
        fairYield: const FairYieldResult(
          fullMonthGram: 330000,
          proratedGram: 330000,
          source: FairYieldSource.initialBenchmark,
          benchmarkPerHaGram: 165000,
          activeDays: 30,
          totalDaysInMonth: 30,
        ),
        achievement: calculateAchievement(actualGram: 149000, fairGram: 330000),
      );
      final notProducingCard = PlotMonitoringCard(
        plotDetail: _fakePlotDetail(
          id: 'p-young',
          name: 'Kebun Baru Tanam',
          commodity: PlotCommodity.oilPalm,
          alreadyProducing: false,
        ),
        monthYm: '2026-06',
        actualGram: 0,
        unverifiedGram: 0,
        ownerShareRupiah: 0,
        unsoldGram: 0,
        unsoldHarvestCount: 0,
      );
      final restingCard = PlotMonitoringCard(
        plotDetail: _fakePlotDetail(
          id: 'p-rest',
          name: 'Kebun Istirahat',
          status: PlotStatus.resting,
          restingUntil: '2026-09-01',
        ),
        monthYm: '2026-06',
        actualGram: 0,
        unverifiedGram: 0,
        ownerShareRupiah: 0,
        unsoldGram: 0,
        unsoldHarvestCount: 0,
      );

      final summary = OwnerHomeMonitoringSummary(
        plots: [lowCard, notProducingCard, restingCard],
        totalOwnerShareRupiah: 1000000,
        totalRubberGram: 149000,
        totalOilPalmGram: 0,
        hasRubberPlots: true,
        hasOilPalmPlots: true,
      );

      await tester.pumpWidget(
        _wrapUi(OwnerPlotsScreen(preloadedSummary: summary)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('owner_total_rupiah_text')), findsOneWidget);
      expect(find.byKey(const Key('owner_total_rubber_kg_text')), findsOneWidget);
      expect(find.byKey(const Key('owner_total_palm_kg_text')), findsOneWidget);
      expect(find.text('45%'), findsOneWidget);
      expect(find.text('Belum menghasilkan'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Istirahat sampai 2026-09-01'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Istirahat sampai 2026-09-01'), findsOneWidget);
      expect(find.textContaining('curang'), findsNothing);
    });

    testWidgets('OwnerPlotsScreen shows inline detail when owner has exactly 1 plot', (tester) async {
      final onlyCard = PlotMonitoringCard(
        plotDetail: _fakePlotDetail(id: 'p-only', name: 'Kebun Tunggal'),
        monthYm: '2026-06',
        actualGram: 318000,
        unverifiedGram: 0,
        ownerShareRupiah: 2226000,
        unsoldGram: 0,
        unsoldHarvestCount: 0,
        fairYield: const FairYieldResult(
          fullMonthGram: 330000,
          proratedGram: 330000,
          source: FairYieldSource.initialBenchmark,
          benchmarkPerHaGram: 165000,
          activeDays: 30,
          totalDaysInMonth: 30,
        ),
        achievement: calculateAchievement(actualGram: 318000, fairGram: 330000),
      );
      final summary = OwnerHomeMonitoringSummary(
        plots: [onlyCard],
        totalOwnerShareRupiah: 2226000,
        totalRubberGram: 318000,
        totalOilPalmGram: 0,
        hasRubberPlots: true,
        hasOilPalmPlots: false,
      );

      await tester.pumpWidget(
        _wrapUi(OwnerPlotsScreen(preloadedSummary: summary)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('single_plot_inline_detail')), findsOneWidget);
    });

    testWidgets('PlotDetailScreen shows chart markers, blocks hama without camera photo, and opens polite WA', (tester) async {
      Uri? launchedUri;
      final card = PlotMonitoringCard(
        plotDetail: _fakePlotDetail(id: 'p-1', name: 'Kebun Simpang'),
        monthYm: '2026-06',
        actualGram: 149000,
        unverifiedGram: 0,
        ownerShareRupiah: 1000000,
        unsoldGram: 0,
        unsoldHarvestCount: 0,
        fairYield: const FairYieldResult(
          fullMonthGram: 330000,
          proratedGram: 330000,
          source: FairYieldSource.initialBenchmark,
          benchmarkPerHaGram: 165000,
          activeDays: 30,
          totalDaysInMonth: 30,
        ),
        achievement: calculateAchievement(actualGram: 149000, fairGram: 330000),
      );

      await tester.pumpWidget(
        _wrapUi(
          PlotDetailScreen(
            args: PlotDetailArgs(
              card: card,
              preloadedSeries: const [
                MonthlyYieldPoint(
                  monthYm: '2026-06',
                  actualGram: 149000,
                  fairGram: 330000,
                  hasFertilizingMarker: true,
                  hasWorkerChangeMarker: true,
                ),
              ],
              onLaunchExternalUri: (uri) async {
                launchedUri = uri;
                return true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('marker_fert_2026-06')), findsOneWidget);
      expect(find.byKey(const Key('marker_worker_2026-06')), findsOneWidget);

      // Tap polite WA ask
      await tester.tap(find.byKey(const Key('ask_worker_wa_button')));
      await tester.pumpAndSettle();
      expect(launchedUri, isNotNull);
      final decoded = Uri.decodeFull(launchedUri.toString()).toLowerCase();
      expect(decoded, contains('wa.me'));
      expect(decoded, isNot(contains('curang')));
      expect(decoded, isNot(contains('dicuri')));

      // Select hama and submit without camera photo -> shows validation error
      await tester.scrollUntilVisible(
        find.byKey(const Key('submit_reason_button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const Key('reason_chip_hama')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reason_chip_hama')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('take_reason_photo_button')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('submit_reason_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('submit_reason_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reason_error_text')), findsOneWidget);
    });
  });
}
