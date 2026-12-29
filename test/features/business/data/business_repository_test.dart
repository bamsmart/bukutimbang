import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/data/collector_home_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;
  late SequenceIdGenerator idGen;
  late BusinessRepository repo;
  late CollectorHomeRepository homeRepo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_biz_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'biz.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
    idGen = SequenceIdGenerator();
    repo = BusinessRepository(db: db, clock: clock, idGenerator: idGen);
    homeRepo = CollectorHomeRepository(db);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('UC-04-T1 & K1: creates business, location, Umum quality, and owner role atomically offline', () async {
    // Failure mid-transaction rolls back ALL 4 inserts (all-or-nothing).
    await expectLater(
      repo.createBusinessWithDefaults(
        ownerAccountId: 'acc-1',
        deviceCode: 'K7QD',
        businessName: 'Timbangan Gagal',
        commodity: Commodity.rubber,
        firstLocationName: 'Gudang A',
        onBeforeCommitForTest: () async => throw StateError('disk full'),
      ),
      throwsStateError,
    );

    expect((await db.get('SELECT COUNT(*) AS c FROM bisnis'))['c'], 0);
    expect((await db.get('SELECT COUNT(*) AS c FROM tempat'))['c'], 0);
    expect((await db.get('SELECT COUNT(*) AS c FROM kualitas'))['c'], 0);
    expect((await db.get('SELECT COUNT(*) AS c FROM peran_pengguna'))['c'], 0);

    // Normal creation succeeds offline in one transaction.
    final business = await repo.createBusinessWithDefaults(
      ownerAccountId: 'acc-1',
      deviceCode: 'K7QD',
      businessName: 'Timbangan Karet',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );

    expect(business.name, 'Timbangan Karet');
    expect(business.commodity, Commodity.rubber);

    final locations = await repo.listLocations(business.id);
    expect(locations.single.name, 'Rumah Yu Sri');
    expect(locations.single.isActive, isTrue);

    final qualities = await repo.listQualities(business.id);
    expect(qualities.single.name, 'Umum');
    expect(qualities.single.isActive, isTrue);

    final roles = await db.getAll(
      'SELECT peran FROM peran_pengguna WHERE bisnis_id = ? AND akun_id = ?',
      [business.id, 'acc-1'],
    );
    expect(roles.single['peran'], 'pemilik_bisnis');
  });

  test('K2 & K3: used location/quality cannot be deleted; rename preserves receipts and logs history', () async {
    final business = await repo.createBusinessWithDefaults(
      ownerAccountId: 'acc-1',
      deviceCode: 'K7QD',
      businessName: 'Karet Makmur',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );
    final locUsed = (await repo.listLocations(business.id)).single;
    final qualUsed = (await repo.listQualities(business.id)).single;
    final locUnused = await repo.addLocation(
      businessId: business.id,
      name: 'Gudang Baru',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );

    // Insert a session, receipt, and weighing item referencing locUsed & qualUsed.
    await db.execute(
      '''
      INSERT INTO sesi_timbang (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, tempat_id, tanggal, status)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      ['ses-1', clock.nowIsoUtc(), 'acc-1', 'K7QD', business.id, locUsed.id, '2026-12-28', 'buka'],
    );
    await db.execute(
      '''
      INSERT INTO nota (
        id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, sesi_id, anggota_id,
        nomor, status, total_netto_gram, penyesuaian, total_nilai, nota_akar_id
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        'nota-1', clock.nowIsoUtc(), 'acc-1', 'K7QD', business.id, 'ses-1',
        'mem-1', 'K7QD-0001', 'terkunci', 50000, 0, 700000, 'nota-1',
      ],
    );
    await db.execute(
      '''
      INSERT INTO timbangan (
        id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nota_id, urutan,
        kualitas_id, bruto_gram, tara_gram, jumlah_karung, potongan_gram, netto_gram
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        'tb-1', clock.nowIsoUtc(), 'acc-1', 'K7QD', business.id, 'nota-1', 1,
        qualUsed.id, 52400, 0, 0, 2400, 50000,
      ],
    );

    // K2: Used location & quality reject deletion; unused location deletes cleanly.
    await expectLater(
      repo.deleteLocation(locUsed.id),
      throwsA(isA<EntityInUseException>()),
    );
    await expectLater(
      repo.deleteQuality(qualUsed.id),
      throwsA(isA<EntityInUseException>()),
    );
    await repo.deleteLocation(locUnused.id);

    await repo.deactivateLocation(
      locationId: locUsed.id,
      businessId: business.id,
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );
    final locationsAfter = await repo.listLocations(business.id);
    expect(locationsAfter.single.isActive, isFalse);
    expect(locationsAfter.single.isUsedInReceipts, isTrue);

    // K3: Renaming business keeps old receipt intact and writes riwayat_perubahan.
    await repo.renameBusiness(
      businessId: business.id,
      newName: 'Karet Jaya Abadi',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );
    final updatedBiz = await repo.getPrimaryBusiness('acc-1');
    expect(updatedBiz!.name, 'Karet Jaya Abadi');

    final oldReceipt = await db.get('SELECT nomor, total_nilai FROM nota WHERE id = ?', ['nota-1']);
    expect(oldReceipt['nomor'], 'K7QD-0001');
    expect(oldReceipt['total_nilai'], 700000);

    final history = await repo.listChangeHistory(business.id);
    final renameEntry = history.firstWhere((e) => e.table == 'bisnis' && e.column == 'nama');
    expect(renameEntry.oldValue, 'Karet Makmur');
    expect(renameEntry.newValue, 'Karet Jaya Abadi');

    // Commodity change rejected when receipts exist.
    await expectLater(
      repo.changeCommodity(
        businessId: business.id,
        newCommodity: Commodity.rubber,
        actorAccountId: 'acc-1',
        deviceCode: 'K7QD',
      ),
      throwsA(isA<CommodityLockedException>()),
    );
  });

  test('UC-04-T3: CollectorHomeRepository calculates today totals & unpaid from SQLite', () async {
    final business = await repo.createBusinessWithDefaults(
      ownerAccountId: 'acc-1',
      deviceCode: 'K7QD',
      businessName: 'Karet Makmur',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );
    final loc = (await repo.listLocations(business.id)).single;

    // Session today (2026-12-28) and yesterday (2026-12-27).
    await db.execute(
      '''
      INSERT INTO sesi_timbang (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, tempat_id, tanggal, status)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?), (?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        'ses-today', clock.nowIsoUtc(), 'acc-1', 'K7QD', business.id, loc.id, '2026-12-28', 'buka',
        'ses-yest', clock.nowIsoUtc(), 'acc-1', 'K7QD', business.id, loc.id, '2026-12-27', 'tutup',
      ],
    );

    // Two valid receipts today, one cancelled receipt today, one receipt yesterday.
    await db.execute(
      '''
      INSERT INTO nota (
        id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, sesi_id, anggota_id,
        nomor, status, total_netto_gram, penyesuaian, total_nilai, nota_akar_id
      ) VALUES
        (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?),
        (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?),
        (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?),
        (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        'n1', clock.nowIsoUtc(), 'acc-1', 'K7QD', business.id, 'ses-today', 'm1', 'K7QD-0001', 'terkunci', 50000, 0, 700000, 'n1',
        'n2', clock.nowIsoUtc(), 'acc-1', 'K7QD', business.id, 'ses-today', 'm2', 'K7QD-0002', 'terkunci', 30000, 0, 420000, 'n2',
        'n3', clock.nowIsoUtc(), 'acc-1', 'K7QD', business.id, 'ses-today', 'm3', 'K7QD-0003', 'dibatalkan', 99000, 0, 999000, 'n3',
        'n4', clock.nowIsoUtc(), 'acc-1', 'K7QD', business.id, 'ses-yest', 'm1', 'K7QD-0000', 'terkunci', 20000, 0, 280000, 'n4',
      ],
    );

    // Ledger: n1 fully paid, n2 unpaid (420000 remaining).
    const ledger = CashLedger();
    await ledger.writeEntry(
      db,
      id: 'bk-1',
      createdAt: clock.nowIsoUtc(),
      createdBy: 'acc-1',
      deviceCode: 'K7QD',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.harvestValue,
      amount: 700000,
      source: LedgerSource.nonCash,
      businessId: business.id,
      memberId: 'm1',
      rootReceiptId: 'n1',
    );
    await ledger.writeEntry(
      db,
      id: 'bk-2',
      createdAt: clock.nowIsoUtc(),
      createdBy: 'acc-1',
      deviceCode: 'K7QD',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.cashPayment,
      amount: 700000,
      source: LedgerSource.cash,
      businessId: business.id,
      memberId: 'm1',
      rootReceiptId: 'n1',
    );
    await ledger.writeEntry(
      db,
      id: 'bk-3',
      createdAt: clock.nowIsoUtc(),
      createdBy: 'acc-1',
      deviceCode: 'K7QD',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.harvestValue,
      amount: 420000,
      source: LedgerSource.nonCash,
      businessId: business.id,
      memberId: 'm2',
      rootReceiptId: 'n2',
    );

    final summary = await homeRepo.loadDailySummary(
      businessId: business.id,
      dateIsoYmd: '2026-12-28',
    );

    expect(summary.todayNettoGram, 80000);
    expect(summary.todayValueRupiah, 1120000);
    expect(summary.todayReceiptCount, 2);
    expect(summary.unpaidReceiptCount, 1);
    expect(summary.unpaidTotalRupiah, 420000);
  });
}
