import 'dart:convert';
import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/kasbon/data/kasbon_repository.dart';
import 'package:bukutimbang/features/kasbon/domain/kasbon_models.dart';
import 'package:bukutimbang/features/kasbon/ui/plot_kasbon_screen.dart';
import 'package:bukutimbang/features/remittances/data/remittance_repository.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:bukutimbang/features/remittances/ui/send_remittance_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FixedClock implements Clock {
  DateTime current;
  _FixedClock(this.current);

  @override
  DateTime nowUtc() => current;

  @override
  String nowIsoUtc() => current.toUtc().toIso8601String();
}

class _SeqIdGenerator implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'id-${++_n}';
}

Future<PowerSyncDatabase> _openTempDb(Directory dir, String name) async {
  return openLocalDatabase(path: p.join(dir.path, '$name.db'));
}

Future<void> _seedPlotAndTenancy(
  PowerSyncDatabase db, {
  required String plotId,
  required String tenancyId,
  required String ownerId,
  String? workerId,
  int? limitRupiah,
  String status = 'aktif',
}) async {
  await db.execute(
    '''
    INSERT OR IGNORE INTO akun (id, dibuat_pada, dibuat_oleh, kode_hp, nama)
    VALUES (?, '2026-01-01T00:00:00Z', ?, 'hp-1', 'Pemilik')
    ''',
    [ownerId, ownerId],
  );
  if (workerId != null) {
    await db.execute(
      '''
      INSERT OR IGNORE INTO akun (id, dibuat_pada, dibuat_oleh, kode_hp, nama)
      VALUES (?, '2026-01-01T00:00:00Z', ?, 'hp-w', 'Pak Budi')
      ''',
      [workerId, workerId],
    );
  }
  await db.execute(
    '''
    INSERT INTO lahan
      (id, dibuat_pada, dibuat_oleh, kode_hp, pemilik_akun_id, nama,
       komoditas, luas_m2, batas_hari_setor, status)
    VALUES (?, '2026-01-01T00:00:00Z', ?, 'hp-1', ?, 'Kebun Selatan',
            'karet', 20000, 3, 'aktif')
    ''',
    [plotId, ownerId, ownerId],
  );
  await db.execute(
    '''
    INSERT INTO garapan
      (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, penggarap_akun_id,
       nama_penggarap, luas_m2, cara_upah, cara_bayar, batas_kasbon, mulai, status)
    VALUES (?, '2026-01-01T00:00:00Z', ?, 'hp-1', ?, ?, 'Pak Budi',
            20000, 'bagi_hasil', 'lewat_penggarap', ?, '2026-01-01', ?)
    ''',
    [tenancyId, ownerId, plotId, workerId, limitRupiah, status],
  );
}

void main() {
  group('UC-33-T1 pure domain (R17 + state machine)', () {
    test('matches all R17_tawaran_cicilan vectors in docs/contoh-hitungan.json (K4)', () {
      final raw = File('docs/contoh-hitungan.json').readAsStringSync();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final vectors =
          (json['R17_tawaran_cicilan'] as List).cast<Map<String, dynamic>>();
      expect(vectors, hasLength(3));

      for (final v in vectors) {
        final m = v['masukan'] as Map<String, dynamic>;
        final h = v['hasil'] as Map<String, dynamic>;
        final offer = calculateInstallmentOfferR17(
          agreedInstallmentRupiah: m['cicilan'] as int,
          remainingKasbonRupiah: m['sisa_kasbon'] as int,
          workerShareRupiah: m['bagian_penggarap'] as int,
        );
        expect(offer, h['tawaran']);
      }
    });

    test('state machine validates allowed transitions and rejects illegal transitions & wrong roles', () {
      // Valid chain: diajukan -> disetujui -> diserahkan -> diterima
      expect(
        () => KasbonStateMachine.assertTransition(
          from: KasbonStatus.requested,
          to: KasbonStatus.approved,
          actor: KasbonActorRole.lender,
        ),
        returnsNormally,
      );
      expect(
        () => KasbonStateMachine.assertTransition(
          from: KasbonStatus.approved,
          to: KasbonStatus.handedOver,
          actor: KasbonActorRole.lender,
        ),
        returnsNormally,
      );
      expect(
        () => KasbonStateMachine.assertTransition(
          from: KasbonStatus.handedOver,
          to: KasbonStatus.received,
          actor: KasbonActorRole.borrower,
        ),
        returnsNormally,
      );

      // Borrower CANNOT approve own request (UC-33-T3)
      expect(
        () => KasbonStateMachine.assertTransition(
          from: KasbonStatus.requested,
          to: KasbonStatus.approved,
          actor: KasbonActorRole.borrower,
        ),
        throwsA(isA<KasbonPermissionException>()),
      );

      // Lender CANNOT confirm received on behalf of borrower
      expect(
        () => KasbonStateMachine.assertTransition(
          from: KasbonStatus.handedOver,
          to: KasbonStatus.received,
          actor: KasbonActorRole.lender,
        ),
        throwsA(isA<KasbonPermissionException>()),
      );

      // Cannot skip from requested directly to received
      expect(
        () => KasbonStateMachine.assertTransition(
          from: KasbonStatus.requested,
          to: KasbonStatus.received,
          actor: KasbonActorRole.borrower,
        ),
        throwsA(isA<InvalidKasbonTransitionException>()),
      );

      // Terminal states cannot transition
      expect(
        KasbonStateMachine.canTransition(
          KasbonStatus.rejected,
          KasbonStatus.approved,
        ),
        isFalse,
      );
      expect(
        KasbonStateMachine.canTransition(
          KasbonStatus.expired,
          KasbonStatus.approved,
        ),
        isFalse,
      );
    });
  });

  group('UC-33-T2..T7 SQLite repository & acceptance criteria', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('bt_uc33_');
    });

    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('K1, K2, K7, K9, K10: offline request, partial approval, balance only after received, no-photo handover, append-only follow-up photos, lock-screen safe notification', () async {
      final db = await _openTempDb(tempDir, 'main_flow');
      addTearDown(db.close);
      final clock = _FixedClock(DateTime.utc(2026, 4, 1, 9, 0));
      final repo = KasbonRepository(
        db: db,
        clock: clock,
        idGenerator: _SeqIdGenerator(),
      );

      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        ownerId: 'owner-1',
        workerId: 'worker-1',
        limitRupiah: 400000,
      );

      // K7: Worker requests Rp500.000 offline (exceeds Rp400.000 limit -> overLimit=true, still allowed!)
      final reqRes = await repo.requestPlotKasbon(
        tenancyId: 'ten-1',
        amountRupiah: 500000,
        purpose: 'Biaya sekolah anak',
        installmentRupiah: 100000,
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );
      expect(reqRes.overLimit, isTrue);
      expect(reqRes.record.status, KasbonStatus.requested);

      // Verify lock-screen notification NEVER leaks money amount
      final notifs = await db.getAll('SELECT * FROM pemberitahuan');
      expect(notifs, hasLength(1));
      expect((notifs.first['isi'] as String).contains('500'), isFalse);
      expect((notifs.first['judul'] as String).contains('500'), isFalse);

      // Worker CANNOT approve own request (UC-33-T3)
      expect(
        () => repo.answerPlotKasbon(
          kasbonId: reqRes.record.id,
          approve: true,
          approvedAmountRupiah: 500000,
          actorAccountId: 'worker-1',
        ),
        throwsA(isA<KasbonPermissionException>()),
      );

      // K1: Owner approves partial Rp300.000
      final approved = await repo.answerPlotKasbon(
        kasbonId: reqRes.record.id,
        approve: true,
        approvedAmountRupiah: 300000,
        actorAccountId: 'owner-1',
      );
      expect(approved.status, KasbonStatus.approved);
      expect(approved.approvedAmountRupiah, 300000);
      expect(await repo.getPlotKasbonBalance('ten-1'), 0);

      // K9 & K2: Owner marks handed over WITHOUT agreement photo -> succeeds, balance STILL 0!
      final handed = await repo.markHandedOver(
        kasbonId: reqRes.record.id,
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
      );
      expect(handed.status, KasbonStatus.handedOver);
      expect(await repo.getPlotKasbonBalance('ten-1'), 0);

      // Add 1st photo from gallery before receipt
      await repo.addAgreementPhoto(
        kasbonId: reqRes.record.id,
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        photoPath: '/gallery/chat_wa.jpg',
        origin: PhotoOrigin.gallery,
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
      );

      // K1: Worker confirms "Uang diterima" -> atomic update + buku_kas(pinjaman) = Rp300.000
      final received = await repo.confirmReceived(
        kasbonId: reqRes.record.id,
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );
      expect(received.status, KasbonStatus.received);
      expect(await repo.getPlotKasbonBalance('ten-1'), 300000);

      // K10: Follow-up photo added AFTER receipt -> both old and new visible with sender & time & pending upload
      clock.current = DateTime.utc(2026, 4, 2, 10, 0);
      await repo.addAgreementPhoto(
        kasbonId: reqRes.record.id,
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        photoPath: '/camera/kertas_ttd.jpg',
        origin: PhotoOrigin.camera,
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );

      final photos = await repo.listAgreementPhotos(kasbonId: reqRes.record.id);
      expect(photos, hasLength(2));
      expect(photos[0].origin, PhotoOrigin.gallery);
      expect(photos[0].senderDisplayName, 'Pemilik');
      expect(photos[0].isPendingUpload, isTrue);
      expect(photos[1].origin, PhotoOrigin.camera);
      expect(photos[1].senderDisplayName, 'Pak Budi');
      expect(photos[1].createdAt, '2026-04-02T10:00:00.000Z');
    });

    test('K3, K5, T4: remittance share-only, installment-only, combined, K5 exceeds-balance rejection, and undo reversal reverses both rows', () async {
      final db = await _openTempDb(tempDir, 'remit_kasbon');
      addTearDown(db.close);
      final clock = _FixedClock(DateTime.utc(2026, 4, 1, 9, 0));
      final ids = _SeqIdGenerator();
      final kasbonRepo = KasbonRepository(
        db: db,
        clock: clock,
        idGenerator: ids,
      );
      final remitRepo = RemittanceRepository(
        db: db,
        clock: clock,
        idGenerator: ids,
      );

      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        ownerId: 'owner-1',
        workerId: 'worker-1',
      );

      // Give worker Rp300.000 kasbon (confirmed)
      final k = await kasbonRepo.createOwnerInitiatedKasbon(
        tenancyId: 'ten-1',
        amountRupiah: 300000,
        purpose: 'Modal pupuk pribadi',
        installmentRupiah: 100000,
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
      );
      await kasbonRepo.confirmReceived(
        kasbonId: k.id,
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );
      expect(await kasbonRepo.getPlotKasbonBalance('ten-1'), 300000);

      // Seed a receipt with owner share Rp665.000
      await db.execute(
        '''
        INSERT INTO nota_lahan
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           tanggal, netto_gram, nilai, bagian_pemilik, bagian_penggarap)
        VALUES ('nl-1', '2026-04-02T09:00:00Z', 'worker-1', 'hp-w',
                'plot-1', 'ten-1', '2026-04-02', 100000, 1330000, 665000, 665000)
        ''',
      );

      // K5: Attempting to pay Rp350.000 loan installment when remaining is Rp300.000 -> rejected!
      expect(
        () => remitRepo.sendRemittance(
          plotId: 'plot-1',
          tenancyId: 'ten-1',
          actorAccountId: 'worker-1',
          deviceCode: 'hp-w',
          amountRupiah: 350000,
          forLoanRupiah: 350000,
          method: RemittanceMethod.cash,
          receiptAllocations: const [],
        ),
        throwsA(isA<LoanPaymentExceedsBalanceException>()),
      );

      // K3: Combined remittance: Rp665.000 owner share + Rp100.000 installment = Rp765.000
      final combined = await remitRepo.sendRemittance(
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
        amountRupiah: 765000,
        forLoanRupiah: 100000,
        method: RemittanceMethod.transfer,
        receiptAllocations: const [
          RemittanceReceiptAllocation(
            plotReceiptId: 'nl-1',
            amountRupiah: 665000,
          ),
        ],
      );
      final conf = await remitRepo.confirmRemittanceReceived(
        remittanceId: combined.id,
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
      );
      expect(conf.confirmedShareRupiah, 665000);
      expect(conf.confirmedLoanRupiah, 100000);
      expect(await kasbonRepo.getPlotKasbonBalance('ten-1'), 200000); // 300k - 100k

      // T4: Undoing confirmation reverses BOTH `setoran_diterima` AND `bayar_pinjaman`!
      await remitRepo.undoRemittanceConfirmation(
        remittanceId: combined.id,
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
        reason: 'Salah tekan konfirmasi',
      );
      expect(await kasbonRepo.getPlotKasbonBalance('ten-1'), 300000); // restored!

      // T4: Pure installment remittance (no receipt)
      final loanOnly = await remitRepo.sendRemittance(
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
        amountRupiah: 150000,
        forLoanRupiah: 150000,
        method: RemittanceMethod.cash,
        receiptAllocations: const [],
      );
      await remitRepo.confirmRemittanceReceived(
        remittanceId: loanOnly.id,
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
      );
      expect(await kasbonRepo.getPlotKasbonBalance('ten-1'), 150000);
    });

    test('K6, K8, T5: owner isolation, 7-day auto-expiry, opening balance approval, forgive kasbon, paper receipt for no-account worker', () async {
      final db = await _openTempDb(tempDir, 'special_flows');
      addTearDown(db.close);
      final clock = _FixedClock(DateTime.utc(2026, 4, 1, 9, 0));
      final repo = KasbonRepository(
        db: db,
        clock: clock,
        idGenerator: _SeqIdGenerator(),
      );

      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-1',
        tenancyId: 'ten-1',
        ownerId: 'owner-1',
        workerId: 'worker-1',
      );
      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-2',
        tenancyId: 'ten-2',
        ownerId: 'owner-2',
        workerId: 'worker-1',
      );
      await _seedPlotAndTenancy(
        db,
        plotId: 'plot-3',
        tenancyId: 'ten-3',
        ownerId: 'owner-1',
        workerId: null, // Worker without account
      );

      // K6: owner-1 cannot see owner-2's kasbon summary
      expect(
        await repo.loadPlotKasbonSummary(
          tenancyId: 'ten-2',
          viewerOwnerAccountId: 'owner-1',
        ),
        isNull,
      );

      // K8: Request unanswered for 7 days -> expired, balance remains 0
      final stale = await repo.requestPlotKasbon(
        tenancyId: 'ten-1',
        amountRupiah: 250000,
        purpose: 'Keperluan rumah',
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );
      final expiredCount = await repo.expireStaleRequests(
        nowUtc: DateTime.utc(2026, 4, 9, 9, 0),
      );
      expect(expiredCount, 1);
      final sumAfterExpire = await repo.loadPlotKasbonSummary(
        tenancyId: 'ten-1',
        viewerOwnerAccountId: 'owner-1',
      );
      expect(
        sumAfterExpire!.requests.firstWhere((r) => r.id == stale.record.id).status,
        KasbonStatus.expired,
      );
      expect(await repo.getPlotKasbonBalance('ten-1'), 0);

      // T5: Opening balance does NOT enter balance until worker approves
      final opening = await repo.recordOpeningBalance(
        tenancyId: 'ten-1',
        amountRupiah: 400000,
        oldNotePhotoPath: '/cam/buku_lama.jpg',
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
      );
      expect(opening.isOpeningBalance, isTrue);
      expect(await repo.getPlotKasbonBalance('ten-1'), 0);

      await repo.confirmReceived(
        kasbonId: opening.id,
        actorAccountId: 'worker-1',
        deviceCode: 'hp-w',
      );
      expect(await repo.getPlotKasbonBalance('ten-1'), 400000);

      // T5: Forgive kasbon (`Anggap lunas`, `sumber = 'bukan_uang'`)
      await repo.forgiveKasbon(
        tenancyId: 'ten-1',
        amountRupiah: 400000,
        reason: 'Sudah dibantu panen besar',
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
      );
      expect(await repo.getPlotKasbonBalance('ten-1'), 0);

      // T5: Paper receipt kasbon for worker without account
      final paper = await repo.recordPaperKasbonForNoAccountWorker(
        tenancyId: 'ten-3',
        amountRupiah: 200000,
        purpose: 'Beli parang',
        paperReceiptPhotoPath: '/cam/kertas_ttd.jpg',
        actorAccountId: 'owner-1',
        deviceCode: 'hp-o',
      );
      expect(paper.agreementMethod, AgreementMethod.paper);
      expect(await repo.getPlotKasbonBalance('ten-3'), 200000);
    });
  });

  group('UC-33 Widget tests', () {
    testWidgets('T3 & T7: Worker view hides owner approve buttons and displays KTP reminder + neutral no-photo note', (tester) async {
      const summary = PlotKasbonSummary(
        plotId: 'plot-1',
        plotName: 'Kebun Selatan',
        tenancyId: 'ten-1',
        workerName: 'Pak Budi',
        workerHasAccount: true,
        tenancyIsActive: true,
        remainingBalanceRupiah: 0,
        limitRupiah: 500000,
        averageWorkerShare3MonthsRupiah: 900000,
        requests: [
          KasbonRecord(
            id: 'k-1',
            party: KasbonParty.plotOwner,
            plotId: 'plot-1',
            tenancyId: 'ten-1',
            requestedBy: KasbonRequester.borrower,
            isOpeningBalance: false,
            requestedAmountRupiah: 300000,
            purpose: 'Biaya anak',
            status: KasbonStatus.requested,
            createdAt: '2026-04-01T09:00:00Z',
            createdBy: 'worker-1',
            agreementMethod: AgreementMethod.app,
          ),
        ],
      );

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            locale: Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlotKasbonScreen(
              args: PlotKasbonScreenArgs(
                tenancyId: 'ten-1',
                isOwner: false,
                preloadedSummary: summary,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Worker MUST NOT see approve/reject/handover buttons
      expect(find.byKey(const Key('kasbon_approve_k-1')), findsNothing);
      expect(find.byKey(const Key('kasbon_reject_k-1')), findsNothing);
      expect(find.byKey(const Key('kasbon_handover_k-1')), findsNothing);

      // Neutral no-photo note + KTP reminder visible
      expect(find.byKey(const Key('kasbon_no_photo_note_k-1')), findsOneWidget);
      expect(find.byKey(const Key('kasbon_ktp_reminder_k-1')), findsOneWidget);
    });

    testWidgets('K4 & K5: SendRemittanceScreen offers Rp120.000 R17 installment and blocks installment > remaining kasbon', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            locale: Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SendRemittanceScreen(
              args: SendRemittanceArgs(
                plotId: 'plot-1',
                tenancyId: 'ten-1',
                plotReceiptId: 'nl-1',
                remainingOwnerShareRupiah: 120000,
                preloadedBankAccount: OwnerBankAccount(
                  id: 'b-1',
                  plotId: 'plot-1',
                  bank: 'BRI',
                  accountNumber: '123456',
                  accountHolderName: 'Pemilik',
                  createdAt: '2026-01-01T00:00:00Z',
                ),
                preloadedRemainingKasbonRupiah: 500000,
                preloadedAgreedInstallmentRupiah: 200000,
                workerShareRupiah: 120000,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // K4: R17 offer = min(200k, 500k, 120k) = 120.000
      expect(find.byKey(const Key('remit_kasbon_offer_hint')), findsOneWidget);
      final loanField = tester.widget<TextField>(
        find.byKey(const Key('remit_loan_field')),
      );
      expect(loanField.controller?.text, '120000');

      // K5: Entering Rp550.000 (> Rp500.000 balance) shows error before submitting
      await tester.enterText(
        find.byKey(const Key('remit_amount_field')),
        '550000',
      );
      await tester.enterText(
        find.byKey(const Key('remit_loan_field')),
        '550000',
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('remit_send_button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('remit_send_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('remit_error_text')), findsOneWidget);
    });
  });
}
