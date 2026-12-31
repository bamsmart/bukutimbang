import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _SeqId implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'id-${(++_n).toString().padLeft(4, '0')}';
}

void main() {
  late Directory dir;
  late PowerSyncDatabase db;
  late ExpenseRepository repo;
  late ExpenseControlsRepository controls;
  final plots = <({String plotId, String tenancyId})>[];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('uc22_split_');
    db = await openLocalDatabase(path: p.join(dir.path, 'a.sqlite'));
    final clock = FixedClock(DateTime.utc(2026, 7, 15, 3));
    final ids = _SeqId();
    final plotRepo = PlotRepository(db: db, idGenerator: ids, clock: clock);
    plots.clear();
    for (final (name, area) in [('Kebun A', 20000), ('Kebun B', 10000)]) {
      final reg = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pemilik',
        deviceCode: 'dev-o',
        plotName: name,
        commodity: PlotCommodity.oilPalm,
        areaM2: area,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Budi',
        ownerShareBp: 5000,
      );
      await db.execute(
        'UPDATE garapan SET penggarap_akun_id = ? WHERE id = ?',
        ['worker-1', reg.tenancy.id],
      );
      plots.add((plotId: reg.plot.id, tenancyId: reg.tenancy.id));
    }
    repo = ExpenseRepository(db: db, idGenerator: ids, clock: clock);
    controls = ExpenseControlsRepository(
      db: db,
      idGenerator: ids,
      clock: clock,
    );
  });

  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<List<PlotExpense>> split({
    required List<int> amounts,
    String actor = 'owner-1',
    ExpensePayer paidBy = ExpensePayer.owner,
    String? urgentReason,
  }) async {
    final saved = await repo.recordSplitExpense(
      shares: [
        for (final (i, amount) in amounts.indexed)
          ExpensePlotShare(
            plotId: plots[i].plotId,
            tenancyId: plots[i].tenancyId,
            amountRupiah: amount,
            ownerPortionBp: 5000,
          ),
      ],
      actorAccountId: actor,
      deviceCode: 'dev',
      category: 'Pupuk',
      paidBy: paidBy,
      payDateYmd: '2026-07-14',
      photoPath: '/nota.jpg',
      photoSha256: 'abc',
      quantityBought: 9,
      unit: 'karung',
      urgentReason: urgentReason,
    );
    return [for (final s in saved) s.expense];
  }

  test('satu nota untuk dua kebun tidak ditanyakan sebagai foto ganda', () async {
    final saved = await split(amounts: [600000, 300000]);
    expect(saved.map((e) => e.amountRupiah), [600000, 300000]);
    expect(saved.map((e) => e.quantityBought), [6, 3]);
    expect(saved.any((e) => e.hasDuplicatePhotoFlag), isFalse);
    final ledger = await db.getAll('SELECT jenis, jumlah FROM buku_kas');
    expect(ledger, hasLength(2));

    // The same receipt again is a question on both sides.
    final again = await split(amounts: [900000]);
    expect(again.single.hasDuplicatePhotoFlag, isTrue);
    final first = await repo.listExpensesForPlot(plots.first.plotId);
    expect(first.every((e) => e.hasDuplicatePhotoFlag), isTrue);
  });

  test('di atas batas perlu alasan, dan tidak ada yang tersimpan separuh', () async {
    await controls.setSpendingLimit(
      tenancyId: plots[1].tenancyId,
      actorAccountId: 'owner-1',
      limitRupiah: 300000,
    );
    await expectLater(
      split(
        amounts: [200000, 800000],
        actor: 'worker-1',
        paidBy: ExpensePayer.worker,
      ),
      throwsArgumentError,
    );
    expect(await db.getAll('SELECT id FROM biaya_kebun'), isEmpty);

    final saved = await split(
      amounts: [200000, 800000],
      actor: 'worker-1',
      paidBy: ExpensePayer.worker,
      urgentReason: 'Jembatan putus',
    );
    Future<PlotExpense> read(PlotExpense e) async =>
        (await repo.getExpenseById(e.id))!;
    expect((await read(saved.first)).questions, isEmpty);
    final urgent = await read(saved.last);
    expect(urgent.questions.single.type, 'biaya_tanpa_izin');
    expect(urgent.questions.single.explanation, 'Jembatan putus');
    expect(urgent.stage, ExpenseStage.waitingApproval);
  });

  test('izin belanja terbaca di daftar dan belum bisa disetujui', () async {
    final id = await controls.requestSpending(
      plotId: plots.first.plotId,
      tenancyId: plots.first.tenancyId,
      actorAccountId: 'worker-1',
      deviceCode: 'dev-w',
      category: 'Obat',
      estimateRupiah: 800000,
      ownerPortionBp: 10000,
      photoPath: '/keadaan.jpg',
    );
    Future<PlotExpense> read() async =>
        (await repo.listExpensesForPlot(plots.first.plotId)).single;
    expect((await read()).stage, ExpenseStage.askingPermission);
    expect((await read()).dateForList, '2026-07-15');
    await expectLater(
      repo.approveExpense(
        expenseId: id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      ),
      throwsStateError,
    );

    await controls.answerSpending(
      expenseId: id,
      actorAccountId: 'owner-1',
      deviceCode: 'dev-o',
    );
    expect((await read()).stage, ExpenseStage.permissionGranted);

    await controls.completeSpending(
      expenseId: id,
      actorAccountId: 'worker-1',
      deviceCode: 'dev-w',
      amountRupiah: 750000,
      payDateYmd: '2026-07-15',
      receiptPhotoPath: '/nota.jpg',
      quantity: 4,
      unit: 'liter',
    );
    expect((await read()).stage, ExpenseStage.waitingApproval);
    expect((await read()).canConfirmArrival, isTrue);

    final approved = await repo.approveExpense(
      expenseId: id,
      actorAccountId: 'owner-1',
      deviceCode: 'dev-o',
      overrideOwnerPortionBp: 5000,
    );
    expect(approved.ownerPortionRupiah, 375000);
    await repo.cancelApprovedExpense(
      expenseId: id,
      actorAccountId: 'owner-1',
      deviceCode: 'dev-o',
      reason: 'Salah kebun',
    );
    expect((await read()).stage, ExpenseStage.cancelled);
    expect(
      await repo.getReimbursementBalance(
        plotId: plots.first.plotId,
        tenancyId: plots.first.tenancyId,
      ),
      0,
    );
  });

  test('izin yang ditolak menampilkan alasannya', () async {
    final id = await controls.requestSpending(
      plotId: plots.first.plotId,
      tenancyId: plots.first.tenancyId,
      actorAccountId: 'worker-1',
      deviceCode: 'dev-w',
      category: 'Alat',
      estimateRupiah: 800000,
      ownerPortionBp: 10000,
      photoPath: '/keadaan.jpg',
    );
    await controls.answerSpending(
      expenseId: id,
      actorAccountId: 'owner-1',
      deviceCode: 'dev-o',
      denyReason: 'Tunggu bulan depan',
    );
    final e = (await repo.getExpenseById(id))!;
    expect(e.stage, ExpenseStage.permissionDenied);
    expect(e.permissionDeniedReason, 'Tunggu bulan depan');
  });
}
