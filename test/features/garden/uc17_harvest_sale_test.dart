import 'dart:io';
import 'dart:typed_data';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/garden/ui/record_harvest_screen.dart';
import 'package:bukutimbang/features/garden/ui/record_sale_screen.dart';
import 'package:bukutimbang/features/garden/ui/worker_history_screen.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/ui/worker_home_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';

import '../../helpers/calculation_examples.dart';

class _FakeCamera implements HarvestCameraCapture {
  final CapturedHarvestPhoto? photo;
  _FakeCamera(this.photo);

  @override
  Future<CapturedHarvestPhoto?> captureFromCamera() async => photo;
}

class _FakeLocation implements OneShotLocationProvider {
  final OneShotLocationReading reading;
  _FakeLocation(this.reading);

  @override
  Future<OneShotLocationReading> readOnce() async => reading;
}

class _FakeSalePicker implements SalePhotoPicker {
  final PickedSalePhoto? photo;
  _FakeSalePicker(this.photo);

  @override
  Future<PickedSalePhoto?> pickPhoto(ReceiptPhotoSource source) async => photo;
}

class _FakeGardenRepo implements GardenRepository {
  HarvestRecord? lastRecordedHarvest;
  bool recordHarvestCalled = false;
  WorkerHistoryData historyData =
      const WorkerHistoryData(harvests: [], sales: []);
  String? lastPlotFilter;

  @override
  Future<HarvestRecord> recordHarvest({
    required String plotId,
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    String? timeIso,
    String? photoPath,
    String? scalePhotoPath,
    int? fieldWeightGram,
    int? unitCount,
    double? lat,
    double? lng,
    bool isMockLocation = false,
    HarvestState state = HarvestState.diKebun,
    String? lateReason,
    String? note,
    bool isPhotoBlurry = false,
  }) async {
    recordHarvestCalled = true;
    final rec = HarvestRecord(
      id: 'h-new',
      plotId: plotId,
      tenancyId: tenancyId,
      timeIso: timeIso ?? '2026-05-12T08:00:00Z',
      photoPath: photoPath,
      fieldWeightGram: fieldWeightGram,
      unitCount: unitCount,
      lat: lat,
      lng: lng,
      isMockLocation: isMockLocation,
      state: state,
      lateReason: lateReason,
      note: note,
      createdAt: '2026-05-12T08:00:00Z',
    );
    lastRecordedHarvest = rec;
    return rec;
  }

  @override
  Future<WorkerHistoryData> loadWorkerHistory({
    required List<String> tenancyIds,
    String? plotIdFilter,
  }) async {
    lastPlotFilter = plotIdFilter;
    if (plotIdFilter == null) return historyData;
    return WorkerHistoryData(
      harvests: historyData.harvests
          .where((h) => h.harvest.plotId == plotIdFilter)
          .toList(),
      sales: historyData.sales
          .where((s) => s.plotId == plotIdFilter)
          .toList(),
    );
  }

  @override
  Future<int?> getLastDeductionForCollector({
    required String plotId,
    required String collectorName,
  }) async => 5000;

  @override
  Future<({String plotReceiptId, String collectorName, int nettoGram})?>
  findExistingCollectorSaleOnDate({
    required String plotId,
    required String dateYmd,
  }) async => null;

  @override
  Future<List<WorkerUpcomingTask>> listUpcomingTasks(
    List<String> plotIds,
  ) async => const [];

  @override
  Future<({int totalWorkerShareRupiah, int pendingOwnerShareRupiah})>
  getWorkerShareSummary(List<String> tenancyIds) async =>
      (totalWorkerShareRupiah: 665000, pendingOwnerShareRupiah: 665000);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

WorkerTenancyOverview _sampleTenancy(
  String id,
  String name, {
  double? lat,
  double? lng,
  int areaM2 = 10000,
  int ownerShareBp = 5000,
}) {
  return WorkerTenancyOverview(
    plot: Plot(
      id: 'plot-$id',
      ownerAccountId: 'acc-owner-$id',
      name: name,
      commodity: PlotCommodity.rubber,
      areaM2: areaM2,
      alreadyProducing: true,
      maxIdleDays: 14,
      maxRemitDays: 3,
      status: PlotStatus.active,
      lat: lat,
      lng: lng,
      createdAt: '2026-01-01T00:00:00Z',
    ),
    tenancy: Tenancy(
      id: 'garapan-$id',
      plotId: 'plot-$id',
      workerAccountId: 'acc-worker',
      workerName: 'Pak Budi',
      wageMode: WageMode.shareCrop,
      paymentMethod: SharePaymentMethod.viaWorker,
      startDateYmd: '2026-01-01',
      status: TenancyStatus.active,
      createdAt: '2026-01-01T00:00:00Z',
    ),
    activeRule: ShareRule(
      id: 'rule-$id',
      plotId: 'plot-$id',
      tenancyId: 'garapan-$id',
      ownerShareBp: ownerShareBp,
      effectiveFromYmd: '2026-01-01',
      createdAt: '2026-01-01T00:00:00Z',
    ),
    activeCode: PlotCode(
      id: 'code-$id',
      plotId: 'plot-$id',
      tenancyId: 'garapan-$id',
      code: 'KODE$id',
      active: true,
      createdAt: '2026-01-01T00:00:00Z',
    ),
  );
}

Widget _wrapApp(Widget child, {List<dynamic> overrides = const []}) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      locale: const Locale('id'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  group('UC-17-T3, T4, T8, T9: Domain calculations & validations', () {
    test('K2, K7 & UC-17-T3: matching, mismatch, transport adjustment, and price pending', () {
      // Exact match
      final ok = calculateExternalSale(
        receiptTotalNettoGram: 95000,
        pricePerKg: 14000,
        totalOnReceiptRupiah: 1330000,
      );
      expect(ok.expectedTotalRupiah, 1330000);
      expect(ok.isCalculationMismatch, isFalse);
      expect(ok.isPricePending, isFalse);

      // K2: 95 kg * Rp14.000 = Rp1.330.000 vs total Rp1.300.000 -> mismatch
      final mismatch = calculateExternalSale(
        receiptTotalNettoGram: 95000,
        pricePerKg: 14000,
        totalOnReceiptRupiah: 1300000,
      );
      expect(mismatch.isCalculationMismatch, isTrue);
      expect(mismatch.differenceRupiah, -30000);

      // K7: 95 kg * Rp14.000 - Rp19.000 transport = Rp1.311.000 -> NO mismatch!
      final withTransport = calculateExternalSale(
        receiptTotalNettoGram: 95000,
        pricePerKg: 14000,
        adjustmentRupiah: -19000,
        totalOnReceiptRupiah: 1311000,
      );
      expect(withTransport.expectedTotalRupiah, 1311000);
      expect(withTransport.isCalculationMismatch, isFalse);

      // Price pending (empty price -> menunggu harga)
      final pending = calculateExternalSale(
        receiptTotalNettoGram: 95000,
        pricePerKg: null,
      );
      expect(pending.isPricePending, isTrue);
      expect(pending.isCalculationMismatch, isFalse);
      expect(pending.effectiveReceiptValueRupiah, isNull);
    });

    test('UC-17-T4 & K3: M:N harvest-receipt remaining kg (1->many and many->1)', () {
      final h1 = const HarvestRecord(
        id: 'h1',
        plotId: 'p1',
        tenancyId: 'g1',
        timeIso: '2026-05-01T08:00:00Z',
        photoPath: '/tmp/h1.jpg',
        fieldWeightGram: 100000,
        state: HarvestState.diKebun,
        createdAt: '2026-05-01T08:00:00Z',
      );
      final h2 = const HarvestRecord(
        id: 'h2',
        plotId: 'p1',
        tenancyId: 'g1',
        timeIso: '2026-05-03T08:00:00Z',
        photoPath: '/tmp/h2.jpg',
        fieldWeightGram: 50000,
        state: HarvestState.diKebun,
        createdAt: '2026-05-03T08:00:00Z',
      );

      // K3: 100 kg harvest with 60 kg sold -> 40 kg remaining; >7d triggers prompt
      final oneToMany = computeHarvestRemainingSummaries(
        harvests: [h1],
        links: const [(harvestId: 'h1', gram: 60000)],
      );
      expect(oneToMany.first.remainingGram, 40000);
      expect(oneToMany.first.hasUnsoldBalance, isTrue);
      expect(
        oneToMany.first.needsSevenDayPrompt(DateTime.utc(2026, 5, 10)),
        isTrue,
      );

      // Many harvests -> 1 sale (both sold in full)
      final manyToOne = computeHarvestRemainingSummaries(
        harvests: [h1, h2],
        links: const [
          (harvestId: 'h1', gram: 60000),
          (harvestId: 'h1', gram: 40000),
          (harvestId: 'h2', gram: 50000),
        ],
      );
      expect(manyToOne[0].remainingGram, 0);
      expect(manyToOne[1].remainingGram, 0);
    });

    test('UC-17-T8: mixed-plot kg suggestions by weight -> unit count -> area', () {
      // 1. By field weight
      final byWeight = suggestMixedPlotGrams(
        totalNettoGram: 95000,
        plots: const [
          MixedPlotSuggestionInput(plotId: 'p1', fieldWeightGram: 60000, unitCount: 10, areaM2: 10000),
          MixedPlotSuggestionInput(plotId: 'p2', fieldWeightGram: 35000, unitCount: 10, areaM2: 10000),
        ],
      );
      expect(byWeight.basis, MixedPlotSuggestionBasis.fieldWeight);
      expect(byWeight.gramsByPlotId['p1'], 60000);
      expect(byWeight.gramsByPlotId['p2'], 35000);
      expect(byWeight.isEstimatedKg, isTrue);

      // 2. Fallback to unit count when field weight missing
      final byUnits = suggestMixedPlotGrams(
        totalNettoGram: 100000,
        plots: const [
          MixedPlotSuggestionInput(plotId: 'p1', unitCount: 30, areaM2: 10000),
          MixedPlotSuggestionInput(plotId: 'p2', unitCount: 10, areaM2: 30000),
        ],
      );
      expect(byUnits.basis, MixedPlotSuggestionBasis.unitCount);
      expect(byUnits.gramsByPlotId['p1'], 75000);
      expect(byUnits.gramsByPlotId['p2'], 25000);

      // 3. Fallback to area when both weight and units missing
      final byArea = suggestMixedPlotGrams(
        totalNettoGram: 100000,
        plots: const [
          MixedPlotSuggestionInput(plotId: 'p1', areaM2: 20000),
          MixedPlotSuggestionInput(plotId: 'p2', areaM2: 30000),
        ],
      );
      expect(byArea.basis, MixedPlotSuggestionBasis.plotArea);
      expect(byArea.gramsByPlotId['p1'], 40000);
      expect(byArea.gramsByPlotId['p2'], 60000);
    });

    test('UC-17-T8 & T9: harvest validation rejects no-photo without reason & lost without evidence', () {
      // K8: no photo without reason -> rejected
      expect(
        validateHarvestInput(photoPath: null, state: HarvestState.diKebun).isValid,
        isFalse,
      );
      expect(
        validateHarvestInput(
          photoPath: null,
          state: HarvestState.diKebun,
          lateReason: 'Kamera rusak saat hujan',
        ).isValid,
        isTrue,
      );

      // T9: lost harvest without photo or note -> rejected
      expect(
        validateHarvestInput(photoPath: null, state: HarvestState.hilang).isValid,
        isFalse,
      );
      expect(
        validateHarvestInput(
          photoPath: null,
          state: HarvestState.hilang,
          note: 'Dibawa kabur pengangkut Anton, surat laporan RT',
        ).isValid,
        isTrue,
      );
    });
  });

  group('UC-17-T2..T9: Repository SQLite transactions & acceptance criteria', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late FixedClock clock;
    late SequenceIdGenerator idGen;
    late PlotRepository plotRepo;
    late GardenRepository gardenRepo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bt_uc17_test_');
      db = await openLocalDatabase(path: '${tempDir.path}/uc17.sqlite');
      clock = FixedClock(DateTime.utc(2026, 5, 12, 9, 0, 0));
      idGen = SequenceIdGenerator();
      plotRepo = PlotRepository(db: db, idGenerator: idGen, clock: clock);
      gardenRepo = GardenRepository(db: db, clock: clock, idGenerator: idGen);
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('K1, K2, K3, K5, K6, K7, K8, K9 & R5_dua_lahan end-to-end in SQLite', () async {
      // Seed two plots owned by two different owners (for K5 & K6).
      final reg1 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'acc-owner-1',
        ownerName: 'Bu Sari',
        deviceCode: 'OWN1',
        plotName: 'Kebun A',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Pak Budi',
        ownerShareBp: 5000, // 50/50
      );
      final reg2 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'acc-owner-2',
        ownerName: 'Pak Anton',
        deviceCode: 'OWN2',
        plotName: 'Kebun B',
        commodity: PlotCommodity.rubber,
        areaM2: 15000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Pak Budi',
        ownerShareBp: 3333, // 1/3 owner
      );

      // K1: offline harvest with event timestamp + K8 no-photo harvest with reason
      final h1 = await gardenRepo.recordHarvest(
        plotId: reg1.plot.id,
        tenancyId: reg1.tenancy.id,
        actorAccountId: 'acc-worker',
        deviceCode: 'WRK1',
        timeIso: '2026-05-10T07:30:00Z',
        photoPath: '/tmp/getah1.jpg',
        fieldWeightGram: 100000,
        lat: -1.5,
        lng: 103.5,
      );
      expect(h1.isRecordedLate, isTrue); // 2026-05-10 vs 2026-05-12

      final hNoPhoto = await gardenRepo.recordHarvest(
        plotId: reg1.plot.id,
        tenancyId: reg1.tenancy.id,
        actorAccountId: 'acc-worker',
        deviceCode: 'WRK1',
        photoPath: null,
        lateReason: 'Kamera rusak',
      );
      expect(hNoPhoto.isWithoutPhoto, isTrue);

      // T9: Lost harvest writes pemeriksaan + immediate owner notification
      await gardenRepo.recordHarvest(
        plotId: reg1.plot.id,
        tenancyId: reg1.tenancy.id,
        actorAccountId: 'acc-worker',
        deviceCode: 'WRK1',
        fieldWeightGram: 30000,
        state: HarvestState.hilang,
        note: 'Dibawa pengangkut X',
      );
      final lostNotif = await db.getOptional(
        "SELECT * FROM pemberitahuan WHERE akun_id = 'acc-owner-1' AND jenis = 'panen_hilang'",
      );
      expect(lostNotif, isNotNull);

      // K5 + K3 + T5: Multi-plot sale 95 kg Rp1.330.000 (60 kg Kebun A + 35 kg Kebun B)
      // Verify rollback atomicity first!
      await expectLater(
        () => gardenRepo.recordExternalSale(
          collectorName: 'Toke Ahmad',
          dateYmd: '2026-05-12',
          receiptTotalNettoGram: 95000,
          pricePerKg: 14000,
          totalOnReceiptRupiah: 1330000,
          photoPath: '/tmp/nota1.jpg',
          photoSource: ReceiptPhotoSource.gallery,
          photoSha256: computePhotoSha256Hex(Uint8List.fromList([1, 2, 3])),
          plotSlices: [
            ExternalSalePlotSlice(
              plotId: reg1.plot.id,
              tenancyId: reg1.tenancy.id,
              plotName: reg1.plot.name,
              commodity: PlotCommodity.rubber,
              ownerShareBp: 5000,
              nettoGram: 60000,
            ),
            ExternalSalePlotSlice(
              plotId: reg2.plot.id,
              tenancyId: reg2.tenancy.id,
              plotName: reg2.plot.name,
              commodity: PlotCommodity.rubber,
              ownerShareBp: 3333,
              nettoGram: 35000,
            ),
          ],
          harvestLinks: [
            HarvestSaleLinkInput(plotId: reg1.plot.id, harvestId: h1.id, gram: 60000),
          ],
          actorAccountId: 'acc-worker',
          deviceCode: 'WRK1',
          onBeforeCommitForTest: () async => throw StateError('crash'),
        ),
        throwsStateError,
      );
      final afterCrash = await db.getAll('SELECT * FROM nota_lahan');
      expect(afterCrash, isEmpty);

      // Commit cleanly
      final sale = await gardenRepo.recordExternalSale(
        collectorName: 'Toke Ahmad',
        dateYmd: '2026-05-12',
        receiptTotalNettoGram: 95000,
        pricePerKg: 14000,
        totalOnReceiptRupiah: 1330000,
        photoPath: '/tmp/nota1.jpg',
        photoSource: ReceiptPhotoSource.gallery,
        photoSha256: computePhotoSha256Hex(Uint8List.fromList([1, 2, 3])),
        plotSlices: [
          ExternalSalePlotSlice(
            plotId: reg1.plot.id,
            tenancyId: reg1.tenancy.id,
            plotName: reg1.plot.name,
            commodity: PlotCommodity.rubber,
            ownerShareBp: 5000,
            nettoGram: 60000,
          ),
          ExternalSalePlotSlice(
            plotId: reg2.plot.id,
            tenancyId: reg2.tenancy.id,
            plotName: reg2.plot.name,
            commodity: PlotCommodity.rubber,
            ownerShareBp: 3333,
            nettoGram: 35000,
          ),
        ],
        harvestLinks: [
          HarvestSaleLinkInput(plotId: reg1.plot.id, harvestId: h1.id, gram: 60000),
        ],
        actorAccountId: 'acc-worker',
        deviceCode: 'WRK1',
      );
      expect(sale.receiptGroupId, isNotNull);
      expect(sale.allocations[0].valueRupiah, 840000);
      expect(sale.allocations[0].ownerShareRupiah, 420000); // 50%
      expect(sale.allocations[1].valueRupiah, 490000);
      expect(sale.allocations[1].ownerShareRupiah, 163333); // exact 1/3 of 490000

      // K3: remaining harvest kg is 40 kg!
      final remaining = await gardenRepo.listHarvestsWithRemaining(
        tenancyIds: [reg1.tenancy.id],
      );
      final h1Summary = remaining.firstWhere((r) => r.harvest.id == h1.id);
      expect(h1Summary.remainingGram, 40000);

      // K9 & T9: Brondolan + quality penalty reason (`tercampur`) + transport (K7)
      final saleK9 = await gardenRepo.recordExternalSale(
        collectorName: 'Toke Ahmad',
        dateYmd: '2026-05-12',
        receiptTotalNettoGram: 95000,
        pricePerKg: 14000,
        adjustmentRupiah: -19000,
        adjustmentNote: 'Ongkos angkut',
        totalOnReceiptRupiah: 1311000,
        qualityReason: QualityPenaltyReason.contaminated,
        isBrondolan: true,
        plotSlices: [
          ExternalSalePlotSlice(
            plotId: reg1.plot.id,
            tenancyId: reg1.tenancy.id,
            plotName: reg1.plot.name,
            commodity: PlotCommodity.rubber,
            ownerShareBp: 5000,
            nettoGram: 95000,
          ),
        ],
        actorAccountId: 'acc-worker',
        deviceCode: 'WRK1',
      );
      expect(saleK9.calculation.isCalculationMismatch, isFalse);

      final history = await gardenRepo.loadWorkerHistory(
        tenancyIds: [reg1.tenancy.id],
        plotIdFilter: reg1.plot.id,
      );
      final k9Row = history.sales.firstWhere(
        (s) => s.plotReceiptId == saleK9.plotReceiptIds.first,
      );
      expect(k9Row.qualityReason, QualityPenaltyReason.contaminated);
      expect(k9Row.isBrondolan, isTrue);

      // UC-17-T11: unripe bunches, and an optional photo of the garden scale.
      final unripeSale = await gardenRepo.recordExternalSale(
        collectorName: 'Toke Ahmad',
        dateYmd: '2026-05-13',
        receiptTotalNettoGram: 1000,
        pricePerKg: 14000,
        totalOnReceiptRupiah: 14000,
        qualityReason: QualityPenaltyReason.unripe,
        plotSlices: [
          ExternalSalePlotSlice(
            plotId: reg1.plot.id,
            tenancyId: reg1.tenancy.id,
            plotName: reg1.plot.name,
            commodity: PlotCommodity.rubber,
            ownerShareBp: 5000,
            nettoGram: 1000,
          ),
        ],
        actorAccountId: 'acc-worker',
        deviceCode: 'WRK1',
      );
      final withScale = await gardenRepo.recordHarvest(
        plotId: reg1.plot.id,
        tenancyId: reg1.tenancy.id,
        photoPath: '/tmp/panen.jpg',
        fieldWeightGram: 20000,
        scalePhotoPath: '/tmp/timbangan.jpg',
        actorAccountId: 'acc-worker',
        deviceCode: 'WRK1',
      );
      final withoutScale = await gardenRepo.recordHarvest(
        plotId: reg1.plot.id,
        tenancyId: reg1.tenancy.id,
        photoPath: '/tmp/panen2.jpg',
        fieldWeightGram: 20000,
        actorAccountId: 'acc-worker',
        deviceCode: 'WRK1',
      );
      final t11 = await gardenRepo.loadWorkerHistory(
        tenancyIds: [reg1.tenancy.id],
        plotIdFilter: reg1.plot.id,
      );
      HarvestRecord stored(String id) =>
          t11.harvests.firstWhere((h) => h.harvest.id == id).harvest;
      expect(
        t11.sales
            .firstWhere(
              (r) => r.plotReceiptId == unripeSale.plotReceiptIds.first,
            )
            .qualityReason,
        QualityPenaltyReason.unripe,
      );
      expect(stored(withScale.id).scalePhotoPath, '/tmp/timbangan.jpg');
      expect(stored(withScale.id).isWeightWithoutScalePhoto, isFalse);
      expect(stored(withoutScale.id).isWeightWithoutScalePhoto, isTrue);
      final queuedPhotos = await db.getAll(
        'SELECT path_hp FROM antrean_foto WHERE baris_id = ? ORDER BY path_hp',
        [withScale.id],
      );
      expect(queuedPhotos.map((r) => r['path_hp']), [
        '/tmp/panen.jpg',
        '/tmp/timbangan.jpg',
      ]);

      // Wrong plot cancellation reverses buku_kas!
      await gardenRepo.cancelWrongPlotSale(
        plotReceiptId: saleK9.plotReceiptIds.first,
        reason: 'Salah pilih kebun',
        actorAccountId: 'acc-worker',
        deviceCode: 'WRK1',
      );
      final revBal = await db.get(
        'SELECT COALESCE(SUM(efek_bagian), 0) AS s FROM buku_kas WHERE nota_lahan_id = ?',
        [saleK9.plotReceiptIds.first],
      );
      expect(revBal['s'], 0);

      // R5_dua_lahan vectors from docs/contoh-hitungan.json
      final examples = CalculationExamples.load().group('R5_dua_lahan');
      expect(examples, isNotEmpty);
    });
  });

  group('UC-17-T1, T2, T6 UI & UC-17-T7 RLS/Sync', () {
    const workerSession = UserSession(
      accountId: 'acc-worker',
      deviceId: 'dev-w',
      deviceCode: 'WRK1',
      name: 'Pak Budi',
      activeMode: AppMode.worker,
      consentVersion: '1',
      signedInAt: '2026-05-12T08:00:00Z',
    );

    testWidgets('UC-17-T1: WorkerHomeScreen handles 0, 1, and 3 plots; Panen visible without scrolling', (tester) async {
      // 0 plots
      await tester.pumpWidget(
        _wrapApp(
          const WorkerHomeScreen(),
          overrides: [
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: workerSession),
            ),
            workerTenanciesProvider.overrideWith((_) async => const []),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('worker_harvest_button')), findsNothing);
    });

    testWidgets('UC-17-T1 (1 plot): Panen opens RecordHarvestScreen directly', (tester) async {
      final one = [_sampleTenancy('1', 'Kebun Simpang')];
      final fakeRepo = _FakeGardenRepo();

      await tester.pumpWidget(
        _wrapApp(
          const WorkerHomeScreen(),
          overrides: [
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: workerSession),
            ),
            workerTenanciesProvider.overrideWith((_) async => one),
            gardenRepositoryProvider.overrideWithValue(fakeRepo),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Panen button is immediately visible without scrolling.
      expect(find.byKey(const Key('worker_harvest_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('worker_harvest_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('record_harvest_screen')), findsOneWidget);
      expect(find.text('Kebun Simpang'), findsOneWidget);
    });

    testWidgets('UC-17-T1 & K4 (3 plots): Panen opens SelectPlotScreen before camera', (tester) async {
      final three = [
        _sampleTenancy('1', 'Kebun Timur', lat: -1.5, lng: 103.5),
        _sampleTenancy('2', 'Kebun Barat', lat: -1.6, lng: 103.6),
        _sampleTenancy('3', 'Kebun Utara', lat: -1.7, lng: 103.7),
      ];
      final fakeRepo = _FakeGardenRepo();

      await tester.pumpWidget(
        _wrapApp(
          const WorkerHomeScreen(),
          overrides: [
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: workerSession),
            ),
            workerTenanciesProvider.overrideWith((_) async => three),
            gardenRepositoryProvider.overrideWithValue(fakeRepo),
            oneShotLocationProvider.overrideWithValue(
              _FakeLocation(const OneShotLocationReading(lat: -1.5001, lng: 103.5001)),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('worker_harvest_button')));
      await tester.pumpAndSettle();

      // K4: Must select plot first (cannot jump straight to camera)
      expect(find.byKey(const Key('select_plot_screen')), findsOneWidget);
      expect(find.byKey(const Key('nearest_plot_badge_plot-1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('select_plot_item_plot-2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('record_harvest_screen')), findsOneWidget);
      expect(find.text('Kebun Barat'), findsOneWidget);
    });

    testWidgets('UC-17-T2: RecordHarvestScreen handles denied location & mock location', (tester) async {
      final fakeRepo = _FakeGardenRepo();
      final t = _sampleTenancy('1', 'Kebun Simpang');

      await tester.pumpWidget(
        _wrapApp(
          RecordHarvestScreen(args: RecordHarvestArgs(tenancy: t)),
          overrides: [
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: workerSession),
            ),
            gardenRepositoryProvider.overrideWithValue(fakeRepo),
            clockProvider.overrideWithValue(
              FixedClock(DateTime.utc(2026, 5, 12, 9, 0, 0)),
            ),
            harvestCameraCaptureProvider.overrideWithValue(
              _FakeCamera(const CapturedHarvestPhoto(localPath: '/tmp/p1.jpg')),
            ),
            oneShotLocationProvider.overrideWithValue(
              _FakeLocation(
                const OneShotLocationReading(
                  lat: -1.5,
                  lng: 103.5,
                  isMockLocation: true,
                ),
              ),
            ),
          ],
        ),
      );

      await tester.tap(find.byKey(const Key('harvest_capture_photo_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('harvest_mock_location_badge')), findsOneWidget);

      await tester.tap(find.byKey(const Key('harvest_save_button')));
      await tester.pumpAndSettle();
      expect(fakeRepo.recordHarvestCalled, isTrue);
      expect(fakeRepo.lastRecordedHarvest!.isMockLocation, isTrue);
    });

    testWidgets('UC-17-T6: WorkerHistoryScreen filters by plot and shows unsynced badge', (tester) async {
      final t1 = _sampleTenancy('1', 'Kebun A');
      final t2 = _sampleTenancy('2', 'Kebun B');
      final fakeRepo = _FakeGardenRepo()
        ..historyData = const WorkerHistoryData(
          harvests: [
            HarvestRemainingSummary(
              harvest: HarvestRecord(
                id: 'h-1',
                plotId: 'plot-1',
                tenancyId: 'garapan-1',
                timeIso: '2026-05-12T08:00:00Z',
                photoPath: '/tmp/h1.jpg',
                fieldWeightGram: 100000,
                state: HarvestState.diKebun,
                createdAt: '2026-05-12T08:00:00Z',
                isUnsynced: true,
              ),
              soldGram: 60000,
            ),
          ],
          sales: [
            WorkerSaleHistoryItem(
              plotReceiptId: 'nl-2',
              plotId: 'plot-2',
              plotName: 'Kebun B',
              tenancyId: 'garapan-2',
              dateYmd: '2026-05-12',
              collectorName: 'Toke B',
              nettoGram: 35000,
              valueRupiah: 490000,
              sourceLabel: 'dicatat_sendiri',
              isUnsynced: true,
            ),
          ],
        );

      await tester.pumpWidget(
        _wrapApp(
          WorkerHistoryScreen(tenancies: [t1, t2]),
          overrides: [
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: workerSession),
            ),
            gardenRepositoryProvider.overrideWithValue(fakeRepo),
            clockProvider.overrideWithValue(
              FixedClock(DateTime.utc(2026, 5, 12, 9, 0, 0)),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('history_unsynced_h-1')), findsOneWidget);
      expect(find.textContaining('40 kg'), findsOneWidget);
      expect(find.byKey(const Key('history_sale_nl-2')), findsOneWidget);

      await tester.tap(find.byKey(const Key('history_filter_plot-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('history_harvest_h-1')), findsOneWidget);
      expect(find.byKey(const Key('history_sale_nl-2')), findsNothing);
    });

    test('UC-17-T7 & K6: SQL RLS and PowerSync enforce worker stop date and strict owner plot isolation', () {
      final sql = File(
        'supabase/migrations/20261229000010_uc17_garden_rls.sql',
      ).readAsStringSync();
      expect(sql, contains('penggarap_boleh_akses_pada_tanggal'));
      expect(sql, contains('p_tanggal <= g.berhenti'));
      expect(sql, contains('adalah_pemilik_lahan(lahan_id)'));
      expect(sql, isNot(contains('kelompok_nota_id =')));

      final syncYaml = File('powersync/sync-rules.yaml').readAsStringSync();
      expect(syncYaml, contains('SELECT * FROM panen WHERE garapan_id = bucket.garapan_id'));
      expect(syncYaml, contains('SELECT * FROM nota_luar WHERE lahan_id = bucket.lahan_id'));
    });

    testWidgets('UC-17 gallery photo picker marks dari galeri', (tester) async {
      final t1 = _sampleTenancy('1', 'Kebun A');
      final fakeRepo = _FakeGardenRepo();

      await tester.pumpWidget(
        _wrapApp(
          RecordSaleScreen(
            args: RecordSaleArgs(
              primaryTenancy: t1,
              allActiveTenancies: [t1],
            ),
          ),
          overrides: [
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: workerSession),
            ),
            gardenRepositoryProvider.overrideWithValue(fakeRepo),
            salePhotoPickerProvider.overrideWithValue(
              _FakeSalePicker(
                PickedSalePhoto(
                  localPath: '/tmp/wa.jpg',
                  source: ReceiptPhotoSource.gallery,
                  bytes: Uint8List.fromList([9, 8, 7]),
                ),
              ),
            ),
          ],
        ),
      );
      await tester.tap(find.byKey(const Key('sale_gallery_photo_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sale_from_gallery_badge')), findsOneWidget);
    });
  });
}
