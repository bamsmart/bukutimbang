import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/verification/data/external_verification_repository.dart';
import 'package:bukutimbang/features/verification/domain/external_verification_policy.dart';
import 'package:bukutimbang/features/verification/ui/external_verification_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _SpyWhatsappLauncher implements WhatsappLauncher {
  final List<({String? number, String message})> calls = [];

  @override
  Future<bool> openInvite({
    String? whatsappNumber,
    required String message,
  }) async {
    calls.add((number: whatsappNumber, message: message));
    return true;
  }
}

class _FakeVerificationRepository implements ExternalVerificationRepository {
  final Set<String> approvedPhones = {};
  final List<ExternalReceiptVerificationItem> items;

  _FakeVerificationRepository({required this.items});

  @override
  Future<ApprovedCollectorPhone> approveCollectorPhone({
    required String plotId,
    required String collectorName,
    required String whatsappNumber,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final norm = normalizeCollectorPhone(whatsappNumber);
    approvedPhones.add(norm);
    return ApprovedCollectorPhone(
      plotId: plotId,
      normalizedPhone: norm,
      displayPhone: whatsappNumber,
      collectorName: collectorName,
      approvedByAccountId: actorAccountId,
      approvedAtIso: '2026-12-29T08:00:00Z',
    );
  }

  @override
  Future<({ExternalVerificationLink link, String rawToken, String verificationUrl})>
      prepareVerificationRequest({
    required String plotId,
    required String plotReceiptId,
    required String collectorPhone,
    required String actorAccountId,
    String deviceCode = '',
    String webBaseUrl = 'https://nota.bukutimbang.id/pembenaran.html',
  }) async {
    const policy = ExternalVerificationPolicy();
    return policy.issueLink(
      linkId: 'link-1',
      plotId: plotId,
      plotReceiptId: plotReceiptId,
      collectorPhone: collectorPhone,
      isPlotOwner: true,
      phoneIsApproved: true,
      nowUtc: DateTime.utc(2026, 12, 29, 8),
      rawTokenOverride: 'tok_test_123456',
      webBaseUrl: webBaseUrl,
    );
  }

  @override
  Future<List<ExternalReceiptVerificationItem>> listExternalReceipts(
    String plotId,
  ) async =>
      items;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const policy = ExternalVerificationPolicy();

  group('UC-29-T1/T2/T3: ExternalVerificationPolicy domain rules', () {
    final issuedAt = DateTime.utc(2026, 12, 20, 8, 0, 0);

    test('UC-29-T1 & K2: worker cannot approve phone, create, or view link', () {
      expect(policy.canApprovePhone(isPlotOwner: false), isFalse);
      expect(policy.canApprovePhone(isPlotOwner: true), isTrue);
      expect(policy.canViewVerificationLink(isPlotOwner: false), isFalse);
      expect(policy.canViewVerificationLink(isPlotOwner: true), isTrue);
      expect(
        policy.canRequestVerification(
          isPlotOwner: true,
          phoneIsApproved: false,
          collectorPhone: '08123456789',
        ),
        isFalse,
      );
      expect(
        policy.canRequestVerification(
          isPlotOwner: true,
          phoneIsApproved: true,
          collectorPhone: '08123456789',
        ),
        isTrue,
      );

      expect(
        () => policy.issueLink(
          linkId: 'l-1',
          plotId: 'plot-1',
          plotReceiptId: 'nl-1',
          collectorPhone: '08123456789',
          isPlotOwner: false,
          phoneIsApproved: true,
          nowUtc: issuedAt,
        ),
        throwsA(isA<ExternalVerificationUnauthorizedException>()),
      );
    });

    test('UC-29-T2: link valid within 7 days, expired at day 7, revoked, and single-use', () {
      final issued = policy.issueLink(
        linkId: 'l-1',
        plotId: 'plot-1',
        plotReceiptId: 'nl-1',
        collectorPhone: '08123456789',
        isPlotOwner: true,
        phoneIsApproved: true,
        nowUtc: issuedAt,
        rawTokenOverride: 'raw-token-abc',
      );
      final link = issued.link;

      // Valid before 7 days
      expect(
        policy.evaluateLinkStatus(
          link,
          nowUtc: issuedAt.add(const Duration(days: 6, hours: 23)),
        ),
        VerificationLinkStatus.valid,
      );

      // Expired at 7 days
      expect(
        policy.evaluateLinkStatus(
          link,
          nowUtc: issuedAt.add(const Duration(days: 7)),
        ),
        VerificationLinkStatus.expired,
      );

      // Revoked
      final revoked = ExternalVerificationLink(
        id: link.id,
        plotId: link.plotId,
        plotReceiptId: link.plotReceiptId,
        collectorPhone: link.collectorPhone,
        tokenHash: link.tokenHash,
        createdAtUtc: link.createdAtUtc,
        expiresAtUtc: link.expiresAtUtc,
        revokedAtUtc: issuedAt.add(const Duration(hours: 1)),
      );
      expect(
        policy.evaluateLinkStatus(
          revoked,
          nowUtc: issuedAt.add(const Duration(hours: 2)),
        ),
        VerificationLinkStatus.revoked,
      );

      // Used (second use rejected)
      final used = ExternalVerificationLink(
        id: link.id,
        plotId: link.plotId,
        plotReceiptId: link.plotReceiptId,
        collectorPhone: link.collectorPhone,
        tokenHash: link.tokenHash,
        createdAtUtc: link.createdAtUtc,
        expiresAtUtc: link.expiresAtUtc,
        usedAtUtc: issuedAt.add(const Duration(minutes: 30)),
      );
      expect(
        policy.evaluateLinkStatus(
          used,
          nowUtc: issuedAt.add(const Duration(hours: 1)),
        ),
        VerificationLinkStatus.used,
      );
      expect(
        () => policy.applyAnswer(
          link: used,
          response: const VerificationResponseInput(
            answer: VerificationAnswer.correct,
          ),
          nowUtc: issuedAt.add(const Duration(hours: 1)),
        ),
        throwsA(isA<ExternalVerificationValidationException>()),
      );
    });

    test('UC-29-T3 & K1: Benar -> dibenarkan_pengepul; Salah -> pemeriksaan & dicatat_sendiri', () {
      final issued = policy.issueLink(
        linkId: 'l-2',
        plotId: 'plot-1',
        plotReceiptId: 'nl-1',
        collectorPhone: '08123456789',
        isPlotOwner: true,
        phoneIsApproved: true,
        nowUtc: issuedAt,
      );

      final ok = policy.applyAnswer(
        link: issued.link,
        response: const VerificationResponseInput(
          answer: VerificationAnswer.correct,
        ),
        nowUtc: issuedAt.add(const Duration(hours: 2)),
      );
      expect(ok.resultingSourceLabel, 'dibenarkan_pengepul');
      expect(ok.createInspection, isFalse);

      // Salah without numbers/note is rejected
      expect(
        () => policy.applyAnswer(
          link: issued.link,
          response: const VerificationResponseInput(
            answer: VerificationAnswer.wrong,
          ),
          nowUtc: issuedAt.add(const Duration(hours: 2)),
        ),
        throwsA(isA<ExternalVerificationValidationException>()),
      );

      // Salah with corrected figures creates pemeriksaan and keeps dicatat_sendiri
      final wrong = policy.applyAnswer(
        link: issued.link,
        response: const VerificationResponseInput(
          answer: VerificationAnswer.wrong,
          correctedNettoGram: 120000,
          correctedTotalRupiah: 1680000,
          note: 'Timbangan sebenarnya 120 kg',
        ),
        nowUtc: issuedAt.add(const Duration(hours: 2)),
      );
      expect(wrong.resultingSourceLabel, 'dicatat_sendiri');
      expect(wrong.createInspection, isTrue);
      expect(wrong.inspectionKind, 'sanggahan_pengepul_luar');
      expect(wrong.inspectionMessage, contains('120000 gram'));
      expect(wrong.inspectionMessage, contains('Rp1680000'));
    });
  });

  group('UC-29 SQLite repository integration', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late ExternalVerificationRepository repo;
    final now = DateTime.utc(2026, 12, 29, 8, 0, 0);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('uc29_test_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'uc29.db'));
      repo = ExternalVerificationRepository(db, now: () => now);

      await db.writeTransaction((tx) async {
        await tx.execute(
          '''
          INSERT INTO lahan
            (id, dibuat_pada, dibuat_oleh, kode_hp, pemilik_akun_id, nama,
             komoditas, luas_m2, tahun_tanam, sudah_menghasilkan,
             batas_hari_kosong, batas_hari_setor, status)
          VALUES ('plot-1', '2026-01-01T00:00:00Z', 'owner-1', 'HP01',
                  'owner-1', 'Kebun Utara', 'karet', 20000, 2018, 1, 14, 7, 'aktif')
          ''',
        );
        await tx.execute(
          '''
          INSERT INTO nota_luar
            (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
             nama_pengepul, nomor_wa_pengepul, tanggal, bruto_gram,
             potongan_gram, netto_gram, harga_per_kg, total_di_nota)
          VALUES ('luar-1', '2026-12-28T08:00:00Z', 'worker-1', 'HP02',
                  'plot-1', 'garap-1', 'Pengepul Budi', '081234567890',
                  '2026-12-28', 105000, 5000, 100000, 14000, 1400000)
          ''',
        );
        await tx.execute(
          '''
          INSERT INTO nota_lahan
            (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
             nota_luar_id, tanggal, nama_pengepul, bruto_gram, potongan_gram,
             netto_gram, harga_per_kg, nilai, bagian_pemilik, bagian_penggarap,
             label_sumber)
          VALUES ('nl-1', '2026-12-28T08:00:00Z', 'worker-1', 'HP02',
                  'plot-1', 'garap-1', 'luar-1', '2026-12-28', 'Pengepul Budi',
                  105000, 5000, 100000, 14000, 1400000, 700000, 700000,
                  'dicatat_sendiri')
          ''',
        );
      });
    });

    tearDown(() async {
      await db.close();
      await tempDir.delete(recursive: true);
    });

    test('UC-29-T1: worker is rejected from approving collector phone; owner succeeds', () async {
      await expectLater(
        repo.approveCollectorPhone(
          plotId: 'plot-1',
          collectorName: 'Pengepul Budi',
          whatsappNumber: '081234567890',
          actorAccountId: 'worker-1',
          deviceCode: 'HP02',
        ),
        throwsA(isA<ExternalVerificationUnauthorizedException>()),
      );
      expect(await repo.listApprovedPhones('plot-1'), isEmpty);

      // Unapproved phone cannot request verification yet
      await expectLater(
        repo.prepareVerificationRequest(
          plotId: 'plot-1',
          plotReceiptId: 'nl-1',
          collectorPhone: '081234567890',
          actorAccountId: 'owner-1',
        ),
        throwsA(isA<ExternalVerificationValidationException>()),
      );

      // Owner approves phone -> succeeds
      await repo.approveCollectorPhone(
        plotId: 'plot-1',
        collectorName: 'Pengepul Budi',
        whatsappNumber: '081234567890',
        actorAccountId: 'owner-1',
        deviceCode: 'HP01',
      );
      expect(
        await repo.isPhoneApproved(
          plotId: 'plot-1',
          whatsappNumber: '+62 812-3456-7890',
        ),
        isTrue,
      );

      // Worker still cannot prepare verification link (K2)
      await expectLater(
        repo.prepareVerificationRequest(
          plotId: 'plot-1',
          plotReceiptId: 'nl-1',
          collectorPhone: '081234567890',
          actorAccountId: 'worker-1',
        ),
        throwsA(isA<ExternalVerificationUnauthorizedException>()),
      );

      // Owner prepares link -> valid
      final issued = await repo.prepareVerificationRequest(
        plotId: 'plot-1',
        plotReceiptId: 'nl-1',
        collectorPhone: '081234567890',
        actorAccountId: 'owner-1',
      );
      expect(issued.verificationUrl, contains('pembenaran.html?token='));

      // K1: Benar updates nota_lahan.label_sumber -> dibenarkan_pengepul
      await repo.applyVerificationAnswerLocal(
        link: issued.link,
        response: const VerificationResponseInput(
          answer: VerificationAnswer.correct,
        ),
        actorAccountId: 'owner-1',
        deviceCode: 'HP01',
      );
      final afterOk = await repo.listExternalReceipts('plot-1');
      expect(afterOk.single.sourceLabel, 'dibenarkan_pengepul');
      expect(afterOk.single.isConfirmedByCollector, isTrue);
    });

    test('UC-29-T3: Salah keeps dicatat_sendiri and creates pemeriksaan row', () async {
      await repo.approveCollectorPhone(
        plotId: 'plot-1',
        collectorName: 'Pengepul Budi',
        whatsappNumber: '081234567890',
        actorAccountId: 'owner-1',
        deviceCode: 'HP01',
      );
      final issued = await repo.prepareVerificationRequest(
        plotId: 'plot-1',
        plotReceiptId: 'nl-1',
        collectorPhone: '081234567890',
        actorAccountId: 'owner-1',
      );

      await repo.applyVerificationAnswerLocal(
        link: issued.link,
        response: const VerificationResponseInput(
          answer: VerificationAnswer.wrong,
          correctedTotalRupiah: 1300000,
          note: 'Harga sebenarnya Rp13.000/kg',
        ),
        actorAccountId: 'owner-1',
        deviceCode: 'HP01',
      );

      final receipt = await repo.listExternalReceipts('plot-1');
      expect(receipt.single.sourceLabel, 'dicatat_sendiri');

      final inspections = await db.getAll(
        'SELECT jenis, pesan FROM pemeriksaan WHERE nota_lahan_id = ?',
        ['nl-1'],
      );
      expect(inspections, hasLength(1));
      expect(inspections.single['jenis'], 'sanggahan_pengepul_luar');
      expect(inspections.single['pesan'], contains('Rp1300000'));
    });
  });

  group('UC-29 widget tests (K1, K2, disclaimer, disabled before contact)', () {
    Widget wrap(Widget child, {required List<dynamic> overrides}) {
      return ProviderScope(
        overrides: overrides.cast(),
        child: MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
      );
    }

    testWidgets('K2: worker sees NO verification link or request buttons', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const ExternalVerificationScreen(
            args: ExternalVerificationScreenArgs(
              plotId: 'plot-1',
              isPlotOwner: false,
            ),
          ),
          overrides: const [],
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('external_verification_worker_blocked_screen')),
        findsOneWidget,
      );
      expect(find.textContaining('Minta pembenaran'), findsNothing);
      expect(find.textContaining('pembenaran.html'), findsNothing);
    });

    testWidgets(
      'Owner sees disclaimer & phone number, button disabled until contacted, then opens WA (K1)',
      (tester) async {
        final spyWa = _SpyWhatsappLauncher();
        final fakeRepo = _FakeVerificationRepository(
          items: const [
            ExternalReceiptVerificationItem(
              plotReceiptId: 'nl-1',
              plotId: 'plot-1',
              tenancyId: 'garap-1',
              dateYmd: '2026-12-28',
              collectorName: 'Pengepul Budi',
              collectorWhatsapp: '081234567890',
              nettoGram: 100000,
              pricePerKg: 14000,
              totalRupiah: 1400000,
              sourceLabel: 'dicatat_sendiri',
              phoneApprovedByOwner: false,
            ),
            ExternalReceiptVerificationItem(
              plotReceiptId: 'nl-2',
              plotId: 'plot-1',
              tenancyId: 'garap-1',
              dateYmd: '2026-12-27',
              collectorName: 'Pengepul Ani',
              collectorWhatsapp: '081299998888',
              nettoGram: 80000,
              pricePerKg: 14000,
              totalRupiah: 1120000,
              sourceLabel: 'dibenarkan_pengepul',
              phoneApprovedByOwner: true,
            ),
          ],
        );

        await tester.pumpWidget(
          wrap(
            ExternalVerificationScreen(
              args: ExternalVerificationScreenArgs(
                plotId: 'plot-1',
                isPlotOwner: true,
                preloadedItems: fakeRepo.items,
              ),
            ),
            overrides: [
              externalVerificationRepositoryProvider.overrideWithValue(
                fakeRepo,
              ),
              whatsappLauncherProvider.overrideWithValue(spyWa),
              sessionControllerProvider.overrideWith(
                () => SessionController(
                  initialSession: const UserSession(
                    accountId: 'owner-1',
                    name: 'Pemilik',
                    deviceId: 'dev-1',
                    deviceCode: 'HP01',
                    signedInAt: '2026-12-01T00:00:00Z',
                    activeMode: AppMode.owner,
                  ),
                ),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        // Disclaimer and collector phone number are shown
        expect(
          find.textContaining(
            'Aplikasi tidak bisa memastikan siapa yang menekan tombol',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('081234567890'), findsOneWidget);

        // K1 labels shown
        expect(find.text('Dicatat sendiri'), findsOneWidget);
        expect(find.text('Dibenarkan pengepul'), findsOneWidget);

        // Request button for unapproved phone is disabled
        final reqBtnBefore = tester.widget<FilledButton>(
          find.byKey(const Key('verify_ext_request_nl-1')),
        );
        expect(reqBtnBefore.onPressed, isNull);

        // Mark phone as contacted ("Sudah saya hubungi")
        await tester.tap(
          find.byKey(const Key('verify_ext_mark_contacted_nl-1')),
        );
        await tester.pumpAndSettle();

        // Now request button is enabled -> tap opens WA from owner's phone
        final reqBtnAfter = tester.widget<FilledButton>(
          find.byKey(const Key('verify_ext_request_nl-1')),
        );
        expect(reqBtnAfter.onPressed, isNotNull);

        await tester.tap(find.byKey(const Key('verify_ext_request_nl-1')));
        await tester.pumpAndSettle();

        expect(spyWa.calls, hasLength(1));
        expect(spyWa.calls.single.number, '081234567890');
        expect(
          spyWa.calls.single.message,
          contains('pembenaran.html?token=tok_test_123456'),
        );
      },
    );
  });
}
