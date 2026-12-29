import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;
  late SequenceIdGenerator idGen;
  late BusinessRepository businessRepo;
  late MemberRepository memberRepo;
  late DebtRepository debtRepo;

  const collector1Id = 'acc-collector-1';
  const collector2Id = 'acc-collector-2';
  const memberAccountA = 'acc-member-a';
  const memberAccountB = 'acc-member-b';
  const deviceCode = 'DEV1';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_uc25_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'uc25.db'));
    clock = FixedClock(DateTime.utc(2026, 5, 10, 9, 0, 0));
    idGen = SequenceIdGenerator();
    businessRepo = BusinessRepository(db: db, clock: clock, idGenerator: idGen);
    memberRepo = MemberRepository(db: db, clock: clock, idGenerator: idGen);
    debtRepo = DebtRepository(db: db, clock: clock, idGenerator: idGen);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('UC-25-T1 & K1: Member RLS isolation across 2 members and 2 businesses', () {
    test('SQL migration enforces read-only self-scoped policies & Realtime', () {
      final sql = File(
        'supabase/migrations/20261229000016_uc25_member_portal_rls.sql',
      ).readAsStringSync();

      expect(sql, contains('adalah_anggota_milik_sendiri'));
      expect(sql, contains('a.akun_id = auth.uid()'));
      expect(sql, contains('CREATE POLICY bisnis_select_member'));
      expect(sql, contains('CREATE POLICY nota_select_member'));
      expect(sql, contains('CREATE POLICY timbangan_select_member'));
      expect(sql, contains('CREATE POLICY potongan_timbangan_select_member'));
      expect(sql, contains('CREATE POLICY buku_kas_select_member'));
      expect(sql, contains("buku = 'pengepul_anggota'"));

      // Strictly read-only for members: no INSERT, UPDATE, or DELETE policies.
      expect(sql, isNot(contains('FOR INSERT')));
      expect(sql, isNot(contains('FOR UPDATE')));
      expect(sql, isNot(contains('FOR DELETE')));
      expect(sql, isNot(contains('FOR ALL')));

      // Realtime publication enabled for live draft weighing & balances.
      expect(sql, contains('ALTER PUBLICATION supabase_realtime ADD TABLE public.nota'));
      expect(sql, contains('ALTER PUBLICATION supabase_realtime ADD TABLE public.timbangan'));
      expect(sql, contains('ALTER PUBLICATION supabase_realtime ADD TABLE public.buku_kas'));
    });

    test('K1: Member A never sees Member B data in same business, and sees both businesses', () async {
      final biz1 = await businessRepo.createBusinessWithDefaults(
        ownerAccountId: collector1Id,
        deviceCode: deviceCode,
        businessName: 'Pengepul Makmur',
        commodity: Commodity.rubber,
        firstLocationName: 'Gudang 1',
      );
      final biz2 = await businessRepo.createBusinessWithDefaults(
        ownerAccountId: collector2Id,
        deviceCode: deviceCode,
        businessName: 'Pengepul Sejahtera',
        commodity: Commodity.rubber,
        firstLocationName: 'Gudang 2',
      );

      final memberAInBiz1 = await memberRepo.createMember(
        businessId: biz1.id,
        name: 'Pak Andi',
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
      );
      final memberBInBiz1 = await memberRepo.createMember(
        businessId: biz1.id,
        name: 'Pak Budi',
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
      );
      final memberAInBiz2 = await memberRepo.createMember(
        businessId: biz2.id,
        name: 'Pak Andi (Sawit)',
        actorAccountId: collector2Id,
        deviceCode: deviceCode,
      );

      // Link Google accounts (`anggota.akun_id`).
      await db.execute(
        'UPDATE anggota SET akun_id = ? WHERE id IN (?, ?)',
        [memberAccountA, memberAInBiz1.id, memberAInBiz2.id],
      );
      await db.execute(
        'UPDATE anggota SET akun_id = ? WHERE id = ?',
        [memberAccountB, memberBInBiz1.id],
      );

      // Seed debts and receipts for A (in biz1 & biz2) and B (in biz1).
      await debtRepo.recordNewDebt(
        businessId: biz1.id,
        memberId: memberAInBiz1.id,
        amountRupiah: 600000,
        dueDateYmd: '2026-07-01',
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
      );
      await debtRepo.recordNewDebt(
        businessId: biz1.id,
        memberId: memberBInBiz1.id,
        amountRupiah: 999000,
        dueDateYmd: '2026-07-05',
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
      );
      await debtRepo.recordNewDebt(
        businessId: biz2.id,
        memberId: memberAInBiz2.id,
        amountRupiah: 400000,
        dueDateYmd: '2026-08-01',
        actorAccountId: collector2Id,
        deviceCode: deviceCode,
      );

      // Query using exact member RLS predicate (`a.akun_id = auth.uid()`).
      final ledgerVisibleToA = await db.getAll(
        '''
        SELECT bk.anggota_id, bk.bisnis_id, bk.efek_utang
        FROM buku_kas bk
        JOIN anggota a ON a.id = bk.anggota_id
        WHERE bk.buku = 'pengepul_anggota'
          AND a.akun_id = ?
        ''',
        [memberAccountA],
      );

      // K1: Member B's Rp999.000 debt is NEVER present for Member A.
      expect(
        ledgerVisibleToA.any((r) => r['anggota_id'] == memberBInBiz1.id),
        isFalse,
      );
      expect(
        ledgerVisibleToA.any((r) => (r['efek_utang'] as num).toInt() == 999000),
        isFalse,
      );

      // Multi-business: Member A sees both Business 1 and Business 2.
      final visibleBizIds =
          ledgerVisibleToA.map((r) => r['bisnis_id'] as String).toSet();
      expect(visibleBizIds, containsAll([biz1.id, biz2.id]));

      final combinedDebtA = ledgerVisibleToA.fold<int>(
        0,
        (sum, r) => sum + (r['efek_utang'] as num).toInt(),
      );
      expect(combinedDebtA, 1000000);

      // Unlinking Member A from biz1 revokes access to biz1 immediately.
      await db.execute(
        'UPDATE anggota SET akun_id = NULL WHERE id = ?',
        [memberAInBiz1.id],
      );
      final afterUnlink = await db.getAll(
        '''
        SELECT bk.bisnis_id
        FROM buku_kas bk
        JOIN anggota a ON a.id = bk.anggota_id
        WHERE bk.buku = 'pengepul_anggota'
          AND a.akun_id = ?
        ''',
        [memberAccountA],
      );
      expect(afterUnlink.map((r) => r['bisnis_id']), [biz2.id]);
    });
  });

  group('UC-25-T4 & K2: Debt balance parity & Rp200.000 installment', () {
    test('K2: Rp200.000 installment updates history and remaining debt identically to collector app', () async {
      final biz1 = await businessRepo.createBusinessWithDefaults(
        ownerAccountId: collector1Id,
        deviceCode: deviceCode,
        businessName: 'Pengepul Makmur',
        commodity: Commodity.rubber,
        firstLocationName: 'Gudang 1',
      );
      final memberA = await memberRepo.createMember(
        businessId: biz1.id,
        name: 'Pak Andi',
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
      );
      await db.execute(
        'UPDATE anggota SET akun_id = ? WHERE id = ?',
        [memberAccountA, memberA.id],
      );

      await debtRepo.recordNewDebt(
        businessId: biz1.id,
        memberId: memberA.id,
        amountRupiah: 1000000,
        dueDateYmd: '2026-06-30',
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
      );

      // Collector records Rp200.000 installment (K2).
      await debtRepo.recordInstallment(
        businessId: biz1.id,
        memberId: memberA.id,
        paymentAmountRupiah: 200000,
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
      );

      // Collector app balance
      final collectorAppDebt = await debtRepo.getDebtBalance(
        businessId: biz1.id,
        memberId: memberA.id,
      );

      // Portal SQL computation (`halaman-anggota` / `kabar-bayar-anggota` parity)
      final portalRows = await db.getAll(
        '''
        SELECT bk.id, bk.jenis, bk.jumlah, bk.efek_utang, bk.membalik_id, bk.jatuh_tempo
        FROM buku_kas bk
        JOIN anggota a ON a.id = bk.anggota_id
        WHERE bk.buku = 'pengepul_anggota'
          AND a.akun_id = ?
          AND bk.bisnis_id = ?
        ''',
        [memberAccountA, biz1.id],
      );

      final portalRemainingDebt = portalRows.fold<int>(
        0,
        (sum, r) => sum + (r['efek_utang'] as num).toInt(),
      );
      final portalPaidDebt = portalRows.fold<int>(
        0,
        (sum, r) {
          final eff = (r['efek_utang'] as num).toInt();
          return eff < 0 ? sum + (-eff) : sum;
        },
      );

      expect(collectorAppDebt, 800000);
      expect(portalRemainingDebt, collectorAppDebt);
      expect(portalPaidDebt, 200000);
      expect(portalRows.length, 2);
      expect(
        portalRows.any(
          (r) =>
              r['jenis'] == 'cicilan_tunai' &&
              (r['jumlah'] as num).toInt() == 200000 &&
              (r['efek_utang'] as num).toInt() == -200000,
        ),
        isTrue,
      );
      expect(
        portalRows.any((r) => r['jatuh_tempo'] == '2026-06-30'),
        isTrue,
      );
    });

    test('Edge functions enforce K1, draft non-final status, offline timestamp, and payment notifications', () {
      final portalFn = File(
        'supabase/functions/halaman-anggota/index.ts',
      ).readAsStringSync();
      expect(portalFn, contains('.eq("akun_id", userId)'));
      expect(portalFn, contains('sedang_ditimbang: true'));
      expect(portalFn, contains('sah: false'));
      expect(portalFn, contains('terakhir_diterima_pada'));
      expect(portalFn, contains('ringkasan_total'));
      expect(portalFn, contains('riwayat_bulanan'));
      expect(portalFn, contains('jatuh_tempo_terdekat'));

      final notifyFn = File(
        'supabase/functions/kabar-bayar-anggota/index.ts',
      ).readAsStringSync();
      expect(notifyFn, contains('cicilan_tunai'));
      expect(notifyFn, contains('potong_utang'));
      expect(notifyFn, contains('bayar_tunai'));
      expect(notifyFn, contains('Sisa utang terbaru'));
      expect(notifyFn, contains('efek_utang'));
      expect(notifyFn, contains('.from("pemberitahuan")'));
    });
  });

  group('UC-25-T2 & T3: Web member portal responsive 360px & Realtime', () {
    test('web_nota/anggota.html includes responsive layout, Google Auth, tabs, chart, and Realtime', () {
      final html = File('web_nota/anggota.html').readAsStringSync();

      // 360px mobile safety & touch target sizing
      expect(html, contains('width=device-width, initial-scale=1.0'));
      expect(html, contains('overflow-x: hidden'));
      expect(html, contains('max-width: 440px'));
      expect(html, contains('min-height: 56px'));
      expect(html, contains('tabular-nums'));

      // Google Sign-In via Supabase Auth (no hardcoded secrets)
      expect(html, contains('signInWithOAuth'));
      expect(html, contains('provider: "google"'));
      expect(html, isNot(contains('service_role')));

      // Beranda, Riwayat + Chart, Utang + Multi-collector total
      expect(html, contains('id="tab-beranda"'));
      expect(html, contains('id="tab-riwayat"'));
      expect(html, contains('id="tab-utang"'));
      expect(html, contains('id="history-chart"'));
      expect(html, contains('id="collector-select"'));
      expect(html, contains('Semua pengepul (Total)'));
      expect(html, contains('id="debt-paid"'));
      expect(html, contains('id="debt-remaining"'));
      expect(html, contains('id="debt-due"'));

      // Live weighing via Supabase Realtime + offline last-received timestamp
      expect(html, contains('postgres_changes'));
      expect(html, contains('table: "nota"'));
      expect(html, contains('table: "timbangan"'));
      expect(html, contains('Sedang ditimbang'));
      expect(html, contains('belum dianggap sah'));
      expect(html, contains('Data terakhir diterima:'));
    });
  });
}
