import 'dart:io';
import 'dart:math';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/staff/data/staff_repository.dart';
import 'package:bukutimbang/features/staff/domain/staff_models.dart';
import 'package:bukutimbang/features/staff/domain/staff_reports.dart';
import 'package:bukutimbang/features/staff/domain/staff_security.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FakeClock implements Clock {
  DateTime current;
  _FakeClock(this.current);

  @override
  DateTime nowUtc() => current;

  @override
  String nowIsoUtc() => current.toUtc().toIso8601String();
}

class _SeqIdGenerator implements IdGenerator {
  int _n = 0;

  @override
  String nextId() {
    _n++;
    return '00000000-0000-4000-8000-${_n.toString().padLeft(12, '0')}';
  }
}

void main() {
  group('UC-26-T3: StaffOfflineGuard (7-day offline sync limit)', () {
    const guard = StaffOfflineGuard();
    final synced = DateTime.utc(2026, 12, 1, 8, 0, 0);

    test('day 0 and day 7 are allowed', () {
      final day0 = guard.evaluate(
        lastSyncedUtc: synced,
        nowUtc: synced,
      );
      expect(day0.allowed, isTrue);
      expect(day0.daysSinceLastSync, 0);

      final day7Exact = guard.evaluate(
        lastSyncedUtc: synced,
        nowUtc: synced.add(const Duration(days: 7)),
      );
      expect(day7Exact.allowed, isTrue);
      expect(day7Exact.daysSinceLastSync, 7);
    });

    test('K2: day 8 (and 7 days + 1 second) is blocked and requires sync', () {
      final justOver = guard.evaluate(
        lastSyncedUtc: synced,
        nowUtc: synced.add(const Duration(days: 7, seconds: 1)),
      );
      expect(justOver.allowed, isFalse);

      final day8 = guard.evaluate(
        lastSyncedUtc: synced,
        nowUtc: synced.add(const Duration(days: 8)),
      );
      expect(day8.allowed, isFalse);
      expect(day8.daysSinceLastSync, 8);
    });

    test('null lastSyncedUtc is blocked', () {
      final result = guard.evaluate(
        lastSyncedUtc: null,
        nowUtc: synced,
      );
      expect(result.allowed, isFalse);
    });
  });

  group('UC-26-T3: Per-user PIN on shared device', () {
    test('salted SHA-256 PIN verifies correct user and rejects wrong PIN', () async {
      final store = InMemoryDevicePinStore();
      final recA = PinHashHelper.createRecord(
        accountId: 'staff-a',
        displayName: 'Andi',
        pin: '1234',
        updatedAtIso: '2026-12-29T01:00:00Z',
        random: Random(1),
      );
      final recB = PinHashHelper.createRecord(
        accountId: 'staff-b',
        displayName: 'Budi',
        pin: '1234',
        updatedAtIso: '2026-12-29T01:00:00Z',
        random: Random(2),
      );

      // Same raw PIN yields different salted hashes for different users.
      expect(recA.hashHex, isNot(equals(recB.hashHex)));
      expect(recA.hashHex, isNot(contains('1234')));

      await store.save(recA);
      await store.save(recB);

      final loadedA = await store.getForAccount('staff-a');
      expect(loadedA, isNotNull);
      expect(PinHashHelper.verify(loadedA!, '1234'), isTrue);
      expect(PinHashHelper.verify(loadedA, '9999'), isFalse);
      expect((await store.listAll()).length, 2);
    });

    test('validatePinFormat enforces 4-6 digits only', () {
      expect(validatePinFormat('123').isValid, isFalse);
      expect(validatePinFormat('1234567').isValid, isFalse);
      expect(validatePinFormat('12ab').isValid, isFalse);
      expect(validatePinFormat('1234').isValid, isTrue);
      expect(validatePinFormat('123456').isValid, isTrue);
    });
  });

  group('UC-26-T4: StaffCorrectionCalculator & ScaleCalibrationEvaluator', () {
    test('calculates per-staff totals, corrections, cancellations, and bp rate', () {
      const calc = StaffCorrectionCalculator();
      final stats = calc.calculate(
        receipts: const [
          // Staff A: 3 finalized receipts (1 corrected, 1 cancelled, 1 clean) + 1 draft ignored
          StaffReceiptRecord(
            receiptId: 'r1',
            createdByAccountId: 'staff-a',
            status: 'terkunci',
          ),
          StaffReceiptRecord(
            receiptId: 'r2',
            createdByAccountId: 'staff-a',
            status: 'dibatalkan',
          ),
          StaffReceiptRecord(
            receiptId: 'r3',
            createdByAccountId: 'staff-a',
            status: 'dibatalkan',
          ),
          StaffReceiptRecord(
            receiptId: 'r-draft',
            createdByAccountId: 'staff-a',
            status: 'draf',
          ),
          // Replacement receipt created by owner correcting r2 -> counts against r2's creator (staff-a), not double-counted as cancelled
          StaffReceiptRecord(
            receiptId: 'r2-fix',
            createdByAccountId: 'owner',
            status: 'terkunci',
            correctsReceiptId: 'r2',
          ),
          // Staff B: 2 clean receipts
          StaffReceiptRecord(
            receiptId: 'r4',
            createdByAccountId: 'staff-b',
            status: 'terkunci',
          ),
          StaffReceiptRecord(
            receiptId: 'r5',
            createdByAccountId: 'staff-b',
            status: 'terkunci',
          ),
        ],
        staffNamesByAccountId: const {
          'owner': 'Pak Toke',
          'staff-a': 'Andi',
          'staff-b': 'Budi',
        },
      );

      final andi = stats.singleWhere((s) => s.staffAccountId == 'staff-a');
      expect(andi.staffName, 'Andi');
      expect(andi.totalReceipts, 3);
      expect(andi.correctedReceipts, 1);
      expect(andi.cancelledReceipts, 1);
      // 2 / 3 = 66.666...% -> 6667 bp half-up
      expect(andi.issueRateBp, 6667);

      final budi = stats.singleWhere((s) => s.staffAccountId == 'staff-b');
      expect(budi.totalReceipts, 2);
      expect(budi.correctedReceipts, 0);
      expect(budi.cancelledReceipts, 0);
      expect(budi.issueRateBp, 0);

      final owner = stats.singleWhere((s) => s.staffAccountId == 'owner');
      expect(owner.totalReceipts, 1);
      expect(owner.totalIssues, 0);
    });

    test('ScaleCalibrationEvaluator evaluates valid, expiringSoon, expired, and notConfigured', () {
      const evaluator = ScaleCalibrationEvaluator();

      expect(
        evaluator.evaluate(calibration: null, todayYmd: '2026-12-29').status,
        ScaleCalibrationStatus.notConfigured,
      );

      const cal = ScaleCalibration(
        businessId: 'biz-1',
        calibratedOnYmd: '2026-01-15',
        validUntilYmd: '2027-01-15',
        reminderDaysBefore: 30,
      );

      final validRes = evaluator.evaluate(
        calibration: cal,
        todayYmd: '2026-11-01',
      );
      expect(validRes.status, ScaleCalibrationStatus.valid);
      expect(validRes.needsReminder, isFalse);

      final soonRes = evaluator.evaluate(
        calibration: cal,
        todayYmd: '2026-12-29',
      );
      expect(soonRes.status, ScaleCalibrationStatus.expiringSoon);
      expect(soonRes.daysRemaining, 17);
      expect(soonRes.needsReminder, isTrue);

      final expiredRes = evaluator.evaluate(
        calibration: cal,
        todayYmd: '2027-01-20',
      );
      expect(expiredRes.status, ScaleCalibrationStatus.expired);
      expect(expiredRes.daysRemaining, -5);
      expect(expiredRes.needsReminder, isTrue);
    });
  });

  group('UC-26-T2/T3/T4: StaffRepository with local SQLite', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late _FakeClock clock;
    late StaffRepository repo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bukutimbang_staff_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'staff.db'));
      clock = _FakeClock(DateTime.utc(2026, 12, 29, 8, 0, 0));
      repo = StaffRepository(
        db: db,
        clock: clock,
        idGenerator: _SeqIdGenerator(),
      );

      // Seed owner account & business.
      await db.execute(
        '''
        INSERT INTO akun (id, dibuat_pada, dibuat_oleh, kode_hp, nama, nomor_wa)
        VALUES ('owner-1', '2026-12-01T00:00:00Z', 'owner-1', 'OWN1', 'Pak Toke', '0811111111')
        ''',
      );
      await db.execute(
        '''
        INSERT INTO bisnis (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          nama, komoditas, pemilik_akun_id, pembulatan_gram, boleh_ubah_potongan
        ) VALUES ('biz-1', '2026-12-01T00:00:00Z', 'owner-1', 'OWN1', 'UD Sawit Jaya', 'karet', 'owner-1', 0, 0)
        ''',
      );
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('invite, add, list, and revoke staff immediately removes access', () async {
      final invite = await repo.createStaffInvitation(
        businessId: 'biz-1',
        inviteeName: 'Rudi',
        whatsappNumber: '08123456789',
        actorAccountId: 'owner-1',
        deviceCode: 'OWN1',
      );
      expect(invite.rawToken, isNotEmpty);
      expect(invite.record.tokenHash, isNot(equals(invite.rawToken)));

      final pending = await repo.listPendingInvitations('biz-1');
      expect(pending.length, 1);
      expect(pending.first.inviteeName, 'Rudi');

      await repo.addActiveStaff(
        businessId: 'biz-1',
        staffAccountId: 'staff-1',
        staffName: 'Rudi',
        whatsappNumber: '08123456789',
        actorAccountId: 'owner-1',
        deviceCode: 'OWN1',
      );

      expect(
        await repo.resolveRoleForBusiness(
          businessId: 'biz-1',
          accountId: 'staff-1',
        ),
        BusinessRole.staff,
      );
      expect((await repo.listActiveStaff('biz-1')).length, 1);

      // Menu permissions for staff only allow Timbang, Nota, Anggota.
      final perms = StaffMenuPermissions.forRole(BusinessRole.staff);
      expect(perms.canWeigh, isTrue);
      expect(perms.canViewReceipts, isTrue);
      expect(perms.canManageMembers, isTrue);
      expect(perms.canManagePrices, isFalse);
      expect(perms.canViewProfitAndSales, isFalse);
      expect(perms.canManageBusinessSettings, isFalse);

      // Revoke staff -> role becomes BusinessRole.none.
      await repo.revokeStaff(
        businessId: 'biz-1',
        staffAccountId: 'staff-1',
        actorAccountId: 'owner-1',
        deviceCode: 'OWN1',
        reason: 'Berhenti kerja',
      );

      expect(
        await repo.resolveRoleForBusiness(
          businessId: 'biz-1',
          accountId: 'staff-1',
        ),
        BusinessRole.none,
      );
      expect(await repo.listActiveStaff('biz-1'), isEmpty);
    });

    test('checkOfflineWeighingAllowed checks perangkat.terakhir_tersambung (day 7 vs day 8)', () async {
      await db.execute(
        '''
        INSERT INTO perangkat (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          akun_id, nama_hp, terakhir_tersambung, dikeluarkan_pada
        ) VALUES ('dev-1', '2026-12-01T00:00:00Z', 'staff-1', 'STF1', 'staff-1', 'HP Timbang', '2026-12-22T08:00:00Z', NULL)
        ''',
      );

      // Exactly 7 days -> allowed.
      clock.current = DateTime.utc(2026, 12, 29, 8, 0, 0);
      final day7 = await repo.checkOfflineWeighingAllowed(
        accountId: 'staff-1',
        deviceCode: 'STF1',
      );
      expect(day7.allowed, isTrue);

      // Day 8 -> blocked (K2).
      clock.current = DateTime.utc(2026, 12, 30, 8, 0, 0);
      final day8 = await repo.checkOfflineWeighingAllowed(
        accountId: 'staff-1',
        deviceCode: 'STF1',
      );
      expect(day8.allowed, isFalse);
      expect(day8.daysSinceLastSync, 8);

      // After syncing again -> allowed.
      await repo.recordDeviceConnected(
        accountId: 'staff-1',
        deviceCode: 'STF1',
      );
      final afterSync = await repo.checkOfflineWeighingAllowed(
        accountId: 'staff-1',
        deviceCode: 'STF1',
      );
      expect(afterSync.allowed, isTrue);
    });

    test('saves and evaluates scale calibration and loads per-staff correction report', () async {
      await repo.addActiveStaff(
        businessId: 'biz-1',
        staffAccountId: 'staff-1',
        staffName: 'Rudi',
        actorAccountId: 'owner-1',
        deviceCode: 'OWN1',
      );

      await db.execute(
        '''
        INSERT INTO nota (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, sesi_id, anggota_id, nomor, status,
          total_netto_gram, penyesuaian, total_nilai, nota_akar_id
        ) VALUES
          ('n1', '2026-12-20T08:00:00Z', 'staff-1', 'STF1', 'biz-1', 's1', 'a1', 'STF1-0001', 'terkunci', 100000, 0, 1400000, 'n1'),
          ('n2', '2026-12-21T08:00:00Z', 'staff-1', 'STF1', 'biz-1', 's1', 'a1', 'STF1-0002', 'dibatalkan', 50000, 0, 700000, 'n2')
        ''',
      );

      final names = await repo.loadStaffNamesByAccountId('biz-1');
      expect(names['staff-1'], 'Rudi');

      final report = await repo.loadCorrectionReport('biz-1');
      final rudi = report.singleWhere((r) => r.staffAccountId == 'staff-1');
      expect(rudi.totalReceipts, 2);
      expect(rudi.cancelledReceipts, 1);
      expect(rudi.issueRateBp, 5000);

      await repo.saveScaleCalibration(
        businessId: 'biz-1',
        calibratedOnYmd: '2026-01-10',
        validUntilYmd: '2027-01-10',
        reminderDaysBefore: 30,
        note: 'Metrologi Kabupaten',
        actorAccountId: 'owner-1',
        deviceCode: 'OWN1',
      );

      final eval = await repo.evaluateScaleCalibration('biz-1');
      expect(eval.status, ScaleCalibrationStatus.expiringSoon);
      expect(eval.daysRemaining, 12);
    });
  });
}
