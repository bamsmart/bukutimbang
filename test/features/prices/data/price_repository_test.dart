import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/prices/data/price_repository.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;
  late SequenceIdGenerator idGen;
  late PriceRepository repo;

  const businessId = 'biz-1';
  const actorId = 'acc-1';
  const deviceCode = 'K7QD';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_price_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'price.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
    idGen = SequenceIdGenerator();
    repo = PriceRepository(db: db, clock: clock, idGenerator: idGen);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('writes and reads price plans in SQLite and resolves K1 priority', () async {
    // Save all-locations price Rp14.000 for 7 days.
    await repo.savePricePlan(
      businessId: businessId,
      locationId: null,
      qualityId: 'qual-umum',
      validFrom: '2026-12-28',
      validUntil: '2027-01-03',
      pricePerKg: 14000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    clock.advance(const Duration(minutes: 5));

    // Save Rumah Yu Sri price Rp14.200 for today (1 day).
    await repo.savePricePlan(
      businessId: businessId,
      locationId: 'loc-yusri',
      qualityId: 'qual-umum',
      validFrom: '2026-12-28',
      validUntil: '2026-12-28',
      pricePerKg: 14200,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    // K1: Rumah Yu Sri gets Rp14.200 on 2026-12-28.
    final yusriToday = await repo.findEffectivePrice(
      businessId: businessId,
      dateYmd: '2026-12-28',
      locationId: 'loc-yusri',
      qualityId: 'qual-umum',
    );
    expect(yusriToday?.pricePerKg, 14200);
    expect(yusriToday?.locationId, 'loc-yusri');

    // Another location falls back to all-locations Rp14.000.
    final otherToday = await repo.findEffectivePrice(
      businessId: businessId,
      dateYmd: '2026-12-28',
      locationId: 'loc-gudang',
      qualityId: 'qual-umum',
    );
    expect(otherToday?.pricePerKg, 14000);
    expect(otherToday?.isAllLocations, isTrue);

    // On 2026-12-29, Rumah Yu Sri falls back to all-locations Rp14.000.
    final yusriTomorrow = await repo.findEffectivePrice(
      businessId: businessId,
      dateYmd: '2026-12-29',
      locationId: 'loc-yusri',
      qualityId: 'qual-umum',
    );
    expect(yusriTomorrow?.pricePerKg, 14000);

    // Outside range returns null.
    final outside = await repo.findEffectivePrice(
      businessId: businessId,
      dateYmd: '2027-01-04',
      locationId: 'loc-yusri',
      qualityId: 'qual-umum',
    );
    expect(outside, isNull);
  });

  test('overlapping plans: latest saved wins and findOverlaps detects collision', () async {
    final first = await repo.savePricePlan(
      businessId: businessId,
      locationId: null,
      qualityId: 'qual-umum',
      validFrom: '2026-12-01',
      validUntil: '2026-12-10',
      pricePerKg: 14000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final overlaps = await repo.findOverlaps(
      businessId: businessId,
      qualityId: 'qual-umum',
      locationId: null,
      validFrom: '2026-12-08',
      validUntil: '2026-12-15',
    );
    expect(overlaps.map((p) => p.id), [first.id]);

    clock.advance(const Duration(hours: 1));
    await repo.savePricePlan(
      businessId: businessId,
      locationId: null,
      qualityId: 'qual-umum',
      validFrom: '2026-12-08',
      validUntil: '2026-12-15',
      pricePerKg: 14800,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final effective = await repo.findEffectivePrice(
      businessId: businessId,
      dateYmd: '2026-12-09',
      locationId: 'loc-yusri',
      qualityId: 'qual-umum',
    );
    expect(effective?.pricePerKg, 14800);

    // Last price for quality reflects the most recently saved plan.
    final lastPrice = await repo.getLastPriceForQuality(
      businessId: businessId,
      qualityId: 'qual-umum',
    );
    expect(lastPrice?.pricePerKg, 14800);
  });

  test('K2: rejects 2..6 day ranges and non-positive prices without writing', () async {
    await expectLater(
      repo.savePricePlan(
        businessId: businessId,
        locationId: null,
        qualityId: 'qual-umum',
        validFrom: '2026-12-01',
        validUntil: '2026-12-05',
        pricePerKg: 14000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      ),
      throwsA(
        isA<InvalidPriceRangeException>().having(
          (e) => e.error,
          'error',
          PriceRangeError.shortRangeNotAllowed,
        ),
      ),
    );

    await expectLater(
      repo.savePricePlan(
        businessId: businessId,
        locationId: null,
        qualityId: 'qual-umum',
        validFrom: '2026-12-28',
        validUntil: '2026-12-28',
        pricePerKg: 0,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      ),
      throwsArgumentError,
    );

    final all = await repo.listPricePlans(businessId: businessId);
    expect(all, isEmpty);
  });

  test('saves multiple qualities in one transaction and filters by window', () async {
    final saved = await repo.savePricePlans(
      businessId: businessId,
      locationId: null,
      validFrom: '2026-12-28',
      validUntil: '2027-01-03',
      qualityPrices: const [
        QualityPriceInput(qualityId: 'qual-umum', pricePerKg: 14000),
        QualityPriceInput(qualityId: 'qual-super', pricePerKg: 15500),
      ],
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    expect(saved, hasLength(2));

    final inWindow = await repo.listPricePlans(
      businessId: businessId,
      windowStartYmd: '2027-01-01',
      windowEndYmd: '2027-01-31',
    );
    expect(inWindow, hasLength(2));

    final outOfWindow = await repo.listPricePlans(
      businessId: businessId,
      windowStartYmd: '2027-02-01',
      windowEndYmd: '2027-02-28',
    );
    expect(outOfWindow, isEmpty);
  });

  test('K3: updating price plan does not alter existing nota or timbangan values', () async {
    await repo.savePricePlan(
      businessId: businessId,
      locationId: null,
      qualityId: 'qual-umum',
      validFrom: '2026-12-28',
      validUntil: '2027-01-03',
      pricePerKg: 14000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    // Existing receipt + weighing row locked at Rp14.000/kg.
    await db.execute(
      '''
      INSERT INTO nota (
        id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, sesi_id, anggota_id,
        nomor, status, total_netto_gram, penyesuaian, total_nilai, nota_akar_id
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        'nota-1', clock.nowIsoUtc(), actorId, deviceCode, businessId, 'ses-1',
        'mem-1', 'K7QD-0001', 'terkunci', 50000, 0, 700000, 'nota-1',
      ],
    );
    await db.execute(
      '''
      INSERT INTO timbangan (
        id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nota_id, urutan,
        kualitas_id, bruto_gram, tara_gram, jumlah_karung, potongan_gram,
        netto_gram, harga_per_kg, nilai
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        'tb-1', clock.nowIsoUtc(), actorId, deviceCode, businessId, 'nota-1', 1,
        'qual-umum', 52400, 0, 0, 2400, 50000, 14000, 700000,
      ],
    );

    // Collector changes price to Rp15.000/kg mid-session.
    clock.advance(const Duration(minutes: 10));
    await repo.savePricePlan(
      businessId: businessId,
      locationId: null,
      qualityId: 'qual-umum',
      validFrom: '2026-12-28',
      validUntil: '2026-12-28',
      pricePerKg: 15000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    // New effective price is Rp15.000 for next receipts...
    final nextPrice = await repo.findEffectivePrice(
      businessId: businessId,
      dateYmd: '2026-12-28',
      locationId: 'loc-yusri',
      qualityId: 'qual-umum',
    );
    expect(nextPrice?.pricePerKg, 15000);

    // ...while old receipt and weighing remain untouched at Rp14.000 / Rp700.000.
    final oldNota = await db.get(
      'SELECT total_nilai FROM nota WHERE id = ?',
      ['nota-1'],
    );
    final oldTimbangan = await db.get(
      'SELECT harga_per_kg, nilai FROM timbangan WHERE id = ?',
      ['tb-1'],
    );
    expect(oldNota['total_nilai'], 700000);
    expect(oldTimbangan['harga_per_kg'], 14000);
    expect(oldTimbangan['nilai'], 700000);
  });
}
