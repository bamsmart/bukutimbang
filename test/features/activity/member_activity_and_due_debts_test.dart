import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/activity/data/member_activity_repository.dart';
import 'package:bukutimbang/features/activity/domain/member_activity_calculator.dart';
import 'package:bukutimbang/features/debts/data/debt_due_repository.dart';
import 'package:bukutimbang/features/debts/domain/debt_fifo_allocator.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FixedClock implements Clock {
  final DateTime utc;
  const _FixedClock(this.utc);

  @override
  DateTime nowUtc() => utc;

  @override
  String nowIsoUtc() => utc.toIso8601String();
}

void main() {
  group('UC-28-T1: MemberActivityCalculator', () {
    const calc = MemberActivityCalculator();

    test('K1: 15 closed sessions and member present in 12 -> 12 dari 15 (8000 bp)', () {
      final sessions = [
        for (var i = 1; i <= 15; i++)
          ActivitySessionRecord(
            sessionId: 's$i',
            dateYmd: '2026-01-${i.toString().padLeft(2, '0')}',
            status: 'tutup',
          ),
        // Open session must be ignored.
        const ActivitySessionRecord(
          sessionId: 's-open',
          dateYmd: '2026-01-16',
          status: 'buka',
        ),
      ];

      final receipts = [
        for (var i = 1; i <= 12; i++)
          ActivityReceiptRecord(
            receiptId: 'r$i',
            sessionId: 's$i',
            memberId: 'm1',
            status: 'terkunci',
          ),
        // Duplicate receipt in same session s1 must not double-count.
        const ActivityReceiptRecord(
          receiptId: 'r1-dup',
          sessionId: 's1',
          memberId: 'm1',
          status: 'terkunci',
        ),
        // Cancelled receipt on s13 must NOT count.
        const ActivityReceiptRecord(
          receiptId: 'r13-cancel',
          sessionId: 's13',
          memberId: 'm1',
          status: 'dibatalkan',
        ),
        // Draft receipt on s14 must NOT count.
        const ActivityReceiptRecord(
          receiptId: 'r14-draft',
          sessionId: 's14',
          memberId: 'm1',
          status: 'draf',
        ),
      ];

      final result = calc.calculate(
        members: const [
          ActivityMemberRecord(
            memberId: 'm1',
            name: 'Pak Slamet',
            registeredDateYmd: '2026-01-01',
          ),
        ],
        sessions: sessions,
        receipts: receipts,
      );

      final slamet = result.single;
      expect(slamet.attendedSessions, 12);
      expect(slamet.eligibleClosedSessions, 15);
      expect(slamet.attendanceBp, 8000);
    });

    test('new member only counts closed sessions since registration date', () {
      final sessions = [
        for (var i = 1; i <= 10; i++)
          ActivitySessionRecord(
            sessionId: 's$i',
            dateYmd: '2026-05-${i.toString().padLeft(2, '0')}',
            status: 'tutup',
          ),
      ];

      // New member registered on 2026-05-06 -> only 5 sessions eligible (s6..s10).
      final result = calc.calculate(
        members: const [
          ActivityMemberRecord(
            memberId: 'm-new',
            name: 'Pak Baru',
            registeredDateYmd: '2026-05-06',
          ),
        ],
        sessions: sessions,
        receipts: const [
          ActivityReceiptRecord(
            receiptId: 'r6',
            sessionId: 's6',
            memberId: 'm-new',
            status: 'terkunci',
          ),
          ActivityReceiptRecord(
            receiptId: 'r8',
            sessionId: 's8',
            memberId: 'm-new',
            status: 'harga_menyusul',
          ),
          ActivityReceiptRecord(
            receiptId: 'r9-batal',
            sessionId: 's9',
            memberId: 'm-new',
            status: 'dibatalkan',
          ),
        ],
      );

      final baru = result.single;
      expect(baru.eligibleClosedSessions, 5);
      expect(baru.attendedSessions, 2);
      expect(baru.attendanceBp, 4000);
    });
  });

  group('UC-28-T2: DebtFifoAllocator (earliest due date reduced first)', () {
    const allocator = DebtFifoAllocator();

    test('K2: two debts and one installment reduce earliest due debt first (partial & full)', () {
      // Partial payment of Rp300.000 against debt1 (Rp500.000 due Jan 10)
      // and debt2 (Rp400.000 due Jan 25).
      final partial = allocator.allocate(const [
        DebtLedgerItem(
          id: 'd2',
          kind: 'utang_baru',
          debtEffect: 400000,
          createdAtIso: '2026-01-01T08:00:00Z',
          dueDateYmd: '2026-01-25',
        ),
        DebtLedgerItem(
          id: 'd1',
          kind: 'utang_baru',
          debtEffect: 500000,
          createdAtIso: '2026-01-02T08:00:00Z',
          dueDateYmd: '2026-01-10',
        ),
        DebtLedgerItem(
          id: 'p1',
          kind: 'cicilan_tunai',
          debtEffect: -300000,
          createdAtIso: '2026-01-05T08:00:00Z',
        ),
      ]);

      expect(partial.debts[0].ledgerId, 'd1');
      expect(partial.debts[0].paidAmount, 300000);
      expect(partial.debts[0].remainingAmount, 200000);
      expect(partial.debts[0].isPartiallyPaid, isTrue);

      expect(partial.debts[1].ledgerId, 'd2');
      expect(partial.debts[1].paidAmount, 0);
      expect(partial.debts[1].remainingAmount, 400000);
      expect(partial.totalRemaining, 600000);

      // Full payment of d1 + spillover into d2 (total repayment Rp650.000).
      final spillover = allocator.allocate(const [
        DebtLedgerItem(
          id: 'd1',
          kind: 'utang_baru',
          debtEffect: 500000,
          createdAtIso: '2026-01-02T08:00:00Z',
          dueDateYmd: '2026-01-10',
        ),
        DebtLedgerItem(
          id: 'd2',
          kind: 'utang_baru',
          debtEffect: 400000,
          createdAtIso: '2026-01-01T08:00:00Z',
          dueDateYmd: '2026-01-25',
        ),
        DebtLedgerItem(
          id: 'p1',
          kind: 'cicilan_tunai',
          debtEffect: -300000,
          createdAtIso: '2026-01-05T08:00:00Z',
        ),
        DebtLedgerItem(
          id: 'p2',
          kind: 'potong_utang',
          debtEffect: -350000,
          createdAtIso: '2026-01-08T08:00:00Z',
        ),
      ]);

      expect(spillover.debts[0].ledgerId, 'd1');
      expect(spillover.debts[0].isPaidOff, isTrue);
      expect(spillover.debts[0].remainingAmount, 0);

      expect(spillover.debts[1].ledgerId, 'd2');
      expect(spillover.debts[1].paidAmount, 150000);
      expect(spillover.debts[1].remainingAmount, 250000);
      expect(spillover.totalRemaining, 250000);
    });

    test('reversed debt or payment via pembalik is excluded from FIFO allocation', () {
      final result = allocator.allocate(const [
        DebtLedgerItem(
          id: 'd1',
          kind: 'utang_baru',
          debtEffect: 500000,
          createdAtIso: '2026-01-01T08:00:00Z',
          dueDateYmd: '2026-01-10',
        ),
        DebtLedgerItem(
          id: 'p1',
          kind: 'cicilan_tunai',
          debtEffect: -200000,
          createdAtIso: '2026-01-02T08:00:00Z',
        ),
        DebtLedgerItem(
          id: 'rev-p1',
          kind: 'pembalik',
          debtEffect: 200000,
          createdAtIso: '2026-01-03T08:00:00Z',
          reversesId: 'p1',
        ),
      ]);

      expect(result.debts.single.remainingAmount, 500000);
      expect(result.totalPaid, 0);
    });
  });

  group('UC-28-T3: SQLite repositories for activity & due debts', () {
    late Directory tempDir;
    late PowerSyncDatabase db;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bukutimbang_uc28_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'uc28.db'));
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('loads due debts within 7 days / overdue and respects disputed flag', () async {
      await db.execute(
        '''
        INSERT INTO anggota (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, nama, nomor_wa, status_undangan, keadaan_utang, aktif
        ) VALUES
          ('m1', '2026-01-01T00:00:00Z', 'o1', 'OWN1', 'biz-1', 'Pak Joko', '08123456789', 'aktif', 'normal', 1),
          ('m2', '2026-01-01T00:00:00Z', 'o1', 'OWN1', 'biz-1', 'Pak Tono', '08198765432', 'aktif', 'dipersoalkan', 1)
        ''',
      );

      // Today = 2026-12-29
      // m1: d1 due 2026-12-25 (overdue 4d) Rp500.000, d2 due 2027-01-03 (+5d) Rp400.000,
      //     d3 due 2027-01-20 (+22d, outside 7d window) Rp300.000, payment Rp500.000 pays off d1!
      // m2 (disputed): d4 due 2026-12-30 (+1d) Rp200.000.
      await db.execute(
        '''
        INSERT INTO buku_kas (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          buku, bisnis_id, anggota_id, jenis, jumlah,
          efek_panen, efek_utang, efek_bagian, efek_ganti, efek_pinjam,
          sumber, jatuh_tempo
        ) VALUES
          ('d1', '2026-11-01T00:00:00Z', 'o1', 'OWN1', 'pengepul_anggota', 'biz-1', 'm1', 'utang_baru', 500000, 0, 500000, 0, 0, 0, 'tunai', '2026-12-25'),
          ('d2', '2026-11-10T00:00:00Z', 'o1', 'OWN1', 'pengepul_anggota', 'biz-1', 'm1', 'utang_baru', 400000, 0, 400000, 0, 0, 0, 'tunai', '2027-01-03'),
          ('d3', '2026-11-15T00:00:00Z', 'o1', 'OWN1', 'pengepul_anggota', 'biz-1', 'm1', 'utang_baru', 300000, 0, 300000, 0, 0, 0, 'tunai', '2027-01-20'),
          ('p1', '2026-12-01T00:00:00Z', 'o1', 'OWN1', 'pengepul_anggota', 'biz-1', 'm1', 'cicilan_tunai', 500000, 0, -500000, 0, 0, 0, 'tunai', NULL),
          ('d4', '2026-11-01T00:00:00Z', 'o1', 'OWN1', 'pengepul_anggota', 'biz-1', 'm2', 'utang_baru', 200000, 0, 200000, 0, 0, 0, 'tunai', '2026-12-30')
        ''',
      );

      final dueRepo = DebtDueRepository(
        db: db,
        clock: _FixedClock(DateTime.utc(2026, 12, 29, 8)),
      );
      final dueList = await dueRepo.listDueDebts(businessId: 'biz-1');

      // d1 is paid off by FIFO; d3 is >7 days away -> only d4 and d2 remain.
      expect(dueList.map((e) => e.ledgerId).toList(), ['d4', 'd2']);

      final tono = dueList.first;
      expect(tono.debtState, DebtState.disputed);
      expect(tono.canRemind, isFalse);

      final joko = dueList.last;
      expect(joko.remainingAmount, 400000);
      expect(joko.daysUntilDue, 5);
      expect(joko.canRemind, isTrue);

      // Verify MemberActivityRepository works offline on SQLite too.
      await db.execute(
        '''
        INSERT INTO sesi_timbang (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, tempat_id, tanggal, status)
        VALUES
          ('s1', '2026-12-10T00:00:00Z', 'o1', 'OWN1', 'biz-1', 't1', '2026-12-10', 'tutup'),
          ('s2', '2026-12-20T00:00:00Z', 'o1', 'OWN1', 'biz-1', 't1', '2026-12-20', 'tutup')
        ''',
      );
      await db.execute(
        '''
        INSERT INTO nota (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, sesi_id, anggota_id, nomor, status,
          total_netto_gram, penyesuaian, total_nilai, nota_akar_id
        ) VALUES (
          'n1', '2026-12-10T08:00:00Z', 'o1', 'OWN1',
          'biz-1', 's1', 'm1', 'OWN1-0001', 'terkunci',
          50000, 0, 700000, 'n1'
        )
        ''',
      );

      final actRepo = MemberActivityRepository(
        db: db,
        clock: _FixedClock(DateTime.utc(2026, 12, 29, 8)),
      );
      final activity = await actRepo.loadActivity(businessId: 'biz-1');
      final jokoAct = activity.singleWhere((a) => a.memberId == 'm1');
      expect(jokoAct.attendedSessions, 1);
      expect(jokoAct.eligibleClosedSessions, 2);
    });
  });
}
