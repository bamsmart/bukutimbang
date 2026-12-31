import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/remittances/data/owed_remittance_query.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

const _at = '2026-06-01T10:00:00Z';

void main() {
  late Directory dir;
  late PowerSyncDatabase db;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('bt_owed_');
    db = await openLocalDatabase(path: p.join(dir.path, 'test.db'));
    await db.execute(
      '''
      INSERT INTO lahan (id, dibuat_pada, dibuat_oleh, kode_hp, pemilik_akun_id,
        nama, komoditas, luas_m2, sudah_menghasilkan, batas_hari_kosong,
        batas_hari_setor, status)
      VALUES ('p1', ?, 'own', 'hp-1', 'own', 'Kebun Hulu', 'karet', 20000, 1,
        14, 3, 'aktif')
      ''',
      [_at],
    );
  });

  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<void> sale(String id, String date, int ownerShare) async {
    await db.execute(
      '''
      INSERT INTO nota_lahan (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id,
        garapan_id, tanggal, nama_pengepul, bruto_gram, potongan_gram,
        netto_gram, kg_perkiraan, harga_per_kg, penyesuaian, nilai,
        bagian_pemilik, bagian_penggarap, label_sumber, pihak_sama,
        dihubungkan_susulan)
      VALUES (?, ?, 'wrk', 'hp-1', 'p1', 't1', ?, 'Pak Jaya', 10000, 0, 10000,
        0, 14000, 0, ?, ?, ?, 'dicatat_sendiri', 0, 0)
      ''',
      [id, '${date}T10:00:00Z', date, ownerShare * 2, ownerShare, ownerShare],
    );
    await const CashLedger().writeEntry(
      db,
      id: 'bk-$id',
      createdAt: _at,
      createdBy: 'wrk',
      deviceCode: 'hp-1',
      book: LedgerBook.workerOwner,
      type: LedgerEntryType.ownerShare,
      amount: ownerShare,
      source: LedgerSource.nonCash,
      plotId: 'p1',
      tenancyId: 't1',
      plotReceiptId: id,
    );
  }

  Future<void> remit(
    String id,
    String status,
    int amount,
    Map<String, int> allocations,
  ) async {
    await db.execute(
      '''
      INSERT INTO setoran (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id,
        garapan_id, jumlah, untuk_pinjaman, status)
      VALUES (?, ?, 'wrk', 'hp-1', 'p1', 't1', ?, 0, ?)
      ''',
      [id, _at, amount, status],
    );
    for (final e in allocations.entries) {
      await db.execute(
        '''
        INSERT INTO setoran_nota (id, dibuat_pada, dibuat_oleh, kode_hp,
          setoran_id, nota_lahan_id, jumlah)
        VALUES (?, ?, 'wrk', 'hp-1', ?, ?, ?)
        ''',
        ['$id-${e.key}', _at, id, e.key, e.value],
      );
    }
  }

  Future<Map<String, int>> owed() async => {
    for (final o in await listOwedRemittances(db, ['t1']))
      o.plotReceiptId: o.remainingRupiah,
  };

  test('lists every unsent sale, oldest first, with plot details', () async {
    await sale('n2', '2026-06-05', 300000);
    await sale('n1', '2026-06-01', 200000);

    final rows = await listOwedRemittances(db, ['t1']);
    expect(rows.map((r) => r.plotReceiptId), ['n1', 'n2']);
    expect(rows.first.remainingRupiah, 200000);
    expect(rows.first.plotName, 'Kebun Hulu');
    expect(rows.first.remitLimitDays, 3);
    expect(rows.first.ownerName, isNull);
  });

  test('money already sent is not asked for again', () async {
    await sale('n1', '2026-06-01', 200000);
    await sale('n2', '2026-06-05', 300000);
    await remit('s1', 'dikirim', 200000, {'n1': 200000});
    await remit('s2', 'berselisih', 100000, {'n2': 100000});
    expect(await owed(), {'n2': 200000});
  });

  test('a cancelled transfer is owed again', () async {
    await sale('n1', '2026-06-01', 200000);
    await remit('s1', 'dibatalkan', 200000, {'n1': 200000});
    expect(await owed(), {'n1': 200000});
  });

  test('never exceeds the ledger balance, settling older sales first', () async {
    await sale('n1', '2026-06-01', 200000);
    await sale('n2', '2026-06-05', 300000);
    // Sent without naming a sale: covers n1 fully and part of n2.
    await remit('s1', 'dikirim', 250000, const {});
    expect(await owed(), {'n2': 250000});
  });

  test('cancelled and duplicate sales are left out', () async {
    await sale('n1', '2026-06-01', 200000);
    await sale('n2', '2026-06-02', 200000);
    await sale('n3', '2026-06-03', 100000);
    await db.execute(
      "UPDATE nota_lahan SET dibatalkan_pada = ? WHERE id = 'n1'",
      [_at],
    );
    await db.execute("UPDATE nota_lahan SET ganda_dari_id = 'n3' WHERE id = 'n2'");
    expect(await owed(), {'n3': 100000});
  });

  test('schedules without a first date do not break the to-do list', () async {
    await db.execute(
      '''
      INSERT INTO jadwal_kebun (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id,
        pekerjaan, aktif)
      VALUES ('j1', ?, 'own', 'hp-1', 'p1', 'Pupuk', 1)
      ''',
      [_at],
    );
    expect(await GardenRepository(
      db: db,
      clock: FixedClock(DateTime.utc(2026, 6, 2)),
      idGenerator: SequenceIdGenerator(),
    ).listUpcomingTasks(['p1']), isEmpty);
  });
}
