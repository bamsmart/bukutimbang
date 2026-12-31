import 'dart:convert';
import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _Clock implements Clock {
  DateTime now = DateTime.utc(2026, 7, 15, 3);
  @override
  DateTime nowUtc() => now;
  @override
  String nowIsoUtc() => now.toIso8601String();
}

class _SeqId implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'id-${(++_n).toString().padLeft(4, '0')}';
}

void main() {
  test('R18: semua contoh di docs/contoh-hitungan.json', () {
    final doc =
        jsonDecode(File('docs/contoh-hitungan.json').readAsStringSync())
            as Map<String, dynamic>;
    final cases = doc['R18_upah_kerja'] as List;
    expect(cases, isNotEmpty);
    for (final c in cases.cast<Map<String, dynamic>>()) {
      final m = c['masukan'] as Map<String, dynamic>;
      final h = c['hasil'] as Map<String, dynamic>;
      final result = evaluateWageR18(
        unit: WorkUnit.fromDbValue(m['satuan_kerja'] as String),
        workAmount: m['jumlah_kerja'] as int,
        unitPriceRupiah: m['harga_satuan'] as int,
        billedRupiah: m['jumlah'] as int,
        agreedRateRupiah: m['tarif_berlaku'] as int,
        plotAreaM2: m['luas_m2'] as int,
      );
      expect(result.calculatedRupiah, h['hitungan'], reason: '$m');
      expect(result.isFlagged, h['ditandai'], reason: '$m');
    }
  });

  test('tarif baru tidak mengubah upah sebelum tanggal berlakunya', () {
    WorkRate rate(String id, int price, String from) => WorkRate(
      id: id,
      plotId: 'p',
      workName: 'Piringan',
      unit: WorkUnit.area,
      unitPriceRupiah: price,
      effectiveFromYmd: from,
    );
    final rates = [
      rate('a', 350000, '2026-01-01'),
      rate('b', 400000, '2026-07-01'),
    ];
    String? idOn(String date) => effectiveWorkRate(
      rates: rates,
      workName: ' piringan',
      unit: WorkUnit.area,
      dateYmd: date,
    )?.id;
    expect(idOn('2025-12-31'), isNull);
    expect(idOn('2026-06-30'), 'a');
    expect(idOn('2026-07-01'), 'b');
  });

  test('alat diperiksa tiap enam bulan, tidak bila hilang', () {
    PlotTool tool(ToolCondition condition) => PlotTool(
      id: 't',
      plotId: 'p',
      tenancyId: 'g',
      name: 'Mesin semprot',
      condition: condition,
      createdAt: '2026-08-31T02:00:00.000Z',
    );
    final present = tool(ToolCondition.present);
    expect(present.isCheckDue(DateTime.utc(2027, 2, 27)), isFalse);
    expect(present.isCheckDue(DateTime.utc(2027, 2, 28)), isTrue);
    expect(tool(ToolCondition.lost).isCheckDue(DateTime.utc(2028)), isFalse);
  });

  group('Repositori', () {
    late Directory dir;
    late PowerSyncDatabase db;
    late _Clock clock;
    late ExpenseControlsRepository repo;
    late String plotId;
    late String tenancyId;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('uc22_controls_');
      db = await openLocalDatabase(path: p.join(dir.path, 'a.sqlite'));
      clock = _Clock();
      final ids = _SeqId();
      final reg = await PlotRepository(db: db, idGenerator: ids, clock: clock)
          .registerPlotWithTenancy(
            ownerAccountId: 'owner-1',
            ownerName: 'Pemilik',
            deviceCode: 'dev-o',
            plotName: 'Kebun A',
            commodity: PlotCommodity.oilPalm,
            areaM2: 20000,
            workerSetupMode: WorkerSetupMode.noPhone,
            workerName: 'Budi',
            ownerShareBp: 5000,
          );
      plotId = reg.plot.id;
      tenancyId = reg.tenancy.id;
      await db.execute(
        'UPDATE garapan SET penggarap_akun_id = ? WHERE id = ?',
        ['worker-1', tenancyId],
      );
      repo = ExpenseControlsRepository(db: db, idGenerator: ids, clock: clock);
    });

    tearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    Future<List<String>> checkTypes([String? expenseId]) async => [
      for (final r in await db.getAll(
        'SELECT jenis FROM pemeriksaan '
        '${expenseId == null ? '' : 'WHERE biaya_kebun_id = ?'} ORDER BY id',
        [?expenseId],
      ))
        r['jenis'] as String,
    ];

    Future<List<String>> notices(String accountId) async => [
      for (final r in await db.getAll(
        'SELECT jenis FROM pemberitahuan WHERE akun_id = ? ORDER BY id',
        [accountId],
      ))
        r['jenis'] as String,
    ];

    Future<Map<String, dynamic>> expense(String id) =>
        db.get('SELECT * FROM biaya_kebun WHERE id = ?', [id]);

    Future<({String expenseId, WageEvaluation evaluation, bool maybeDeducted})>
    wage({
      String actor = 'worker-1',
      String name = 'Piringan',
      WorkUnit unit = WorkUnit.area,
      int amount = 20000,
      int price = 350000,
      int billed = 700000,
      List<DailyWorkerInput> workers = const [],
      String? photo,
    }) => repo.recordWage(
      plotId: plotId,
      tenancyId: tenancyId,
      actorAccountId: actor,
      deviceCode: 'dev',
      workName: name,
      unit: unit,
      workAmount: amount,
      unitPriceRupiah: price,
      billedRupiah: billed,
      ownerPortionBp: 5000,
      paidBy: ExpensePayer.worker,
      payDateYmd: '2026-07-15',
      workDateYmd: '2026-07-14',
      workers: workers,
      photoPath: photo,
    );

    Future<String> request({String photo = '/hp/keadaan.jpg'}) =>
        repo.requestSpending(
          plotId: plotId,
          tenancyId: tenancyId,
          actorAccountId: 'worker-1',
          deviceCode: 'dev-w',
          category: 'Pupuk',
          estimateRupiah: 900000,
          ownerPortionBp: 5000,
          photoPath: photo,
          quantity: 10,
          unit: 'karung',
        );

    Future<void> complete(
      String id, {
      String? sha,
      String? urgentReason,
      String actor = 'worker-1',
    }) => repo.completeSpending(
      expenseId: id,
      actorAccountId: actor,
      deviceCode: 'dev-w',
      amountRupiah: 950000,
      payDateYmd: '2026-07-15',
      receiptPhotoPath: '/hp/nota-$id.jpg',
      receiptPhotoSha256: sha,
      urgentReason: urgentReason,
    );

    test(
      'K6 dan K7: upah wajar lolos, luas dan tarif berlebih ditanyakan',
      () async {
        await repo.saveWorkRate(
          plotId: plotId,
          actorAccountId: 'owner-1',
          deviceCode: 'dev-o',
          workName: 'Piringan',
          unit: WorkUnit.area,
          unitPriceRupiah: 350000,
          effectiveFromYmd: '2026-01-01',
        );
        expect(await checkTypes((await wage()).expenseId), isEmpty);
        final wide = await wage(amount: 30000, billed: 1050000);
        expect(await checkTypes(wide.expenseId), ['luas_kerja_lebih']);
        final costly = await wage(price: 400000, billed: 900000);
        expect(
          await checkTypes(costly.expenseId),
          unorderedEquals([
            'upah_di_atas_hitungan',
            'tarif_di_atas_kesepakatan',
          ]),
        );
      },
    );

    test('tarif hanya dibuat pemilik dan disetujui penggarap', () async {
      Future<WorkRate> save(String actor) => repo.saveWorkRate(
        plotId: plotId,
        actorAccountId: actor,
        deviceCode: 'd',
        workName: 'Panen',
        unit: WorkUnit.weight,
        unitPriceRupiah: 250,
        effectiveFromYmd: '2026-01-01',
      );
      await expectLater(
        save('worker-1'),
        throwsA(isA<OwnerOnlyExpenseException>()),
      );
      final rate = await save('owner-1');
      await expectLater(
        repo.approveWorkRateAsWorker(
          rateId: rate.id,
          actorAccountId: 'owner-1',
        ),
        throwsStateError,
      );
      await repo.approveWorkRateAsWorker(
        rateId: rate.id,
        actorAccountId: 'worker-1',
      );
      expect((await repo.listWorkRates(plotId)).single.isWorkerApproved, true);
    });

    test('K11: upah harian perlu semua nama, jumlah hari, dan foto', () async {
      const six = [
        DailyWorkerInput(name: 'Budi', workDays: 3),
        DailyWorkerInput(name: 'Sari', workDays: 3),
      ];
      Future<Object?> daily(List<DailyWorkerInput> workers, String? photo) =>
          wage(
            unit: WorkUnit.personDay,
            amount: 6,
            price: 120000,
            billed: 720000,
            workers: workers,
            photo: photo,
          );
      await expectLater(daily(six.sublist(1), '/f.jpg'), throwsArgumentError);
      await expectLater(daily(six, null), throwsArgumentError);
      expect(await db.getAll('SELECT id FROM biaya_kebun'), isEmpty);
      await daily(six, '/f.jpg');
      final id = (await db.get('SELECT id FROM biaya_kebun'))['id'] as String;
      expect(await repo.listDailyWorkers(id), hasLength(2));
    });

    test('K9: ongkos panen yang mungkin sudah dipotong ditanyakan', () async {
      Future<void> receipt(String id, String date) => db.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
          tanggal, penyesuaian
        ) VALUES (?, '2026-07-12T00:00:00Z', 'x', 'x', ?, ?, ?, -50000)
        ''',
        [id, plotId, tenancyId, date],
      );
      await receipt('n1', '2026-07-11');
      Future<bool> harvest() async => (await wage(
        name: 'Panen',
        unit: WorkUnit.weight,
        amount: 1250000,
        price: 250,
        billed: 312500,
      )).maybeDeducted;
      expect(await harvest(), isFalse);
      await receipt('n2', '2026-07-12');
      expect(await harvest(), isTrue);
      expect(await checkTypes(), ['biaya_sudah_dipotong']);
      expect((await wage()).maybeDeducted, isFalse);
    });

    test('upah yang dicatat pemilik langsung masuk buku kas', () async {
      await wage();
      expect(await db.getAll('SELECT id FROM buku_kas'), isEmpty);
      final own = await wage(actor: 'owner-1');
      final row = await db.get('SELECT catatan FROM buku_kas');
      expect(row['catatan'], contains('[biaya:${own.expenseId}]'));
    });

    test('K8: batas belanja kosong berarti tanpa izin', () async {
      expect(await repo.getSpendingLimit(tenancyId), isNull);
      await expectLater(
        repo.setSpendingLimit(
          tenancyId: tenancyId,
          actorAccountId: 'worker-1',
          limitRupiah: 1,
        ),
        throwsA(isA<OwnerOnlyExpenseException>()),
      );
      await repo.setSpendingLimit(
        tenancyId: tenancyId,
        actorAccountId: 'owner-1',
        limitRupiah: 500000,
      );
      final limit = await repo.getSpendingLimit(tenancyId);
      bool needs(int amount, int? limit) =>
          needsSpendingPermission(amountRupiah: amount, limitRupiah: limit);
      expect(needs(500000, limit), isFalse);
      expect(needs(500001, limit), isTrue);
      expect(needs(9000000, null), isFalse);
    });

    test('K8: izin diberikan, lalu nota dilengkapi tanpa pertanyaan', () async {
      await expectLater(request(photo: ' '), throwsArgumentError);
      final id = await request();
      expect((await expense(id))['tanggal_bayar'], isNull);
      await expectLater(
        repo.answerSpending(
          expenseId: id,
          actorAccountId: 'worker-1',
          deviceCode: 'd',
        ),
        throwsA(isA<OwnerOnlyExpenseException>()),
      );
      await repo.answerSpending(
        expenseId: id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );
      expect(await notices('worker-1'), ['izin_belanja_dijawab']);
      await expectLater(complete(id, actor: 'worker-2'), throwsStateError);
      await complete(id);
      final row = await expense(id);
      expect(row['jumlah'], 950000);
      expect(row['foto_path'], '/hp/nota-$id.jpg');
      expect(row['jumlah_beli'], 10);
      expect(row['disetujui_pada'], isNull);
      expect(await checkTypes(), isEmpty);
      expect(await notices('owner-1'), contains('biaya_menunggu'));
      final log = await db.get(
        "SELECT alasan FROM riwayat_perubahan WHERE kolom = 'jumlah'",
      );
      expect(log['alasan'], contains('/hp/keadaan.jpg'));
      await expectLater(complete(id), throwsStateError);
    });

    test('ditolak perlu alasan, belanja tanpa izin diberi tanda', () async {
      final id = await request();
      Future<void> deny(String reason) => repo.answerSpending(
        expenseId: id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        denyReason: reason,
      );
      await expectLater(deny(' '), throwsArgumentError);
      await deny('Tunggu bulan depan');
      await expectLater(deny('Lagi'), throwsStateError);
      await expectLater(complete(id), throwsArgumentError);
      await complete(id, urgentReason: 'Hama menyebar');
      final check = await db.get('SELECT * FROM pemeriksaan');
      expect(check['jenis'], 'biaya_tanpa_izin');
      expect(check['penjelasan'], 'Hama menyebar');
      expect(check['garapan_id'], tenancyId);
    });

    test('foto nota yang sama menandai semua biayanya', () async {
      final a = await request();
      final b = await request();
      for (final id in [a, b]) {
        await repo.answerSpending(
          expenseId: id,
          actorAccountId: 'owner-1',
          deviceCode: 'dev-o',
        );
        await complete(id, sha: 'sama');
      }
      expect(await checkTypes(a), ['biaya_foto_ganda']);
      expect(await checkTypes(b), ['biaya_foto_ganda']);
    });

    test('K10: 10 karung dibeli, 8 datang', () async {
      final id = await request();
      Future<void> arrive([double? quantity]) => repo.confirmGoodsArrived(
        expenseId: id,
        actorAccountId: 'worker-1',
        deviceCode: 'dev-w',
        photoPath: '/hp/datang.jpg',
        arrivedQuantity: quantity,
      );
      await expectLater(arrive(8), throwsStateError);
      await complete(id, urgentReason: 'Mendesak');
      await arrive(8);
      final row = await expense(id);
      expect(row['jumlah_beli'], 8);
      expect(row['foto_terima_path'], '/hp/datang.jpg');
      expect(await checkTypes(id), contains('barang_tidak_sesuai'));
      expect(await notices('owner-1'), contains('barang_tidak_sesuai'));
      await expectLater(arrive(10), throwsStateError);
    });

    test('daftar alat: rusak, diganti, dan hilang', () async {
      Future<String> add({String actor = 'owner-1', String? replaces}) =>
          repo.addTool(
            plotId: plotId,
            tenancyId: tenancyId,
            actorAccountId: actor,
            deviceCode: 'd',
            name: 'Egrek',
            photoPath: '/hp/egrek.jpg',
            replacesId: replaces,
          );
      Future<void> check(String id, ToolCondition condition, String? photo) =>
          repo.checkTool(
            toolId: id,
            actorAccountId: 'worker-1',
            deviceCode: 'dev-w',
            condition: condition,
            photoPath: photo,
          );
      await expectLater(
        add(actor: 'worker-1'),
        throwsA(isA<OwnerOnlyExpenseException>()),
      );
      final old = await add();
      await expectLater(add(replaces: old), throwsStateError);
      await expectLater(
        check(old, ToolCondition.broken, null),
        throwsArgumentError,
      );
      await check(old, ToolCondition.present, '/hp/cek.jpg');
      expect(await notices('owner-1'), isEmpty);
      await check(old, ToolCondition.broken, '/hp/rusak.jpg');
      expect(await notices('owner-1'), ['keadaan_alat']);
      final fresh = await add(replaces: old);
      await check(fresh, ToolCondition.lost, null);
      final tools = await repo.listTools(tenancyId);
      expect(tools.map((t) => t.condition), [
        ToolCondition.broken,
        ToolCondition.lost,
      ]);
      expect(tools.last.replacesId, old);
      expect(tools.last.photoPath, '/hp/egrek.jpg');
    });
  });
}
