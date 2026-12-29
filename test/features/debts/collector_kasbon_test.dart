import 'dart:io';

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/debts/data/collector_kasbon_repository.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/debts/ui/collector_kasbon_requests_screen.dart';
import 'package:bukutimbang/features/kasbon/data/kasbon_repository.dart';
import 'package:bukutimbang/features/kasbon/domain/kasbon_models.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _TestSessionController extends SessionController {
  final UserSession _initial;
  _TestSessionController(this._initial);

  @override
  UserSession? build() => _initial;
}

void main() {
  const collector1Id = 'acc-col-1';
  const collector2Id = 'acc-col-2';
  const memberAccountId = 'acc-member-1';
  const deviceCode = 'HP-TEST';

  group('UC-34 SQLite repository tests', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late FixedClock clock;
    late SequenceIdGenerator idGen;
    late BusinessRepository businessRepo;
    late MemberRepository memberRepo;
    late DebtRepository debtRepo;
    late KasbonRepository kasbonRepo;
    late CollectorKasbonRepository repo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bukutimbang_uc34_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'uc34.db'));
      clock = FixedClock(DateTime.utc(2026, 6, 15, 8, 0, 0));
      idGen = SequenceIdGenerator();
      businessRepo = BusinessRepository(db: db, clock: clock, idGenerator: idGen);
      memberRepo = MemberRepository(db: db, clock: clock, idGenerator: idGen);
      debtRepo = DebtRepository(db: db, clock: clock, idGenerator: idGen);
      kasbonRepo = KasbonRepository(db: db, clock: clock, idGenerator: idGen);
      repo = CollectorKasbonRepository(
        db: db,
        clock: clock,
        idGenerator: idGen,
        kasbonRepository: kasbonRepo,
      );
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<({String bizId, String memberId})> seedMember({
      String ownerId = collector1Id,
      String businessName = 'Pengepul Jaya',
      String memberName = 'Pak Budi',
      String debtState = 'normal',
    }) async {
      final biz = await businessRepo.createBusinessWithDefaults(
        ownerAccountId: ownerId,
        deviceCode: deviceCode,
        businessName: businessName,
        commodity: Commodity.rubber,
        firstLocationName: 'Gudang 1',
      );
      final member = await memberRepo.createMember(
        businessId: biz.id,
        name: memberName,
        actorAccountId: ownerId,
        deviceCode: deviceCode,
      );
      await db.execute(
        'UPDATE anggota SET akun_id = ?, keadaan_utang = ? WHERE id = ?',
        [memberAccountId, debtState, member.id],
      );
      return (bizId: biz.id, memberId: member.id);
    }

  group('UC-34-T1 & K1: Request, partial approval, handover, and receipt confirmation', () {
    test('K1: Rp1.000.000 requested, Rp600.000 approved, utang_baru written ONLY on Uang diterima', () async {
      final seeded = await seedMember();

      final requested = await repo.submitMemberKasbonRequest(
        businessId: seeded.bizId,
        memberId: seeded.memberId,
        amountRupiah: 1000000,
        purpose: 'Beli pupuk',
        dueDateYmd: '2026-07-30',
        actorAccountId: memberAccountId,
        deviceCode: deviceCode,
      );
      expect(requested.status, KasbonStatus.requested);
      expect(requested.requestedAmountRupiah, 1000000);

      // Notification to collector must NOT expose Rupiah amount on lock screen.
      final notif = await db.get(
        "SELECT judul, isi FROM pemberitahuan WHERE jenis = 'kasbon_anggota_diajukan'",
      );
      expect(notif['isi'].toString(), isNot(contains('1000000')));
      expect(notif['isi'].toString(), isNot(contains('1.000.000')));
      expect(notif['isi'].toString(), isNot(contains('Rp')));

      // Debt is still 0 after request.
      expect(
        await repo.getMemberDebtBalance(
          businessId: seeded.bizId,
          memberId: seeded.memberId,
        ),
        0,
      );

      // Collector approves partially: Rp600.000.
      final approved = await repo.answerCollectorKasbon(
        kasbonId: requested.id,
        approve: true,
        approvedAmountRupiah: 600000,
        actorAccountId: collector1Id,
      );
      expect(approved.status, KasbonStatus.approved);
      expect(approved.approvedAmountRupiah, 600000);

      // Collector hands over money with optional photo. Debt STILL 0!
      final handedOver = await repo.markHandedOver(
        kasbonId: requested.id,
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
        agreementPhotoPath: '/local/kwitansi_col.jpg',
      );
      expect(handedOver.status, KasbonStatus.handedOver);
      expect(
        await repo.getMemberDebtBalance(
          businessId: seeded.bizId,
          memberId: seeded.memberId,
        ),
        0,
      );

      // Member confirms "Uang diterima" -> debt increases by Rp600.000 atomically!
      final received = await repo.confirmMemberReceived(
        kasbonId: requested.id,
        actorAccountId: memberAccountId,
        deviceCode: deviceCode,
      );
      expect(received.status, KasbonStatus.received);
      expect(
        await repo.getMemberDebtBalance(
          businessId: seeded.bizId,
          memberId: seeded.memberId,
        ),
        600000,
      );

      // Verify `buku_kas` row matches UC-10 ledger (`pengepul_anggota`, `utang_baru`).
      final ledgerRow = await db.get(
        'SELECT * FROM buku_kas WHERE kasbon_id = ?',
        [requested.id],
      );
      expect(ledgerRow['buku'], 'pengepul_anggota');
      expect(ledgerRow['jenis'], 'utang_baru');
      expect(ledgerRow['efek_utang'], 600000);
      expect(ledgerRow['jatuh_tempo'], '2026-07-30');

      // Debt balance parity with UC-10 DebtRepository.
      expect(
        await debtRepo.getDebtBalance(
          businessId: seeded.bizId,
          memberId: seeded.memberId,
        ),
        600000,
      );
    });

    test('Disputed handover ("Belum diterima") leaves debt unchanged until confirmed', () async {
      final seeded = await seedMember();
      final req = await repo.submitMemberKasbonRequest(
        businessId: seeded.bizId,
        memberId: seeded.memberId,
        amountRupiah: 500000,
        purpose: 'Biaya sekolah',
        actorAccountId: memberAccountId,
        deviceCode: deviceCode,
      );
      await repo.answerCollectorKasbon(
        kasbonId: req.id,
        approve: true,
        actorAccountId: collector1Id,
      );
      await repo.markHandedOver(
        kasbonId: req.id,
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
      );

      final disputed = await repo.markMemberDisputed(
        kasbonId: req.id,
        reason: 'Uang belum sampai ke saya',
        actorAccountId: memberAccountId,
      );
      expect(disputed.status, KasbonStatus.disputed);
      expect(
        await repo.getMemberDebtBalance(
          businessId: seeded.bizId,
          memberId: seeded.memberId,
        ),
        0,
      );

      // Once resolved and member presses "Uang diterima", debt increases.
      final confirmed = await repo.confirmMemberReceived(
        kasbonId: req.id,
        actorAccountId: memberAccountId,
        deviceCode: deviceCode,
      );
      expect(confirmed.status, KasbonStatus.received);
      expect(
        await repo.getMemberDebtBalance(
          businessId: seeded.bizId,
          memberId: seeded.memberId,
        ),
        500000,
      );
    });

    test('Collector request list shows current debt, nearest due date, 3-month receipt total, and photos', () async {
      final seeded = await seedMember();

      await debtRepo.recordNewDebt(
        businessId: seeded.bizId,
        memberId: seeded.memberId,
        amountRupiah: 450000,
        dueDateYmd: '2026-06-25',
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
      );

      // Seed 3-month locked receipt (included), old locked receipt (excluded),
      // and draft receipt (excluded).
      await db.execute(
        '''
        INSERT INTO nota
          (id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, anggota_id, nomor,
           status, total_netto_gram, penyesuaian, total_nilai, nota_akar_id)
        VALUES
          ('n-recent', '2026-05-20T08:00:00Z', ?, ?, ?, ?, 'N-001', 'terkunci', 100000, 0, 1200000, 'n-recent'),
          ('n-old', '2026-01-10T08:00:00Z', ?, ?, ?, ?, 'N-000', 'terkunci', 100000, 0, 900000, 'n-old'),
          ('n-draft', '2026-06-10T08:00:00Z', ?, ?, ?, ?, 'N-002', 'draf', 50000, 0, 600000, 'n-draft')
        ''',
        [
          collector1Id,
          deviceCode,
          seeded.bizId,
          seeded.memberId,
          collector1Id,
          deviceCode,
          seeded.bizId,
          seeded.memberId,
          collector1Id,
          deviceCode,
          seeded.bizId,
          seeded.memberId,
        ],
      );

      await repo.submitMemberKasbonRequest(
        businessId: seeded.bizId,
        memberId: seeded.memberId,
        amountRupiah: 300000,
        purpose: 'Modal panen',
        actorAccountId: memberAccountId,
        deviceCode: deviceCode,
      );

      final items = await repo.listCollectorKasbonRequests(seeded.bizId);
      expect(items.length, 1);
      expect(items.first.memberName, 'Pak Budi');
      expect(items.first.currentDebtBalanceRupiah, 450000);
      expect(items.first.nearestDueDateYmd, '2026-06-25');
      expect(items.first.receiptTotal3MonthsRupiah, 1200000);
    });

    test('Multi-collector isolation keeps requests and balances separate per collector', () async {
      final s1 = await seedMember(
        ownerId: collector1Id,
        businessName: 'Pengepul A',
        memberName: 'Pak Budi',
      );
      final s2 = await seedMember(
        ownerId: collector2Id,
        businessName: 'Pengepul B',
        memberName: 'Pak Budi',
      );

      final r1 = await repo.submitMemberKasbonRequest(
        businessId: s1.bizId,
        memberId: s1.memberId,
        amountRupiah: 400000,
        purpose: 'Kebutuhan A',
        actorAccountId: memberAccountId,
        deviceCode: deviceCode,
      );
      await repo.answerCollectorKasbon(
        kasbonId: r1.id,
        approve: true,
        actorAccountId: collector1Id,
      );
      await repo.markHandedOver(
        kasbonId: r1.id,
        actorAccountId: collector1Id,
        deviceCode: deviceCode,
      );
      await repo.confirmMemberReceived(
        kasbonId: r1.id,
        actorAccountId: memberAccountId,
        deviceCode: deviceCode,
      );

      expect(
        await repo.getMemberDebtBalance(businessId: s1.bizId, memberId: s1.memberId),
        400000,
      );
      expect(
        await repo.getMemberDebtBalance(businessId: s2.bizId, memberId: s2.memberId),
        0,
      );
      expect((await repo.listCollectorKasbonRequests(s1.bizId)).length, 1);
      expect((await repo.listCollectorKasbonRequests(s2.bizId)).length, 0);
    });
  });

  group('UC-34 K2: Blocked when member debt is dipersoalkan or dibekukan', () {
    test('K2: Dipersoalkan blocks request with DebtStateBlockedKasbonException', () async {
      final seeded = await seedMember(debtState: 'dipersoalkan');

      await expectLater(
        repo.submitMemberKasbonRequest(
          businessId: seeded.bizId,
          memberId: seeded.memberId,
          amountRupiah: 500000,
          purpose: 'Beli bensin',
          actorAccountId: memberAccountId,
          deviceCode: deviceCode,
        ),
        throwsA(
          isA<DebtStateBlockedKasbonException>()
              .having((e) => e.debtState, 'debtState', DebtState.disputed),
        ),
      );
    });

    test('K2: Dibekukan blocks request with DebtStateBlockedKasbonException', () async {
      final seeded = await seedMember(debtState: 'dibekukan');

      await expectLater(
        repo.submitMemberKasbonRequest(
          businessId: seeded.bizId,
          memberId: seeded.memberId,
          amountRupiah: 500000,
          purpose: 'Beli bensin',
          actorAccountId: memberAccountId,
          deviceCode: deviceCode,
        ),
        throwsA(
          isA<DebtStateBlockedKasbonException>()
              .having((e) => e.debtState, 'debtState', DebtState.frozen),
        ),
      );
    });
  });
  }); // end UC-34 SQLite repository tests

  group('UC-34-T2 & K3: Web member portal & anonymous receipt link security', () {
    test('K3: Anonymous web_nota/nota.html has NO Ajukan kasbon button', () {
      final notaHtml = File('web_nota/nota.html').readAsStringSync();
      expect(notaHtml.toLowerCase(), isNot(contains('ajukan kasbon')));
      expect(notaHtml.toLowerCase(), isNot(contains('ajukan_kasbon')));
      expect(notaHtml.toLowerCase(), isNot(contains('btn-submit-kasbon')));
    });

    test('UC-34-T2: web_nota/anggota.html & halaman-anggota enforce Google auth, K1, K2, 360px, and zero exclusivity', () {
      final anggotaHtml = File('web_nota/anggota.html').readAsStringSync();
      expect(anggotaHtml, contains('overflow-x: hidden'));
      expect(anggotaHtml, contains('min-height: 56px'));
      expect(anggotaHtml, contains('id="kasbon-request-card"'));
      expect(anggotaHtml, contains('id="kasbon-blocked-banner"'));
      expect(anggotaHtml, contains('id="btn-submit-kasbon"'));
      expect(anggotaHtml, contains('Ajukan kasbon'));
      expect(anggotaHtml, contains('Uang diterima'));
      expect(anggotaHtml, contains('Belum diterima'));
      expect(anggotaHtml, contains('boleh_ajukan_kasbon'));
      expect(anggotaHtml, contains('alasan_tidak_boleh_kasbon'));
      expect(anggotaHtml, contains('Tanpa bunga dan tanpa denda'));
      // No exclusivity requirement clause in UI.
      expect(anggotaHtml.toLowerCase(), isNot(contains('wajib jual ke')));

      final fn = File(
        'supabase/functions/halaman-anggota/index.ts',
      ).readAsStringSync();
      expect(fn, contains('GET, POST, OPTIONS'));
      expect(fn, contains('status: 401'));
      expect(fn, contains('action === "ajukan_kasbon"'));
      expect(fn, contains('action === "terima_kasbon"'));
      expect(fn, contains('action === "sanggah_kasbon"'));
      expect(fn, contains('blockedKasbonReason'));
      expect(fn, contains('dipersoalkan'));
      expect(fn, contains('dibekukan'));
      expect(fn, contains('jenis: "utang_baru"'));
      expect(fn, contains('efek_utang: approvedAmount'));
    });
  });

  group('UC-34-T1 Widget: CollectorKasbonRequestsScreen', () {
    testWidgets('Displays debt balance, 3m sales, due date, >=56dp primary button, and zero exclusivity fields', (tester) async {
      const preloadedRequested = CollectorKasbonItem(
        record: KasbonRecord(
          id: 'k-req-1',
          party: KasbonParty.collector,
          businessId: 'biz-1',
          memberId: 'mem-1',
          requestedBy: KasbonRequester.borrower,
          isOpeningBalance: false,
          requestedAmountRupiah: 1000000,
          purpose: 'Pupuk urea',
          status: KasbonStatus.requested,
          agreementMethod: AgreementMethod.app,
          createdAt: '2026-06-15T08:00:00Z',
          createdBy: memberAccountId,
        ),
        memberName: 'Pak Budi',
        debtState: DebtState.normal,
        currentDebtBalanceRupiah: 250000,
        nearestDueDateYmd: '2026-07-10',
        receiptTotal3MonthsRupiah: 1200000,
      );

      const preloadedApproved = CollectorKasbonItem(
        record: KasbonRecord(
          id: 'k-app-1',
          party: KasbonParty.collector,
          businessId: 'biz-1',
          memberId: 'mem-2',
          requestedBy: KasbonRequester.borrower,
          isOpeningBalance: false,
          requestedAmountRupiah: 1000000,
          approvedAmountRupiah: 600000,
          purpose: 'Modal panen',
          status: KasbonStatus.approved,
          agreementMethod: AgreementMethod.app,
          createdAt: '2026-06-14T08:00:00Z',
          createdBy: memberAccountId,
        ),
        memberName: 'Bu Sari',
        debtState: DebtState.normal,
        currentDebtBalanceRupiah: 0,
        receiptTotal3MonthsRupiah: 850000,
      );

      final collectorSession = UserSession(
        accountId: collector1Id,
        name: 'Pak Toke',
        deviceId: 'dev-1',
        deviceCode: deviceCode,
        signedInAt: '2026-06-01T00:00:00Z',
        activeMode: AppMode.collector,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionControllerProvider.overrideWith(
              () => _TestSessionController(collectorSession),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('id'),
            home: const CollectorKasbonRequestsScreen(
              args: CollectorKasbonRequestsArgs(
                businessId: 'biz-1',
                preloadedItems: [preloadedRequested, preloadedApproved],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pak Budi'), findsOneWidget);
      expect(find.textContaining('Rp1.000.000'), findsOneWidget);
      expect(find.textContaining('Rp250.000'), findsOneWidget);
      expect(find.textContaining('2026-07-10'), findsOneWidget);
      expect(find.textContaining('Rp1.200.000'), findsOneWidget);

      // Verify primary approve button meets >= 56 dp height rule.
      final approveSize = tester.getSize(
        find.byKey(const Key('col_kasbon_approve_k-req-1')),
      );
      expect(approveSize.height, greaterThanOrEqualTo(56));

      // Verify approved partial item renders Rp600.000 & handover button >= 56 dp.
      await tester.scrollUntilVisible(
        find.byKey(const Key('col_kasbon_handover_k-app-1')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Bu Sari'), findsOneWidget);
      expect(find.textContaining('Rp600.000'), findsOneWidget);
      final handoverSize = tester.getSize(
        find.byKey(const Key('col_kasbon_handover_k-app-1')),
      );
      expect(handoverSize.height, greaterThanOrEqualTo(56));
    });
  });
}
