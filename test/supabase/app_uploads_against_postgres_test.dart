@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/notifications/local_reminder_scheduler.dart';
import 'package:bukutimbang/core/sync/supabase_sync_transport.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/data/account_repository.dart';
import 'package:bukutimbang/features/account/data/auth_client.dart';
import 'package:bukutimbang/features/account/data/local_session_store.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/calendar/data/calendar_repository.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/debts/data/collector_kasbon_repository.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/deductions/data/deduction_repository.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:bukutimbang/features/factory_sales/data/factory_sales_repository.dart';
import 'package:bukutimbang/features/factory_sales/domain/profit_calculator.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/kasbon/data/kasbon_repository.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/monitoring/data/monitoring_repository.dart';
import 'package:bukutimbang/features/monitoring/domain/yield_monitoring.dart';
import 'package:bukutimbang/features/notifications/data/notification_repository.dart';
import 'package:bukutimbang/features/notifications/domain/idle_schedule.dart';
import 'package:bukutimbang/features/oversight/data/oversight_repository.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/plot_points/data/plot_point_repository.dart';
import 'package:bukutimbang/features/plot_points/domain/plot_point_models.dart';
import 'package:bukutimbang/features/plots/data/plot_receipt_repository.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_lifecycle.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/points/data/points_repository.dart';
import 'package:bukutimbang/features/points/domain/points_calculator.dart';
import 'package:bukutimbang/features/prices/data/price_repository.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/features/remittances/data/remittance_repository.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:bukutimbang/features/settlement/data/settlement_repository.dart';
import 'package:bukutimbang/features/staff/data/staff_repository.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

/// Replays the exact rows the app uploads against real Postgres with every
/// migration applied, acting as the real caller of each step.
///
/// Static text checks on the SQL cannot catch a policy that rejects the app's
/// own uploads, a wrong column type, or an UPDATE that silently hits 0 rows.
class _Phone {
  final String accountId;
  final String code;
  const _Phone(this.accountId, this.code);
}

class _SteppingClock implements Clock {
  DateTime now;
  _SteppingClock(this.now);
  @override
  DateTime nowUtc() => now = now.add(const Duration(seconds: 1));
  @override
  String nowIsoUtc() => nowUtc().toIso8601String();
}

class _GoogleStub implements AuthClient {
  final AuthSignInSuccess user;
  const _GoogleStub(this.user);
  @override
  Future<AuthSignInResult> signInWithGoogle() async => user;
  @override
  Future<BackupLinkResult> linkBackupGoogleAccount() async =>
      throw UnimplementedError();
  @override
  Future<void> signOut() async {}
  @override
  AuthSignInSuccess? currentAuthenticatedUser() => null;
  @override
  Stream<AuthSignInSuccess> get authStateSignIns => const Stream.empty();
}

String _lit(String s) => "'${s.replaceAll("'", "''")}'";

String? _findPostgresBin() {
  final fromEnv = Platform.environment['PG_BIN'];
  if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;
  final root = Directory('/usr/lib/postgresql');
  if (root.existsSync()) {
    for (final d in root.listSync()) {
      if (File('${d.path}/bin/initdb').existsSync()) return '${d.path}/bin';
    }
  }
  final which = Process.runSync('sh', ['-c', 'command -v initdb']);
  final found = (which.stdout as String).trim();
  return found.isEmpty ? null : p.dirname(found);
}

void main() {
  final pgBin = Platform.isWindows ? null : _findPostgresBin();
  late Directory dir;
  late PowerSyncDatabase db;
  late _SteppingClock clock;
  final sql = StringBuffer();
  const ids = UuidIdGenerator();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('bt_kiriman_');
    db = await openLocalDatabase(path: p.join(dir.path, 'app.db'));
    clock = _SteppingClock(
      DateTime.now().toUtc().subtract(const Duration(hours: 2)),
    );
    sql.clear();
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  /// Runs [body] as [phone], then records everything it queued for upload.
  Future<T> step<T>(
    _Phone phone,
    String name,
    Future<T> Function() body,
  ) async {
    final T result;
    try {
      result = await body();
    } catch (e) {
      fail('Step "$name" failed locally: $e');
    }
    sql.writeln("SELECT uji.sebagai('${phone.accountId}', '${phone.code}');");
    for (;;) {
      final tx = await db.getNextCrudTransaction();
      if (tx == null) break;
      for (final e in tx.crud) {
        final label = _lit('$name: ${e.op.name} ${e.table}');
        switch (e.op) {
          case UpdateType.put:
            final row = _lit(jsonEncode({'id': e.id, ...?e.opData}));
            sql.writeln(
              "SELECT uji.boleh(uji.sql_kirim('${e.table}', $row), $label);",
            );
          case UpdateType.patch:
            final data = e.opData ?? const <String, dynamic>{};
            if (data.isEmpty) continue;
            final cols = data.keys.join(', ');
            final stmt =
                'UPDATE public.${e.table} SET ($cols) = '
                '(SELECT $cols FROM jsonb_populate_record('
                'NULL::public.${e.table}, ${_lit(jsonEncode(data))}::jsonb)) '
                "WHERE id = '${e.id}'";
            sql.writeln('SELECT uji.boleh(${_lit(stmt)}, $label);');
          case UpdateType.delete:
            sql.writeln(
              'SELECT uji.boleh('
              "${_lit("DELETE FROM public.${e.table} WHERE id = '${e.id}'")}, "
              '$label);',
            );
        }
      }
      await tx.complete();
    }
    return result;
  }

  /// Work done by an Edge Function with the service role.
  Future<void> onServer(String statement) async {
    await db.execute(statement);
    for (;;) {
      final tx = await db.getNextCrudTransaction();
      if (tx == null) break;
      await tx.complete();
    }
    sql
      ..writeln('SELECT uji.server();')
      ..writeln('$statement;');
  }

  Future<_Phone> signIn(String accountId, String name, String phoneName) async {
    late _Phone phone;
    final storeDir = await Directory(p.join(dir.path, phoneName)).create();
    final repo = AccountRepository(
      db: db,
      authClient: _GoogleStub(
        AuthSignInSuccess(
          accountId: accountId,
          name: name,
          email: '$name@contoh.id',
        ),
      ),
      sessionStore: FileSessionStore(
        resolveDirectory: () async => storeDir.path,
      ),
      clock: clock,
      idGenerator: ids,
    );
    phone = _Phone(accountId, await repo.getOrCreateDeviceCode());
    await step(phone, 'masuk $phoneName', repo.signInWithGoogle);
    return phone;
  }

  Future<void> replay() async {
    final file = File(p.join(dir.path, 'uji_kiriman_aplikasi.sql'));
    await file.writeAsString(sql.toString());
    if (Platform.environment['BT_SIMPAN_SQL'] case final String copy) {
      await file.copy(copy);
    }
    final run = await Process.run(
      'supabase/tests/jalankan.sh',
      [file.path],
      environment: {'PG_BIN': pgBin!},
    );
    expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
  }

  test('SQL harness uses the same append-only tables as the app', () {
    final helper = File('supabase/tests/alat_uji.sql').readAsStringSync();
    final body = RegExp(
      r'uji\.hanya_tambah\(\).*?ARRAY\[(.*?)\]',
      dotAll: true,
    ).firstMatch(helper)!.group(1)!;
    expect(
      RegExp("'([a-z_]+)'").allMatches(body).map((m) => m.group(1)).toSet(),
      appendOnlySyncedTables,
    );
  });

  test('every collector upload is accepted by Postgres', () async {
    final boss = await signIn(ids.nextId(), 'Hendra', 'hp-toke-1');
    await signIn(boss.accountId, 'Hendra', 'hp-toke-2');

    final businesses = BusinessRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
    );
    final members = MemberRepository(db: db, clock: clock, idGenerator: ids);
    final prices = PriceRepository(db: db, clock: clock, idGenerator: ids);
    final deductions = DeductionRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
    );
    final weighing = WeighingRepository(db: db, clock: clock, idGenerator: ids);
    final receipts = ReceiptRepository(db: db, clock: clock, idGenerator: ids);
    final debts = DebtRepository(db: db, clock: clock, idGenerator: ids);
    final payments = PaymentRepository(db: db, clock: clock, idGenerator: ids);
    final staff = StaffRepository(db: db, clock: clock, idGenerator: ids);
    final factory = FactorySalesRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
    );
    final kasbon = CollectorKasbonRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
      kasbonRepository: KasbonRepository(
        db: db,
        clock: clock,
        idGenerator: ids,
      ),
    );
    final today = clock.nowIsoUtc().substring(0, 10);

    await step(
      boss,
      'buat bisnis',
      () => businesses.createBusinessWithDefaults(
        ownerAccountId: boss.accountId,
        deviceCode: boss.code,
        businessName: 'Karet Jaya',
        commodity: Commodity.rubber,
        firstLocationName: 'Gudang',
      ),
    );
    final business = (await businesses.getPrimaryBusiness(boss.accountId))!;
    final bid = business.id;
    final location = (await businesses.listLocations(bid)).first.id;
    final quality = (await businesses.listQualities(bid)).first.id;

    await step(
      boss,
      'ubah nama bisnis',
      () => businesses.renameBusiness(
        businessId: bid,
        newName: 'Karet Makmur',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    final unusedPlace = await step(
      boss,
      'tambah tempat',
      () => businesses.addLocation(
        businessId: bid,
        name: 'Salah',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'hapus tempat',
      () => businesses.deleteLocation(unusedPlace.id),
    );

    final member = (await step(
      boss,
      'tambah anggota',
      () => members.createMember(
        businessId: bid,
        name: 'Budi',
        whatsappNumber: '081234567890',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    )).id;
    await step(
      boss,
      'undang anggota',
      () => members.createMemberInvitation(
        memberId: member,
        businessId: bid,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'atur harga',
      () => prices.savePricePlans(
        businessId: bid,
        locationId: null,
        validFrom: today,
        validUntil: today,
        qualityPrices: [
          QualityPriceInput(qualityId: quality, pricePerKg: 14000),
        ],
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'atur potongan',
      () => deductions.saveRule(
        businessId: bid,
        name: 'Air',
        method: DeductionMethod.percent,
        value: 500,
        validFrom: today,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );

    final session = await step(
      boss,
      'buka sesi',
      () => weighing.openOrContinueSession(
        businessId: bid,
        locationId: location,
        dateYmd: today,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );

    Future<String> weigh(_Phone by, String name, {int? price = 14000}) async {
      final draft = await step(
        by,
        '$name: draf',
        () => weighing.createDraftReceipt(
          businessId: bid,
          sessionId: session.id,
          memberId: member,
          actorAccountId: by.accountId,
          deviceCode: by.code,
        ),
      );
      await step(
        by,
        '$name: timbang',
        () => weighing.addWeighingItem(
          businessId: bid,
          receiptId: draft.id,
          qualityId: quality,
          brutoGram: 100000,
          deductions: const [
            DeductionInput(
              name: 'Air',
              method: DeductionMethod.percent,
              value: 500,
            ),
          ],
          pricePerKg: price,
          actorAccountId: by.accountId,
          deviceCode: by.code,
        ),
      );
      return draft.id;
    }

    Future<String> lock(_Phone by, String name) async {
      final id = await weigh(by, name);
      await step(
        by,
        '$name: kunci',
        () => receipts.lockReceipt(
          receiptId: id,
          actorAccountId: by.accountId,
          deviceCode: by.code,
        ),
      );
      return id;
    }

    final r1 = await lock(boss, 'nota 1');
    await step(
      boss,
      'bagikan nota',
      () => receipts.createShareLink(
        businessId: bid,
        receiptId: r1,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'tanggapan nota',
      () => receipts.recordFeedback(
        businessId: bid,
        receiptId: r1,
        type: ReceiptFeedbackType.disputed,
        message: 'Beratnya beda',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'catat utang',
      () => debts.recordNewDebt(
        businessId: bid,
        memberId: member,
        amountRupiah: 500000,
        localPhotoPath: '/tmp/surat.jpg',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'cicilan',
      () => debts.recordInstallment(
        businessId: bid,
        memberId: member,
        paymentAmountRupiah: 100000,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'bayar nota',
      () => payments.payReceipt(
        receiptId: r1,
        debtDeductionRupiah: 100000,
        cashOrTransferRupiah: 500000,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );

    final pending = await weigh(boss, 'nota tanpa harga', price: null);
    await step(
      boss,
      'kunci tanpa harga',
      () => receipts.lockReceiptWithoutPrice(
        receiptId: pending,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'isi harga menyusul',
      () => receipts.fillPendingPrices(
        businessId: bid,
        receiptIds: [pending],
        pricePerKgByQualityId: {quality: 13500},
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );

    final correction = await step(
      boss,
      'draf koreksi',
      () => receipts.createCorrectionDraft(
        oldReceiptId: r1,
        reason: 'Salah timbang',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'kunci koreksi',
      () => receipts.lockCorrectionReceipt(
        draftReceiptId: correction.id,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    final r2 = await lock(boss, 'nota 2');
    await step(
      boss,
      'koreksi banyak nota',
      () => receipts.correctMultipleReceipts(
        businessId: bid,
        receiptIds: [r2],
        reason: 'Harga salah',
        newPricePerKg: 14500,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    final wrongMember = await lock(boss, 'nota salah berat');
    final wrongItem = (await db.get(
      'SELECT id FROM timbangan WHERE nota_id = ?',
      [wrongMember],
    ))['id'] as String;
    await step(
      boss,
      'koreksi berat dan harga',
      () => receipts.correctReceipt(
        receiptId: wrongMember,
        reason: 'Salah ketik berat',
        newBrutoGramByItemId: {wrongItem: 41000},
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    final r3 = await lock(boss, 'nota 3');
    await step(
      boss,
      'batalkan nota',
      () => receipts.cancelReceiptOnly(
        receiptId: r3,
        reason: 'Salah orang',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    final r4 = await weigh(boss, 'nota 4');
    await step(boss, 'hapus draf', () => weighing.deleteDraftReceipt(r4));

    // Weighing staff on their own phone.
    final helper = await signIn(ids.nextId(), 'Sari', 'hp-petugas');
    await step(
      boss,
      'tambah petugas',
      () => staff.addActiveStaff(
        businessId: bid,
        staffAccountId: helper.accountId,
        staffName: 'Sari',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await lock(helper, 'nota petugas');
    await step(
      boss,
      'tera timbangan',
      () => staff.saveScaleCalibration(
        businessId: bid,
        calibratedOnYmd: today,
        validUntilYmd: '2030-01-01',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );

    // Member requests a kasbon from their own phone.
    final memberPhone = await signIn(ids.nextId(), 'Budi', 'hp-anggota');
    await onServer(
      "UPDATE anggota SET akun_id = '${memberPhone.accountId}', "
      "status_undangan = 'diterima' WHERE id = '$member'",
    );
    final ask = await step(
      memberPhone,
      'anggota ajukan kasbon',
      () => kasbon.submitMemberKasbonRequest(
        businessId: bid,
        memberId: member,
        amountRupiah: 200000,
        purpose: 'Sekolah',
        actorAccountId: memberPhone.accountId,
        deviceCode: memberPhone.code,
      ),
    );
    await step(
      boss,
      'setujui kasbon',
      () => kasbon.answerCollectorKasbon(
        kasbonId: ask.id,
        approve: true,
        approvedAmountRupiah: 200000,
        actorAccountId: boss.accountId,
      ),
    );
    await step(
      boss,
      'serahkan kasbon',
      () => kasbon.markHandedOver(
        kasbonId: ask.id,
        agreementPhotoPath: '/tmp/kasbon.jpg',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    // `terima_kasbon` dijalankan Edge Function `halaman-anggota`, bukan aplikasi.

    await step(boss, 'tutup sesi', () => weighing.closeSession(session.id));
    await step(
      boss,
      'jual ke pabrik',
      () => factory.recordSale(
        businessId: bid,
        factoryName: 'Pabrik A',
        dateYmd: today,
        factoryAcceptedGram: 90000,
        salePricePerKg: 16000,
        sessionPicks: [
          SessionSalePick(sessionId: session.id, gramToSell: 90000),
        ],
        expenses: const [
          NewBusinessExpenseInput(type: 'angkut', amountRupiah: 50000),
        ],
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'cabut petugas',
      () => staff.revokeStaff(
        businessId: bid,
        staffAccountId: helper.accountId,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await replay();
  }, skip: pgBin == null ? 'Postgres tidak terpasang' : false);

  test('every garden upload is accepted by Postgres', () async {
    final owner = await signIn(ids.nextId(), 'Ratna', 'hp-pemilik');
    final worker = await signIn(ids.nextId(), 'Budi', 'hp-penggarap');
    final boss = await signIn(ids.nextId(), 'Hendra', 'hp-toke');

    final plots = PlotRepository(db: db, idGenerator: ids, clock: clock);
    final garden = GardenRepository(db: db, clock: clock, idGenerator: ids);
    final remittances = RemittanceRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
    );
    final oversight = OversightRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
    );
    final calendar = CalendarRepository(
      db: db,
      idGenerator: ids,
      clock: clock,
      reminderScheduler: const LocalReminderScheduler(
        adapter: NoopLocalNotificationAdapter(),
      ),
    );
    final expenses = ExpenseRepository(db: db, idGenerator: ids, clock: clock);
    final kasbon = KasbonRepository(db: db, clock: clock, idGenerator: ids);
    final points = PointsRepository(db: db, clock: clock);
    final monitoring = MonitoringRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
      plotRepository: plots,
    );
    final notifications = NotificationRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
    );
    final settlement = SettlementRepository(
      db: db,
      idGenerator: ids,
      clock: clock,
      reminderScheduler: const LocalReminderScheduler(
        adapter: NoopLocalNotificationAdapter(),
      ),
    );
    final today = clock.nowIsoUtc().substring(0, 10);
    final month = today.substring(0, 7);

    await step(
      owner,
      'daftar lahan',
      () => plots.registerPlotWithTenancy(
        ownerAccountId: owner.accountId,
        ownerName: 'Ratna',
        deviceCode: owner.code,
        plotName: 'Kebun Simpang',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.withApp,
        workerName: 'Budi',
        ownerShareBp: 5000,
        startDateYmd: '2026-01-01',
      ),
    );
    final detail = (await plots.listOwnerPlots(owner.accountId)).single;
    final plot = detail.plot.id;
    final tenancyRow = await db.get(
      'SELECT id FROM garapan WHERE lahan_id = ?',
      [plot],
    );
    final tenancy = tenancyRow['id'] as String;
    // `terima-undangan` links the worker account.
    await onServer(
      "UPDATE garapan SET penggarap_akun_id = '${worker.accountId}' "
      "WHERE id = '$tenancy'",
    );
    await step(
      worker,
      'penggarap setuju',
      () => plots.acceptWorkerTenancy(
        tenancyId: tenancy,
        workerAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      owner,
      'ubah luas',
      () => plots.updatePlotArea(
        plotId: plot,
        newAreaM2: 21000,
        effectiveYearMonth: month,
        reason: 'Diukur ulang',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    final rule = await step(
      owner,
      'usul bagi hasil baru',
      () => plots.proposeShareRuleChange(
        plotId: plot,
        tenancyId: tenancy,
        newOwnerShareBp: 4000,
        effectiveFromYmd: '2030-01-01',
        proposedByOwner: true,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      worker,
      'setuju bagi hasil baru',
      () => plots.approveShareRuleChange(
        shareRuleId: rule.id,
        approvedByOwner: false,
      ),
    );
    await step(
      owner,
      'rekening pemilik',
      () => remittances.saveOwnerBankAccount(
        plotId: plot,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
        bank: 'BRI',
        accountNumber: '1234567890',
        accountHolderName: 'Ratna',
      ),
    );

    final harvest = await step(
      worker,
      'catat panen',
      () => garden.recordHarvest(
        plotId: plot,
        tenancyId: tenancy,
        photoPath: '/tmp/panen.jpg',
        fieldWeightGram: 100000,
        scalePhotoPath: '/tmp/timbangan.jpg',
        lat: -1.5,
        lng: 103.5,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    ExternalSalePlotSlice slice(int gram) => ExternalSalePlotSlice(
      plotId: plot,
      tenancyId: tenancy,
      plotName: 'Kebun Simpang',
      commodity: PlotCommodity.rubber,
      ownerShareBp: 5000,
      nettoGram: gram,
    );
    await step(
      worker,
      'catat jual',
      () => garden.recordExternalSale(
        collectorName: 'Pak Jaya',
        dateYmd: today,
        receiptTotalNettoGram: 60000,
        pricePerKg: 14000,
        photoPath: '/tmp/nota.jpg',
        photoSource: ReceiptPhotoSource.camera,
        plotSlices: [slice(60000)],
        harvestLinks: [
          HarvestSaleLinkInput(
            plotId: plot,
            harvestId: harvest.id,
            gram: 60000,
          ),
        ],
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    final sale =
        (await db.get('SELECT id FROM nota_lahan WHERE lahan_id = ?', [
              plot,
            ]))['id']
            as String;
    await step(
      worker,
      'jual tanpa foto dan salah hitung',
      () => garden.recordExternalSale(
        collectorName: 'Pak Jaya',
        dateYmd: today,
        receiptTotalNettoGram: 30000,
        pricePerKg: 14000,
        totalOnReceiptRupiah: 400000,
        plotSlices: [slice(30000)],
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    final wrong =
        (await db.get(
              'SELECT id FROM nota_lahan WHERE lahan_id = ? AND id <> ?',
              [plot, sale],
            ))['id']
            as String;
    await step(
      worker,
      'batalkan salah kebun',
      () => garden.cancelWrongPlotSale(
        plotReceiptId: wrong,
        reason: 'Salah kebun',
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      worker,
      'ubah keadaan panen',
      () => garden.updateHarvestState(
        harvestId: harvest.id,
        newState: HarvestState.ditahan,
        note: 'Menunggu harga',
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    final lost = await step(
      worker,
      'catat panen yang hilang',
      () => garden.recordHarvest(
        plotId: plot,
        tenancyId: tenancy,
        photoPath: '/tmp/panen.jpg',
        fieldWeightGram: 20000,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      worker,
      'panen hilang',
      () => garden.updateHarvestState(
        harvestId: lost.id,
        newState: HarvestState.hilang,
        photoPath: '/tmp/hilang.jpg',
        note: 'Dicuri',
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      owner,
      'pemilik catat jual',
      () => garden.recordExternalSale(
        collectorName: 'Pak Jaya',
        dateYmd: today,
        receiptTotalNettoGram: 10000,
        pricePerKg: 14000,
        photoPath: '/tmp/nota-pemilik.jpg',
        photoSource: ReceiptPhotoSource.camera,
        plotSlices: [slice(10000)],
        recordedByOwner: true,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    final ownerSale = (await db.get(
      'SELECT id FROM nota_luar WHERE dibuat_oleh = ?',
      [owner.accountId],
    ))['id'] as String;
    await step(
      worker,
      'setujui catatan pemilik',
      () => garden.approveOwnerRecordedSale(ownerSale),
    );
    await step(
      worker,
      'tanggal dibayar pengepul',
      () => remittances.setCollectorPaymentDate(
        plotReceiptId: sale,
        receivedAtIso: '${today}T00:00:00.000Z',
      ),
    );
    Future<String> sendExcuse(String rowId) => step(
      worker,
      'alasan terlambat',
      () => points.submitExcuse(
        plotId: plot,
        tenancyId: tenancy,
        habit: ReportingHabit.kabar,
        tableName: 'kabar_panen',
        rowId: rowId,
        reason: 'Sinyal hilang',
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    final weekId = PointsRepository.weeklyExcuseRowId(tenancy, '2026-12-21');
    for (final accept in [true, false]) {
      final excuseId = await sendExcuse(weekId);
      await step(
        owner,
        'jawab alasan',
        () => points.respondToExcuse(
          excuseId: excuseId,
          accept: accept,
          actorAccountId: owner.accountId,
        ),
      );
    }
    await step(
      worker,
      'jawab jadwal kosong',
      () => notifications.answerIdleSchedule(
        plotId: plot,
        tenancyId: tenancy,
        answer: IdleScheduleAnswer.notHarvested,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      worker,
      'kabar mingguan',
      () => points.submitNoHarvestReport(
        plotId: plot,
        tenancyId: tenancy,
        weekMondayYmd: '2026-12-28',
        reason: NoHarvestReason.rain,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );

    Future<String> send(String name) async {
      await step(
        worker,
        name,
        () => remittances.sendRemittance(
          plotId: plot,
          tenancyId: tenancy,
          amountRupiah: 100000,
          method: RemittanceMethod.transfer,
          proofPath: '/tmp/bukti.jpg',
          receiptAllocations: [
            RemittanceReceiptAllocation(
              plotReceiptId: sale,
              amountRupiah: 100000,
            ),
          ],
          actorAccountId: worker.accountId,
          deviceCode: worker.code,
        ),
      );
      return (await db.get(
            'SELECT id FROM setoran ORDER BY dibuat_pada DESC LIMIT 1',
          ))['id']
          as String;
    }

    final paid = await send('kirim uang');
    await step(
      owner,
      'uang diterima',
      () => remittances.confirmRemittanceReceived(
        remittanceId: paid,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      owner,
      'batalkan konfirmasi',
      () => remittances.undoRemittanceConfirmation(
        remittanceId: paid,
        reason: 'Salah tekan',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    final disputed = await send('kirim uang lagi');
    await step(
      owner,
      'uang belum masuk',
      () => remittances.disputeRemittance(
        remittanceId: disputed,
        actorAccountId: owner.accountId,
        ownerStatement: 'Belum masuk',
      ),
    );
    final mistyped = await send('kirim uang salah isi');
    await step(
      worker,
      'batalkan setoran',
      () => remittances.cancelSentRemittanceByWorker(
        remittanceId: mistyped,
        actorAccountId: worker.accountId,
      ),
    );

    await step(
      owner,
      'acuan harga',
      () => oversight.savePriceReference(
        plotId: plot,
        dateYmd: today,
        pricePerKg: 14000,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      owner,
      'cek acak',
      () => oversight.generateMonthlyRandomChecks(
        plotId: plot,
        monthYm: month,
        previousMonthYm: month,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      owner,
      'hasil wajar',
      () => monitoring.saveOwnerFairYieldOverride(
        plotId: plot,
        monthYm: month,
        fairGram: 200000,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      worker,
      'alasan hasil kurang',
      () => monitoring.submitLowYieldReason(
        plotId: plot,
        monthYm: month,
        currentFairGram: 200000,
        reason: LowYieldReason.rain,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );

    final schedule = (await calendar.listSchedulesForPlot(plot)).first;
    await step(
      owner,
      'atur jadwal',
      () => calendar.updateScheduleByOwner(
        scheduleId: schedule.id,
        actorAccountId: owner.accountId,
        nextDateYmd: today,
      ),
    );
    final activity = await step(
      worker,
      'usul pekerjaan',
      () => calendar.createActivity(
        plotId: plot,
        taskName: 'Semprot',
        plannedDateYmd: today,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
        initialStatus: CareActivityStatus.scheduled,
      ),
    );
    await step(
      owner,
      'setujui pekerjaan',
      () => calendar.approveActivityByOwner(
        activityId: activity.id,
        actorAccountId: owner.accountId,
      ),
    );
    await step(
      worker,
      'tunda pekerjaan',
      () => calendar.postponeActivity(
        activityId: activity.id,
        newPlannedDateYmd: today,
        reason: 'Hujan',
      ),
    );

    final expense = await step(
      worker,
      'catat biaya',
      () => expenses.recordExpense(
        plotId: plot,
        tenancyId: tenancy,
        category: 'Pupuk',
        amountRupiah: 300000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.worker,
        payDateYmd: today,
        photoPath: '/tmp/pupuk.jpg',
        photoSha256: 'abc',
        quantityBought: 2.5,
        unit: 'karung',
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      owner,
      'setujui biaya',
      () => expenses.approveExpense(
        expenseId: expense.expense.id,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      owner,
      'bayar penggantian',
      () => expenses.recordReimbursementPayment(
        plotId: plot,
        tenancyId: tenancy,
        amountRupiah: 100000,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    // `UC-22-T7`..`T9`.
    final controls = ExpenseControlsRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
    );
    final rate = await step(
      owner,
      'tarif kerja',
      () => controls.saveWorkRate(
        plotId: plot,
        workName: 'Panen',
        unit: WorkUnit.personDay,
        unitPriceRupiah: 100000,
        effectiveFromYmd: today,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      worker,
      'setujui tarif',
      () => controls.approveWorkRateAsWorker(
        rateId: rate.id,
        actorAccountId: worker.accountId,
      ),
    );
    await step(
      owner,
      'batas belanja',
      () => controls.setSpendingLimit(
        tenancyId: tenancy,
        actorAccountId: owner.accountId,
        limitRupiah: 100000,
      ),
    );
    await step(
      worker,
      'upah harian worker',
      () => controls.recordWage(
        plotId: plot,
        tenancyId: tenancy,
        workName: 'Panen',
        unit: WorkUnit.personDay,
        workAmount: 2,
        unitPriceRupiah: 120000,
        billedRupiah: 300000,
        ownerPortionBp: 5000,
        paidBy: ExpensePayer.worker,
        payDateYmd: today,
        workDateYmd: today,
        workers: const [DailyWorkerInput(name: 'Sari', workDays: 2)],
        photoPath: '/tmp/kerja.jpg',
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      owner,
      'upah harian owner',
      () => controls.recordWage(
        plotId: plot,
        tenancyId: tenancy,
        workName: 'Panen',
        unit: WorkUnit.personDay,
        workAmount: 2,
        unitPriceRupiah: 120000,
        billedRupiah: 300000,
        ownerPortionBp: 5000,
        paidBy: ExpensePayer.worker,
        payDateYmd: today,
        workDateYmd: today,
        workers: const [DailyWorkerInput(name: 'Sari', workDays: 2)],
        photoPath: '/tmp/kerja.jpg',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    Future<String> ask(String name) => step(
      worker,
      name,
      () => controls.requestSpending(
        plotId: plot,
        tenancyId: tenancy,
        category: 'Pupuk',
        estimateRupiah: 900000,
        ownerPortionBp: 5000,
        photoPath: '/tmp/keadaan.jpg',
        quantity: 10,
        unit: 'karung',
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    Future<void> complete(String name, String id, [String? reason]) => step(
      worker,
      name,
      () => controls.completeSpending(
        expenseId: id,
        amountRupiah: 950000,
        payDateYmd: today,
        receiptPhotoPath: '/tmp/nota-toko.jpg',
        receiptPhotoSha256: 'abc',
        urgentReason: reason,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    final allowed = await ask('minta izin');
    await step(
      owner,
      'izinkan belanja',
      () => controls.answerSpending(
        expenseId: allowed,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await complete('lengkapi belanja', allowed);
    await step(
      worker,
      'barang kurang',
      () => controls.confirmGoodsArrived(
        expenseId: allowed,
        photoPath: '/tmp/datang.jpg',
        arrivedQuantity: 8,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      owner,
      'setujui belanja',
      () => expenses.approveExpense(
        expenseId: allowed,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    final denied = await ask('minta izin lagi');
    await step(
      owner,
      'tolak belanja',
      () => controls.answerSpending(
        expenseId: denied,
        denyReason: 'Tunggu dulu',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await complete('belanja tanpa izin', denied, 'Mendesak');
    final tool = await step(
      owner,
      'daftar alat',
      () => controls.addTool(
        plotId: plot,
        tenancyId: tenancy,
        name: 'Egrek',
        photoPath: '/tmp/egrek.jpg',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      worker,
      'alat rusak',
      () => controls.checkTool(
        toolId: tool,
        condition: ToolCondition.broken,
        photoPath: '/tmp/rusak.jpg',
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      owner,
      'ganti alat',
      () => controls.addTool(
        plotId: plot,
        tenancyId: tenancy,
        name: 'Egrek',
        replacesId: tool,
        expenseId: allowed,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );

    await step(
      owner,
      'batalkan belanja',
      () => expenses.cancelApprovedExpense(
        expenseId: allowed,
        reason: 'Salah catat',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    final secondPlot = await step(
      owner,
      'kebun kedua',
      () => plots.registerPlotWithTenancy(
        ownerAccountId: owner.accountId,
        ownerName: 'Ratna',
        deviceCode: owner.code,
        plotName: 'Kebun Hilir',
        commodity: PlotCommodity.rubber,
        areaM2: 10000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Joko',
        ownerShareBp: 5000,
      ),
    );
    await step(
      owner,
      'satu nota dua kebun',
      () => expenses.recordSplitExpense(
        shares: [
          ExpensePlotShare(
            plotId: plot,
            tenancyId: tenancy,
            amountRupiah: 600000,
            ownerPortionBp: 5000,
          ),
          ExpensePlotShare(
            plotId: secondPlot.plot.id,
            tenancyId: secondPlot.tenancy.id,
            amountRupiah: 300000,
            ownerPortionBp: 5000,
          ),
        ],
        category: 'Pupuk',
        paidBy: ExpensePayer.owner,
        payDateYmd: today,
        photoPath: '/tmp/nota-dua-kebun.jpg',
        photoSha256: 'dua-kebun',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );

    // `UC-36`. Only the server creates requests.
    final plotPoints = PlotPointRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
    );
    final checks = <String>[];
    for (var n = 1; n <= 3; n++) {
      final point = await step(
        owner,
        'pasang titik $n',
        () => plotPoints.addPoint(
          plotId: plot,
          number: n,
          lat: -1.5,
          lng: 103.5,
          actorAccountId: owner.accountId,
          deviceCode: owner.code,
        ),
      );
      final id = ids.nextId();
      checks.add(id);
      await onServer(
        'INSERT INTO cek_titik (id, dibuat_pada, dibuat_oleh, kode_hp, '
        'lahan_id, garapan_id, titik_id, diminta_pada, batas_pada, '
        "lokasi_tiruan) VALUES ('$id', '$today', '${owner.accountId}', "
        "'server', '$plot', '$tenancy', '${point.id}', '$today', "
        "'2099-01-01', 0)",
      );
    }
    await step(
      worker,
      'foto titik jauh',
      () => plotPoints.answerWithPhoto(
        checkId: checks[0],
        photoPath: '/tmp/t1.jpg',
        lat: -1.49,
        lng: 103.5,
        accuracyMeters: 20,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      worker,
      'papan hilang',
      () => plotPoints.answerWithPhoto(
        checkId: checks[1],
        photoPath: '/tmp/t2.jpg',
        boardMissing: true,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      worker,
      'titik terendam',
      () => plotPoints.answerUnreachable(
        checkId: checks[2],
        problem: PointProblem.flooded,
        actorAccountId: worker.accountId,
      ),
    );
    await step(
      owner,
      'titik baik',
      () => plotPoints.review(
        checkId: checks[0],
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      owner,
      'titik ditanyakan',
      () => plotPoints.review(
        checkId: checks[1],
        question: 'Papannya ke mana?',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      owner,
      'anggaran',
      () => expenses.saveAnnualBudget(
        plotId: plot,
        year: 2027,
        category: 'Pupuk',
        budgetRupiah: 1000000,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );

    final loan = await step(
      worker,
      'ajukan kasbon',
      () => kasbon.requestPlotKasbon(
        tenancyId: tenancy,
        amountRupiah: 200000,
        purpose: 'Sekolah',
        installmentRupiah: 50000,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      owner,
      'jawab kasbon',
      () => kasbon.answerPlotKasbon(
        kasbonId: loan.record.id,
        approve: true,
        approvedAmountRupiah: 200000,
        actorAccountId: owner.accountId,
      ),
    );
    await step(
      owner,
      'serahkan kasbon',
      () => kasbon.markHandedOver(
        kasbonId: loan.record.id,
        proofPath: '/tmp/tf.jpg',
        agreementPhotoPath: '/tmp/janji.jpg',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      worker,
      'terima kasbon',
      () => kasbon.confirmReceived(
        kasbonId: loan.record.id,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );

    await step(
      owner,
      'atur bonus',
      () => points.saveBonusRule(
        plotId: plot,
        tenancyId: tenancy,
        bonusMaxRupiah: 100000,
        currentMonthYm: month,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
        effectiveImmediatelyForFirstRule: true,
      ),
    );
    await step(
      worker,
      'ajukan alasan poin',
      () => points.submitExcuse(
        plotId: plot,
        tenancyId: tenancy,
        habit: ReportingHabit.jual,
        tableName: 'nota_lahan',
        rowId: sale,
        reason: 'Tidak ada sinyal',
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    final excuse =
        (await db.get('SELECT id FROM pengecualian_poin'))['id'] as String;
    await step(
      owner,
      'jawab alasan poin',
      () => points.respondToExcuse(
        excuseId: excuse,
        accept: true,
        actorAccountId: owner.accountId,
      ),
    );

    // Collector scans the plot code on a locked receipt.
    final businesses = BusinessRepository(
      db: db,
      clock: clock,
      idGenerator: ids,
    );
    final members = MemberRepository(db: db, clock: clock, idGenerator: ids);
    final weighing = WeighingRepository(db: db, clock: clock, idGenerator: ids);
    final receipts = ReceiptRepository(db: db, clock: clock, idGenerator: ids);
    final linker = PlotReceiptRepository(
      db: db,
      idGenerator: ids,
      clock: clock,
    );
    await step(
      boss,
      'toke buat bisnis',
      () => businesses.createBusinessWithDefaults(
        ownerAccountId: boss.accountId,
        deviceCode: boss.code,
        businessName: 'Karet Jaya',
        commodity: Commodity.rubber,
        firstLocationName: 'Gudang',
      ),
    );
    final bid = (await businesses.getPrimaryBusiness(boss.accountId))!.id;
    final member = await step(
      boss,
      'toke tambah anggota',
      () => members.createMember(
        businessId: bid,
        name: 'Budi',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    final session = await step(
      boss,
      'toke buka sesi',
      () async => weighing.openOrContinueSession(
        businessId: bid,
        locationId: (await businesses.listLocations(bid)).first.id,
        dateYmd: today,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    final link = PlotAllocationInput(
      plotId: plot,
      tenancyId: tenancy,
      plotName: 'Kebun Simpang',
      commodity: PlotCommodity.rubber,
      ownerShareBp: 5000,
      nettoGram: 50000,
    );
    Future<String> weigh(String name) async {
      final draft = await step(
        boss,
        '$name: draf',
        () => weighing.createDraftReceipt(
          businessId: bid,
          sessionId: session.id,
          memberId: member.id,
          actorAccountId: boss.accountId,
          deviceCode: boss.code,
        ),
      );
      await step(
        boss,
        '$name: timbang',
        () async => weighing.addWeighingItem(
          businessId: bid,
          receiptId: draft.id,
          qualityId: (await businesses.listQualities(bid)).first.id,
          brutoGram: 50000,
          deductions: const [],
          pricePerKg: 14000,
          actorAccountId: boss.accountId,
          deviceCode: boss.code,
        ),
      );
      return draft.id;
    }

    final linked = await weigh('nota berkode');
    await step(
      boss,
      'kunci nota berkode',
      () => receipts.lockReceiptWithPlots(
        receiptId: linked,
        plotAllocations: [link],
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'batalkan nota berkode',
      () => receipts.cancelReceiptOnly(
        receiptId: linked,
        reason: 'Salah orang',
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    final late = await weigh('nota susulan');
    await step(
      boss,
      'kunci nota susulan',
      () => receipts.lockReceipt(
        receiptId: late,
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    await step(
      boss,
      'hubungkan susulan',
      () => linker.linkLockedReceiptToPlots(
        receiptId: late,
        plotAllocations: [link],
        actorAccountId: boss.accountId,
        deviceCode: boss.code,
      ),
    );
    final lateLink =
        (await db.get('SELECT id FROM nota_lahan WHERE nota_id = ?', [
              late,
            ]))['id']
            as String;
    await step(
      owner,
      'bukan kebun saya',
      () => linker.rejectPlotReceipt(
        plotReceiptId: lateLink,
        reason: 'Bukan kebun saya',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );

    // Loans the owner records: new money, an old loan, and a wrong entry.
    final given = await step(
      owner,
      'kasbon dicatat pemilik',
      () => kasbon.createOwnerInitiatedKasbon(
        tenancyId: tenancy,
        amountRupiah: 200000,
        purpose: 'Obat',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      worker,
      'terima kasbon pemilik',
      () => kasbon.confirmReceived(
        kasbonId: given.id,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      owner,
      'batalkan kasbon salah catat',
      () => kasbon.cancelReceivedKasbonWithReversal(
        kasbonId: given.id,
        reason: 'Salah orang',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    final opening = await step(
      owner,
      'kasbon lama',
      () => kasbon.recordOpeningBalance(
        tenancyId: tenancy,
        amountRupiah: 150000,
        oldNotePhotoPath: '/tmp/catatan-lama.jpg',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      worker,
      'setuju kasbon lama',
      () => kasbon.confirmReceived(
        kasbonId: opening.id,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    final oldHarvest = await step(
      worker,
      'panen sebelum berhenti',
      () => garden.recordHarvest(
        plotId: plot,
        tenancyId: tenancy,
        photoPath: '/tmp/panen.jpg',
        fieldWeightGram: 30000,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      owner,
      'barang kebun',
      () => settlement.addPlotItem(
        plotId: plot,
        tenancyId: tenancy,
        itemName: 'Pisau sadap',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      worker,
      'minta berhenti',
      () => settlement.requestStopTenancy(
        tenancyId: tenancy,
        proposedStopDateYmd: today,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    await step(
      worker,
      'batal minta berhenti',
      () => settlement.cancelStopRequest(
        tenancyId: tenancy,
        actorAccountId: worker.accountId,
      ),
    );
    await step(
      owner,
      'hentikan garapan',
      () => settlement.initiateOwnerStopTenancy(
        tenancyId: tenancy,
        stopDateYmd: today,
        reasonType: TenancyStopReason.terminated,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      worker,
      'penggarap setuju angka awal',
      () => settlement.approveSettlement(tenancyId: tenancy, asOwner: false),
    );
    await step(
      worker,
      'jual panen lama',
      () => settlement.recordPostStopSaleOfOldHarvest(
        harvestId: oldHarvest.id,
        saleDateYmd: today,
        collectorName: 'Pak Jaya',
        nettoGram: 30000,
        pricePerKg: 14000,
        actorAccountId: worker.accountId,
        deviceCode: worker.code,
      ),
    );
    final refreshed = await step(
      owner,
      'hitung ulang penyelesaian',
      () => settlement.refreshOpenSettlement(
        tenancyId: tenancy,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    expect(refreshed!.isWorkerApproved, isFalse);
    await step(
      owner,
      'ubah potongan pinjaman',
      () => settlement.updateLoanDeduction(
        tenancyId: tenancy,
        loanDeductionRupiah: refreshed.totalLoanRupiah ~/ 2,
      ),
    );
    await step(
      owner,
      'pemilik setuju selesai',
      () => settlement.approveSettlement(tenancyId: tenancy, asOwner: true),
    );
    await step(
      worker,
      'penggarap setuju selesai',
      () => settlement.approveSettlement(tenancyId: tenancy, asOwner: false),
    );
    await step(
      owner,
      'bayar penyelesaian',
      () => settlement.recordSettlementPayment(
        tenancyId: tenancy,
        source: LedgerSource.transfer,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );

    // A replacement worker without an account: paper loan and paper approval.
    final spare = await step(
      owner,
      'penggarap pengganti',
      () => settlement.createTemporaryReplacement(
        plotId: plot,
        replacementWorkerName: 'Joko',
        ownerShareBp: 5000,
        startDateYmd: today,
        endDateYmd: '2030-01-01',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      owner,
      'kasbon di kertas',
      () => kasbon.recordPaperKasbonForNoAccountWorker(
        tenancyId: spare.tenancyId,
        amountRupiah: 50000,
        purpose: 'Bensin',
        paperReceiptPhotoPath: '/tmp/kertas.jpg',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      owner,
      'hentikan pengganti',
      () => settlement.initiateOwnerStopTenancy(
        tenancyId: spare.tenancyId,
        stopDateYmd: today,
        reasonType: TenancyStopReason.resigned,
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await step(
      owner,
      'pengganti setuju di kertas',
      () => settlement.approveSettlement(
        tenancyId: spare.tenancyId,
        asOwner: false,
        method: AgreementMethod.paper,
        representativeName: 'Joko',
        approvalPhotoPath: '/tmp/setuju.jpg',
        actorAccountId: owner.accountId,
        deviceCode: owner.code,
      ),
    );
    await replay();
  }, skip: pgBin == null ? 'Postgres tidak terpasang' : false);
}
