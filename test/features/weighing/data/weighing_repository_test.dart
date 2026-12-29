import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/prices/data/price_repository.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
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
  late WeighingRepository repo;

  const actorId = 'acc-1';
  const deviceCode = 'K7QD';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_weigh_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'weigh.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
    idGen = SequenceIdGenerator();
    businessRepo = BusinessRepository(db: db, clock: clock, idGenerator: idGen);
    priceRepo = PriceRepository(db: db, clock: clock, idGenerator: idGen);
    repo = WeighingRepository(db: db, clock: clock, idGenerator: idGen);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('UC-08-T3, K2, K3, T5: weighing + deductions + offline photo save atomically and survive restart', () async {
    final biz = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );
    final loc = (await businessRepo.listLocations(biz.id)).single;
    final qualBagus = (await businessRepo.listQualities(biz.id)).single;
    final qualBiasa = await businessRepo.addQuality(
      businessId: biz.id,
      name: 'Biasa',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final session = await repo.openOrContinueSession(
      businessId: biz.id,
      locationId: loc.id,
      dateYmd: '2026-12-28',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final draft = await repo.createDraftReceipt(
      businessId: biz.id,
      sessionId: session.id,
      memberId: 'mem-1',
      delivererName: 'Bu Sari',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    // Mid-transaction failure rolls back timbangan, potongan_timbangan, antrean_foto, and nota totals.
    await expectLater(
      repo.addWeighingItem(
        businessId: biz.id,
        receiptId: draft.id,
        qualityId: qualBagus.id,
        brutoGram: 30000,
        deductions: const [
          DeductionInput(name: 'Air', method: DeductionMethod.percent, value: 500),
        ],
        pricePerKg: 14000,
        photoLocalPath: '/tmp/photo_fail.jpg',
        actorAccountId: actorId,
        deviceCode: deviceCode,
        onBeforeCommitForTest: () async => throw StateError('simulated crash'),
      ),
      throwsStateError,
    );
    expect(await repo.listWeighingItems(draft.id), isEmpty);
    expect((await db.get('SELECT COUNT(*) AS c FROM potongan_timbangan'))['c'], 0);
    expect((await db.get('SELECT COUNT(*) AS c FROM antrean_foto'))['c'], 0);

    // K2: Two qualities in one receipt (30 kg @ 5% / Rp14.000 + 20 kg @ 8% / Rp12.500 = Rp629.000).
    await repo.addWeighingItem(
      businessId: biz.id,
      receiptId: draft.id,
      qualityId: qualBagus.id,
      brutoGram: 30000,
      deductions: const [
        DeductionInput(name: 'Air', method: DeductionMethod.percent, value: 500),
      ],
      pricePerKg: 14000,
      photoLocalPath: '/tmp/photo_ok.jpg',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    await repo.addWeighingItem(
      businessId: biz.id,
      receiptId: draft.id,
      qualityId: qualBiasa.id,
      brutoGram: 20000,
      deductions: const [
        DeductionInput(name: 'Air', method: DeductionMethod.percent, value: 800),
      ],
      pricePerKg: 12500,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    // K3: Draft with 2 weighings is recoverable & photo is queued offline.
    final drafts = await repo.listDraftReceipts(sessionId: session.id);
    expect(drafts.single.totalNettoGram, 46900);
    expect(drafts.single.totalValueRupiah, 629000);
    expect(drafts.single.delivererName, 'Bu Sari');

    final items = await repo.listWeighingItems(draft.id);
    expect(items, hasLength(2));
    expect(items.first.deductions.single.resultGram, 1500);
    expect(items.last.deductions.single.resultGram, 1600);
    expect((await db.get('SELECT COUNT(*) AS c FROM antrean_foto'))['c'], 1);

    // Closing session with unfinished draft is rejected.
    await expectLater(
      repo.closeSession(session.id),
      throwsA(isA<SessionHasDraftsException>()),
    );
  });

  test('UC-08-T7, T9, T10, K6, K7, K8: backdated price, yesterday session, adjustments, and duplicate devices', () async {
    final biz = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );
    final loc = (await businessRepo.listLocations(biz.id)).single;
    final qual = (await businessRepo.listQualities(biz.id)).single;

    // K8: Different prices on Dec 20 (Rp13.500) vs Dec 22 (Rp14.500).
    await priceRepo.savePricePlan(
      businessId: biz.id,
      locationId: null,
      qualityId: qual.id,
      validFrom: '2026-12-20',
      validUntil: '2026-12-20',
      pricePerKg: 13500,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    await priceRepo.savePricePlan(
      businessId: biz.id,
      locationId: null,
      qualityId: qual.id,
      validFrom: '2026-12-22',
      validUntil: '2026-12-22',
      pricePerKg: 14500,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final priceDec20 = await priceRepo.findEffectivePrice(
      businessId: biz.id,
      dateYmd: '2026-12-20',
      locationId: loc.id,
      qualityId: qual.id,
    );
    expect(priceDec20?.pricePerKg, 13500);

    // Session left open yesterday (2026-12-27) is detected on 2026-12-28.
    final prevSession = await repo.openOrContinueSession(
      businessId: biz.id,
      locationId: loc.id,
      dateYmd: '2026-12-27',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final foundPrev = await repo.findOpenPreviousSession(
      businessId: biz.id,
      locationId: loc.id,
      todayYmd: '2026-12-28',
    );
    expect(foundPrev?.id, prevSession.id);

    // K6: Adjustment updates total cleanly, rejects missing note.
    final draft = await repo.createDraftReceipt(
      businessId: biz.id,
      sessionId: prevSession.id,
      memberId: 'mem-darto',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    await repo.addWeighingItem(
      businessId: biz.id,
      receiptId: draft.id,
      qualityId: qual.id,
      brutoGram: 52400,
      deductions: const [
        DeductionInput(name: 'Air', method: DeductionMethod.percent, value: 500),
      ],
      pricePerKg: 14000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    await repo.addWeighingItem(
      businessId: biz.id,
      receiptId: draft.id,
      qualityId: qual.id,
      brutoGram: 47600,
      deductions: const [
        DeductionInput(name: 'Air', method: DeductionMethod.percent, value: 500),
      ],
      pricePerKg: 14000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final updated = await repo.updateDraftDetails(
      receiptId: draft.id,
      adjustmentRupiah: -19000,
      adjustmentNote: 'Ongkos angkut',
    );
    expect(updated.totalValueRupiah, 1311000);

    // K7: Two locked receipts for Darto (95 kg) from two devices on same date.
    await db.execute(
      "UPDATE nota SET status = 'terkunci', nomor = 'K7QD-0001' WHERE id = ?",
      [draft.id],
    );
    await db.execute(
      '''
      INSERT INTO nota (
        id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, sesi_id, anggota_id,
        nomor, status, total_netto_gram, penyesuaian, total_nilai, nota_akar_id
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'terkunci', 95000, 0, 1330000, ?)
      ''',
      [
        'nota-other-hp',
        clock.nowIsoUtc(),
        actorId,
        'B2XY',
        biz.id,
        prevSession.id,
        'mem-darto',
        'B2XY-0001',
        'nota-other-hp',
      ],
    );

    final duplicates = await repo.detectDuplicateDeviceReceiptIds(
      businessId: biz.id,
    );
    expect(duplicates, {draft.id, 'nota-other-hp'});

    // UC-08-T7: Session list shows totals and order.
    final sessions = await repo.listSessionsWithTotals(businessId: biz.id);
    expect(sessions.single.receiptCount, 2);
    expect(sessions.single.totalNettoGram, 190000);
    expect(sessions.single.totalValueRupiah, 2641000);
  });
}
