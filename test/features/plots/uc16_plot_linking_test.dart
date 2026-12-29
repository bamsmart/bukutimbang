import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/garden/ui/reject_plot_receipt_screen.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/plots/data/plot_receipt_repository.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/ed25519_verify.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_qr.dart';
import 'package:bukutimbang/features/plots/ui/plot_qr_screen.dart';
import 'package:bukutimbang/features/plots/ui/scan_plot_code_sheet.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_review_screen.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';

import '../../helpers/calculation_examples.dart';

class _FakePlotQrScanner implements PlotQrScanner {
  final String? qr;
  _FakePlotQrScanner(this.qr);

  @override
  Future<String?> scanQrCode() async => qr;
}

class _FakePlotReceiptRepo implements PlotReceiptRepository {
  bool hasHistory = false;
  String? rejectedId;
  String? rejectedReason;

  @override
  Future<bool> memberHasLinkedPlotHistory(String memberId) async => hasHistory;

  @override
  Future<List<PlotReceiptRecord>> listLinksForReceipt(String receiptId) async =>
      const [];

  @override
  Future<void> rejectPlotReceipt({
    required String plotReceiptId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    rejectedId = plotReceiptId;
    rejectedReason = reason;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeReceiptRepoForPrompt implements ReceiptRepository {
  ReceiptDetail detail;
  int lockCalls = 0;

  _FakeReceiptRepoForPrompt(this.detail);

  @override
  Future<ReceiptDetail?> getReceiptDetail(String receiptId) async => detail;

  @override
  Future<List<Receipt>> getReceiptChain(String receiptId) async => [
    detail.receipt,
  ];

  @override
  Future<Receipt> lockReceipt({
    required String receiptId,
    required String actorAccountId,
    required String deviceCode,
    Future<void> Function()? onBeforeCommitForTest,
  }) async {
    lockCalls++;
    final locked = Receipt(
      id: detail.receipt.id,
      businessId: detail.receipt.businessId,
      sessionId: detail.receipt.sessionId,
      memberId: detail.receipt.memberId,
      number: 'NT-20260512-COL1-002',
      status: ReceiptStatus.locked,
      totalNettoGram: detail.receipt.totalNettoGram,
      adjustmentRupiah: 0,
      totalValueRupiah: detail.receipt.totalValueRupiah,
      rootReceiptId: detail.receipt.id,
      createdAt: detail.receipt.createdAt,
      deviceCode: 'COL1',
      lockedAt: '2026-05-12T09:05:00Z',
    );
    detail = ReceiptDetail(
      receipt: locked,
      businessName: detail.businessName,
      locationName: detail.locationName,
      sessionDateYmd: detail.sessionDateYmd,
      memberName: detail.memberName,
      lines: detail.lines,
    );
    return locked;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBusinessRepoForPrompt implements BusinessRepository {
  @override
  Future<Business?> getBusinessById(String businessId) async => const Business(
    id: 'biz-1',
    name: 'UD Maju',
    commodity: Commodity.rubber,
    ownerAccountId: 'acc-col',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapApp(Widget child, {List<dynamic> overrides = const []}) {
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

void main() {
  group('UC-16-T1: Ed25519 & Signed QR offline verification', () {
    test('RFC 8032 §7.1 test vector 1 verifies correctly', () {
      // RFC 8032 TEST 1 (empty message)
      final seed = hexToBytes(
        '9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60',
      )!;
      final expectedPub =
          'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a';
      final expectedSig =
          'e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155'
          '5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b';

      final derivedPub = ed25519PublicKeyFromSeed(seed);
      expect(bytesToHex(derivedPub), expectedPub);

      final sig = ed25519Sign(seed: seed, message: Uint8List(0));
      expect(bytesToHex(sig), expectedSig);
      expect(
        ed25519Verify(
          publicKey: derivedPub,
          message: Uint8List(0),
          signature: sig,
        ),
        isTrue,
      );
    });

    test('valid QR passes offline; tampered payload or signature rejected', () {
      final serverSeed = hexToBytes(
        '4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb',
      )!;
      final publicKeyHex = bytesToHex(ed25519PublicKeyFromSeed(serverSeed));

      const payload = SignedPlotQrPayload(
        code: 'K7Q2M9AB',
        plotId: 'plot-1',
        tenancyId: 'garapan-1',
        plotName: 'Kebun Simpang',
        commodity: PlotCommodity.rubber,
        ownerShareBp: 5000,
        ownerAccountId: 'acc-owner',
        workerAccountId: 'acc-worker',
        issuedAtIso: '2026-05-10T08:00:00Z',
      );

      final signedQr = signPlotQrForTest(
        payload: payload,
        serverPrivateSeed: serverSeed,
      );

      // Valid verification offline
      final ok = verifySignedPlotQr(
        signedQr,
        publicKeyHex: publicKeyHex,
        expectedCommodity: PlotCommodity.rubber,
      );
      expect(ok.isValid, isTrue);
      expect(ok.payload!.plotName, 'Kebun Simpang');
      expect(ok.payload!.ownerShareBp, 5000);
      expect(ok.payload!.isSameParty('acc-owner'), isTrue);
      expect(ok.payload!.isSameParty('acc-other'), isFalse);

      // K2: Commodity mismatch rejected
      final mismatch = verifySignedPlotQr(
        signedQr,
        publicKeyHex: publicKeyHex,
        expectedCommodity: PlotCommodity.oilPalm,
      );
      expect(mismatch.isValid, isFalse);
      expect(mismatch.rejectionReason, PlotQrRejectionReason.commodityMismatch);

      // Tamper with payload (change bagian_pemilik_bp to 1000) -> rejected offline
      final parts = signedQr.split('.');
      final modifiedJson = Map<String, dynamic>.from(
        payload.toCanonicalJson(),
      )..['bagian_pemilik_bp'] = 1000;
      final tamperedB64 = base64Url
          .encode(utf8.encode(jsonEncode(modifiedJson)))
          .replaceAll('=', '');
      final tamperedQr = '${parts[0]}.$tamperedB64.${parts[2]}';
      final rejected = verifySignedPlotQr(
        tamperedQr,
        publicKeyHex: publicKeyHex,
      );
      expect(rejected.isValid, isFalse);
      expect(rejected.rejectionReason, PlotQrRejectionReason.invalidSignature);

      // Edge Function stores private key only in server env
      final fnSrc = File(
        'supabase/functions/terbitkan-kode/index.ts',
      ).readAsStringSync();
      expect(fnSrc, contains("Deno.env.get('QR_SIGNING_PRIVATE_KEY_HEX')"));
    });
  });

  group('UC-16-T3: R5 multi-plot allocation', () {
    test('passes all R5_dua_lahan vectors from docs/contoh-hitungan.json', () {
      final examples = CalculationExamples.load().group('R5_dua_lahan');
      for (final ex in examples) {
        final input = ex['masukan'] as Map<String, dynamic>;
        final expected = ex['hasil'] as Map<String, dynamic>;
        final totalNilai = input['total_nilai'] as int;
        final grams = (input['gram_per_lahan'] as List).cast<int>();
        final expectedValues = (expected['nilai_per_lahan'] as List).cast<int>();
        final totalNetto = grams.fold<int>(0, (s, g) => s + g);

        final allocated = allocateReceiptToPlots(
          totalNettoGram: totalNetto,
          totalValueRupiah: totalNilai,
          allocations: [
            for (var i = 0; i < grams.length; i++)
              PlotAllocationInput(
                plotId: 'plot-$i',
                tenancyId: 'tenancy-$i',
                plotName: 'Kebun $i',
                commodity: PlotCommodity.rubber,
                ownerShareBp: 5000,
                nettoGram: grams[i],
              ),
          ],
        );
        expect(
          allocated.map((a) => a.valueRupiah).toList(),
          expectedValues,
        );
      }
    });

    test('rejects when sum of plot kg does not match total netto', () {
      expect(
        () => allocateReceiptToPlots(
          totalNettoGram: 95000,
          totalValueRupiah: 1330000,
          allocations: const [
            PlotAllocationInput(
              plotId: 'p1',
              tenancyId: 't1',
              plotName: 'Kebun 1',
              commodity: PlotCommodity.rubber,
              ownerShareBp: 5000,
              nettoGram: 50000,
            ),
            PlotAllocationInput(
              plotId: 'p2',
              tenancyId: 't2',
              plotName: 'Kebun 2',
              commodity: PlotCommodity.rubber,
              ownerShareBp: 5000,
              nettoGram: 40000,
            ),
          ],
        ),
        throwsArgumentError,
      );
    });
  });

  group('UC-16-T4, T5, T7: Repository transactions & acceptance criteria', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late FixedClock clock;
    late SequenceIdGenerator idGen;
    late BusinessRepository businessRepo;
    late MemberRepository memberRepo;
    late WeighingRepository weighingRepo;
    late ReceiptRepository receiptRepo;
    late PaymentRepository paymentRepo;
    late PlotRepository plotRepo;
    late PlotReceiptRepository plotReceiptRepo;

    const collectorAcc = 'acc-collector';
    const ownerAcc = 'acc-owner';
    const workerAcc = 'acc-worker';
    const devCode = 'COL1';

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bt_uc16_test_');
      db = await openLocalDatabase(path: '${tempDir.path}/uc16.sqlite');
      clock = FixedClock(DateTime.utc(2026, 5, 12, 9, 0, 0));
      idGen = SequenceIdGenerator();
      businessRepo = BusinessRepository(
        db: db,
        idGenerator: idGen,
        clock: clock,
      );
      memberRepo = MemberRepository(db: db, idGenerator: idGen, clock: clock);
      weighingRepo = WeighingRepository(
        db: db,
        idGenerator: idGen,
        clock: clock,
      );
      receiptRepo = ReceiptRepository(
        db: db,
        clock: clock,
        idGenerator: idGen,
      );
      paymentRepo = PaymentRepository(
        db: db,
        clock: clock,
        idGenerator: idGen,
      );
      plotRepo = PlotRepository(db: db, idGenerator: idGen, clock: clock);
      plotReceiptRepo = PlotReceiptRepository(
        db: db,
        idGenerator: idGen,
        clock: clock,
      );
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<({String businessId, String sessionId, String memberId, String qualityId})>
    seedCollector(Commodity commodity) async {
      final business = await businessRepo.createBusinessWithDefaults(
        ownerAccountId: collectorAcc,
        deviceCode: devCode,
        businessName: 'UD Maju',
        commodity: commodity,
        firstLocationName: 'Gudang Utama',
        defaultQualityName: 'Bagus',
      );
      final locations = await businessRepo.listLocations(business.id);
      final qualities = await businessRepo.listQualities(business.id);
      final member = await memberRepo.createMember(
        businessId: business.id,
        name: 'Pak Budi',
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      final session = await weighingRepo.openOrContinueSession(
        businessId: business.id,
        locationId: locations.first.id,
        dateYmd: '2026-05-12',
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      return (
        businessId: business.id,
        sessionId: session.id,
        memberId: member.id,
        qualityId: qualities.first.id,
      );
    }

    Future<String> createDraftReceipt({
      required String businessId,
      required String sessionId,
      required String memberId,
      required String qualityId,
      required int nettoGram,
      required int pricePerKg,
    }) async {
      final draft = await weighingRepo.createDraftReceipt(
        businessId: businessId,
        sessionId: sessionId,
        memberId: memberId,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      await weighingRepo.addWeighingItem(
        businessId: businessId,
        receiptId: draft.id,
        qualityId: qualityId,
        brutoGram: nettoGram,
        taraGram: 0,
        sackCount: 0,
        deductions: const [],
        roundingGram: 0,
        pricePerKg: pricePerKg,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      return draft.id;
    }

    test('K1 & UC-16-T4: single transaction writes nota_lahan & bagian_pemilik (Rp665.000 each)', () async {
      final c = await seedCollector(Commodity.rubber);
      final plotReg = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: ownerAcc,
        ownerName: 'Bu Sari',
        deviceCode: 'OWN1',
        plotName: 'Kebun Simpang',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Pak Budi',
        ownerShareBp: 5000,
      );

      final draftId = await createDraftReceipt(
        businessId: c.businessId,
        sessionId: c.sessionId,
        memberId: c.memberId,
        qualityId: c.qualityId,
        nettoGram: 95000,
        pricePerKg: 14000,
      );

      // Verify rollback atomicity first: throwing before commit rolls back BOTH nota and nota_lahan.
      await expectLater(
        () => receiptRepo.lockReceiptWithPlots(
          receiptId: draftId,
          actorAccountId: collectorAcc,
          deviceCode: devCode,
          plotAllocations: [
            PlotAllocationInput(
              plotId: plotReg.plot.id,
              tenancyId: plotReg.tenancy.id,
              plotName: plotReg.plot.name,
              commodity: PlotCommodity.rubber,
              ownerShareBp: 5000,
              nettoGram: 95000,
            ),
          ],
          onBeforeCommitForTest: () async => throw StateError('simulated crash'),
        ),
        throwsStateError,
      );
      expect(await plotReceiptRepo.listLinksForReceipt(draftId), isEmpty);

      // Now commit cleanly.
      final locked = await receiptRepo.lockReceiptWithPlots(
        receiptId: draftId,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
        plotAllocations: [
          PlotAllocationInput(
            plotId: plotReg.plot.id,
            tenancyId: plotReg.tenancy.id,
            plotName: plotReg.plot.name,
            commodity: PlotCommodity.rubber,
            ownerShareBp: 5000,
            nettoGram: 95000,
          ),
        ],
      );
      expect(locked.status, ReceiptStatus.locked);
      expect(locked.totalValueRupiah, 1330000);

      final links = await plotReceiptRepo.listLinksForReceipt(draftId);
      expect(links, hasLength(1));
      expect(links.first.ownerShareRupiah, 665000);
      expect(links.first.workerShareRupiah, 665000);
      expect(links.first.sourceLabel, 'dari_pengepul');
      expect(links.first.linkedRetroactively, isFalse);

      final shareRow = await db.getOptional(
        "SELECT * FROM buku_kas WHERE nota_lahan_id = ? AND jenis = 'bagian_pemilik'",
        [links.first.id],
      );
      expect(shareRow, isNotNull);
      expect(shareRow!['efek_bagian'], 665000);
      expect(shareRow['buku'], 'penggarap_pemilik');
    });

    test('K2: rubber plot scanned in oil palm business is rejected; receipt still locks without link', () async {
      final c = await seedCollector(Commodity.rubber);
      // Simulate oil palm collector business in DB for K2 verification.
      await db.execute(
        "UPDATE bisnis SET komoditas = 'sawit' WHERE id = ?",
        [c.businessId],
      );
      final draftId = await createDraftReceipt(
        businessId: c.businessId,
        sessionId: c.sessionId,
        memberId: c.memberId,
        qualityId: c.qualityId,
        nettoGram: 100000,
        pricePerKg: 2600,
      );

      await expectLater(
        () => receiptRepo.lockReceiptWithPlots(
          receiptId: draftId,
          actorAccountId: collectorAcc,
          deviceCode: devCode,
          plotAllocations: const [
            PlotAllocationInput(
              plotId: 'plot-rubber',
              tenancyId: 'tenancy-rubber',
              plotName: 'Kebun Karet',
              commodity: PlotCommodity.rubber,
              ownerShareBp: 5000,
              nettoGram: 100000,
            ),
          ],
        ),
        throwsA(isA<PlotCommodityMismatchException>()),
      );

      // Receipt remains lockable without linking.
      final locked = await receiptRepo.lockReceipt(
        receiptId: draftId,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      expect(locked.status, ReceiptStatus.locked);
      expect(await plotReceiptRepo.listLinksForReceipt(draftId), isEmpty);
    });

    test('K3: 60 kg + 35 kg across two plots splits Rp1.330.000 into Rp840.000 and Rp490.000', () async {
      final c = await seedCollector(Commodity.rubber);
      final draftId = await createDraftReceipt(
        businessId: c.businessId,
        sessionId: c.sessionId,
        memberId: c.memberId,
        qualityId: c.qualityId,
        nettoGram: 95000,
        pricePerKg: 14000,
      );

      await receiptRepo.lockReceiptWithPlots(
        receiptId: draftId,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
        plotAllocations: const [
          PlotAllocationInput(
            plotId: 'p1',
            tenancyId: 't1',
            plotName: 'Kebun A',
            commodity: PlotCommodity.rubber,
            ownerShareBp: 5000,
            nettoGram: 60000,
          ),
          PlotAllocationInput(
            plotId: 'p2',
            tenancyId: 't2',
            plotName: 'Kebun B',
            commodity: PlotCommodity.rubber,
            ownerShareBp: 5000,
            nettoGram: 35000,
          ),
        ],
      );

      final links = await plotReceiptRepo.listLinksForReceipt(draftId);
      expect(links, hasLength(2));
      expect(links[0].valueRupiah, 840000);
      expect(links[0].ownerShareRupiah, 420000);
      expect(links[1].valueRupiah, 490000);
      expect(links[1].ownerShareRupiah, 245000);
    });

    test('K4 & UC-16-T7: retroactive link on paid receipt, debt-deducted receipt, and cancelled receipt', () async {
      final c = await seedCollector(Commodity.rubber);

      // 1. Paid receipt (K4): Rp1.330.000 paid in full, then linked retroactively.
      final paidReceiptId = await createDraftReceipt(
        businessId: c.businessId,
        sessionId: c.sessionId,
        memberId: c.memberId,
        qualityId: c.qualityId,
        nettoGram: 95000,
        pricePerKg: 14000,
      );
      await receiptRepo.lockReceipt(
        receiptId: paidReceiptId,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      await paymentRepo.payReceipt(
        receiptId: paidReceiptId,
        cashOrTransferRupiah: 1330000,
        debtDeductionRupiah: 0,
        cashSource: LedgerSource.cash,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );

      final beforePayments = await db.getAll(
        "SELECT id, jenis, jumlah FROM buku_kas WHERE nota_akar_id = ? AND buku = 'pengepul_anggota'",
        [paidReceiptId],
      );

      final retroPaid = await plotReceiptRepo.linkLockedReceiptToPlots(
        receiptId: paidReceiptId,
        plotAllocations: const [
          PlotAllocationInput(
            plotId: 'p1',
            tenancyId: 't1',
            plotName: 'Kebun Simpang',
            commodity: PlotCommodity.rubber,
            ownerShareBp: 5000,
            nettoGram: 95000,
          ),
        ],
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      expect(retroPaid.totalOwnerShareRupiah, 665000);
      expect(retroPaid.createdPlotReceipts.first.linkedRetroactively, isTrue);
      expect(retroPaid.debtDeductionExceededWorkerShare, isFalse);

      // Prior payment rows are completely untouched.
      final afterPayments = await db.getAll(
        "SELECT id, jenis, jumlah FROM buku_kas WHERE nota_akar_id = ? AND buku = 'pengepul_anggota'",
        [paidReceiptId],
      );
      expect(afterPayments, equals(beforePayments));

      // 2. Receipt where prior debt deduction (Rp1.000.000) exceeded worker share (Rp665.000).
      final debtReceiptId = await createDraftReceipt(
        businessId: c.businessId,
        sessionId: c.sessionId,
        memberId: c.memberId,
        qualityId: c.qualityId,
        nettoGram: 95000,
        pricePerKg: 14000,
      );
      await receiptRepo.lockReceipt(
        receiptId: debtReceiptId,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      // Add Rp1.000.000 debt then pay with Rp1.000.000 debt deduction before linking.
      await db.writeTransaction((tx) async {
        await const CashLedger().writeEntry(
          tx,
          id: idGen.nextId(),
          createdAt: clock.nowIsoUtc(),
          createdBy: collectorAcc,
          deviceCode: devCode,
          book: LedgerBook.collectorMember,
          type: LedgerEntryType.newDebt,
          amount: 1000000,
          source: LedgerSource.cash,
          businessId: c.businessId,
          memberId: c.memberId,
        );
      });
      await paymentRepo.payReceipt(
        receiptId: debtReceiptId,
        cashOrTransferRupiah: 330000,
        debtDeductionRupiah: 1000000,
        cashSource: LedgerSource.cash,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );

      final retroDebt = await plotReceiptRepo.linkLockedReceiptToPlots(
        receiptId: debtReceiptId,
        plotAllocations: const [
          PlotAllocationInput(
            plotId: 'p1',
            tenancyId: 't1',
            plotName: 'Kebun Simpang',
            commodity: PlotCommodity.rubber,
            ownerShareBp: 5000,
            nettoGram: 95000,
          ),
        ],
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      expect(retroDebt.totalOwnerShareRupiah, 665000);
      expect(retroDebt.debtDeductionExceededWorkerShare, isTrue);
      expect(retroDebt.debtExcessRupiah, 335000);

      // 3. Cancelled receipt is rejected.
      final cancelReceiptId = await createDraftReceipt(
        businessId: c.businessId,
        sessionId: c.sessionId,
        memberId: c.memberId,
        qualityId: c.qualityId,
        nettoGram: 50000,
        pricePerKg: 14000,
      );
      await receiptRepo.lockReceipt(
        receiptId: cancelReceiptId,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      await receiptRepo.cancelReceiptOnly(
        receiptId: cancelReceiptId,
        reason: 'Salah orang',
        actorAccountId: collectorAcc,
        deviceCode: devCode,
      );
      await expectLater(
        () => plotReceiptRepo.linkLockedReceiptToPlots(
          receiptId: cancelReceiptId,
          plotAllocations: const [
            PlotAllocationInput(
              plotId: 'p1',
              tenancyId: 't1',
              plotName: 'Kebun Simpang',
              commodity: PlotCommodity.rubber,
              ownerShareBp: 5000,
              nettoGram: 50000,
            ),
          ],
          actorAccountId: collectorAcc,
          deviceCode: devCode,
        ),
        throwsA(isA<InvalidReceiptForPlotLinkException>()),
      );
    });

    test('UC-16-T5: worker rejecting nota_lahan excludes it from totals and reverses bagian_pemilik', () async {
      final c = await seedCollector(Commodity.rubber);
      final draftId = await createDraftReceipt(
        businessId: c.businessId,
        sessionId: c.sessionId,
        memberId: c.memberId,
        qualityId: c.qualityId,
        nettoGram: 95000,
        pricePerKg: 14000,
      );
      await receiptRepo.lockReceiptWithPlots(
        receiptId: draftId,
        actorAccountId: collectorAcc,
        deviceCode: devCode,
        plotAllocations: const [
          PlotAllocationInput(
            plotId: 'p1',
            tenancyId: 't1',
            plotName: 'Kebun Simpang',
            commodity: PlotCommodity.rubber,
            ownerShareBp: 5000,
            nettoGram: 95000,
          ),
        ],
      );
      final link = (await plotReceiptRepo.listLinksForReceipt(draftId)).first;

      await plotReceiptRepo.rejectPlotReceipt(
        plotReceiptId: link.id,
        reason: 'Ini getah kebun tetangga',
        actorAccountId: workerAcc,
        deviceCode: 'WRK1',
      );

      final updated = (await plotReceiptRepo.listLinksForReceipt(draftId)).first;
      expect(updated.rejectedByWorkerAt, isNotNull);
      expect(updated.isActiveForTotals, isFalse);

      final balance = await db.get(
        'SELECT COALESCE(SUM(efek_bagian), 0) AS saldo FROM buku_kas WHERE nota_lahan_id = ?',
        [link.id],
      );
      expect(balance['saldo'], 0);

      final checkRow = await db.getOptional(
        "SELECT * FROM pemeriksaan WHERE nota_lahan_id = ? AND jenis = 'ditolak_penggarap'",
        [link.id],
      );
      expect(checkRow, isNotNull);
      expect(checkRow!['penjelasan'], 'Ini getah kebun tetangga');
    });
  });

  group('UC-16-T2, T5 UI & UC-16-T6 SQL migration', () {
    testWidgets('PlotQrScreen shows plot name and readable code', (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          const PlotQrScreen(
            args: PlotQrScreenArgs(
              plotName: 'Kebun Simpang',
              plotCode: 'K7Q2M9AB',
            ),
          ),
        ),
      );
      expect(find.text('Kebun Simpang'), findsOneWidget);
      expect(find.text('K7Q2M9AB'), findsOneWidget);
    });

    testWidgets('ScanPlotCodeSheet hides percentage and supports offline signed QR', (tester) async {
      final serverSeed = hexToBytes(
        '4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb',
      )!;
      final publicKeyHex = bytesToHex(ed25519PublicKeyFromSeed(serverSeed));
      final signedQr = signPlotQrForTest(
        payload: const SignedPlotQrPayload(
          code: 'K7Q2M9AB',
          plotId: 'plot-1',
          tenancyId: 'garapan-1',
          plotName: 'Kebun Simpang',
          commodity: PlotCommodity.rubber,
          ownerShareBp: 5000,
          ownerAccountId: 'acc-collector', // same party!
          issuedAtIso: '2026-05-12T09:00:00Z',
        ),
        serverPrivateSeed: serverSeed,
      );

      await tester.pumpWidget(
        _wrapApp(
          const ScanPlotCodeSheet(
            businessCommodity: PlotCommodity.rubber,
            totalNettoGram: 95000,
            totalValueRupiah: 1330000,
            collectorAccountId: 'acc-collector',
          ),
          overrides: [
            plotQrScannerProvider.overrideWithValue(_FakePlotQrScanner(signedQr)),
            plotQrPublicKeyHexProvider.overrideWithValue(publicKeyHex),
          ],
        ),
      );

      await tester.tap(find.byKey(const Key('scan_plot_qr_camera_button')));
      await tester.pumpAndSettle();

      // Shows plot name, same-party badge, and debt cap (Rp665.000), NEVER "50%"!
      expect(find.text('Kebun Simpang'), findsOneWidget);
      expect(find.text('Pihak yang sama'), findsOneWidget);
      expect(find.textContaining('Rp665.000'), findsOneWidget);
      expect(find.textContaining('50%'), findsNothing);
    });

    testWidgets('ReceiptReviewScreen prompts "Dari kebun mana?" when member has prior plot link', (tester) async {
      final draft = const Receipt(
        id: 'r-2',
        businessId: 'biz-1',
        sessionId: 's-1',
        memberId: 'm-1',
        number: '',
        status: ReceiptStatus.draft,
        totalNettoGram: 40000,
        adjustmentRupiah: 0,
        totalValueRupiah: 560000,
        rootReceiptId: 'r-2',
        createdAt: '2026-05-12T09:00:00Z',
        deviceCode: 'COL1',
      );
      final detail = ReceiptDetail(
        receipt: draft,
        businessName: 'UD Maju',
        locationName: 'Gudang',
        sessionDateYmd: '2026-05-12',
        memberName: 'Pak Budi',
        lines: const [
          ReceiptWeighingLine(
            qualityName: 'Bagus',
            item: WeighingItem(
              id: 'w-1',
              businessId: 'biz-1',
              receiptId: 'r-2',
              sequence: 1,
              qualityId: 'q-1',
              brutoGram: 40000,
              taraGram: 0,
              sackCount: 0,
              deductionGram: 0,
              nettoGram: 40000,
              pricePerKg: 14000,
              valueRupiah: 560000,
              deductions: [],
            ),
          ),
        ],
      );
      final fakeReceiptRepo = _FakeReceiptRepoForPrompt(detail);
      final fakePlotRepo = _FakePlotReceiptRepo()..hasHistory = true;
      final fakeBizRepo = _FakeBusinessRepoForPrompt();

      const userSession = UserSession(
        accountId: 'acc-col',
        deviceId: 'dev-1',
        deviceCode: 'COL1',
        name: 'Pengepul',
        activeMode: AppMode.collector,
        consentVersion: '1',
        signedInAt: '2026-05-12T08:00:00Z',
      );

      await tester.pumpWidget(
        _wrapApp(
          const ReceiptReviewScreen(receiptId: 'r-2'),
          overrides: [
            businessRepositoryProvider.overrideWithValue(fakeBizRepo),
            receiptRepositoryProvider.overrideWithValue(fakeReceiptRepo),
            plotReceiptRepositoryProvider.overrideWithValue(fakePlotRepo),
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: userSession),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('lock_receipt_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('lock_receipt_button')));
      await tester.pumpAndSettle();

      // Prompt "Dari kebun mana?" appears with both choices!
      expect(find.text('Dari kebun mana?'), findsOneWidget);
      expect(find.byKey(const Key('plot_origin_not_share_button')), findsOneWidget);
      expect(find.byKey(const Key('plot_origin_scan_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('plot_origin_not_share_button')));
      await tester.pumpAndSettle();

      expect(fakeReceiptRepo.lockCalls, 1);
    });

    testWidgets('RejectPlotReceiptScreen rejects a plot receipt', (tester) async {
      final fakePlotRepo = _FakePlotReceiptRepo();
      const userSession = UserSession(
        accountId: 'acc-worker',
        deviceId: 'dev-w',
        deviceCode: 'WRK1',
        name: 'Penggarap',
        activeMode: AppMode.worker,
        consentVersion: '1',
        signedInAt: '2026-05-12T08:00:00Z',
      );

      await tester.pumpWidget(
        _wrapApp(
          const RejectPlotReceiptScreen(plotReceiptId: 'nl-1'),
          overrides: [
            plotReceiptRepositoryProvider.overrideWithValue(fakePlotRepo),
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: userSession),
            ),
          ],
        ),
      );
      await tester.enterText(
        find.byKey(const Key('reject_plot_receipt_reason_field')),
        'Bukan getah kebun ini',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('reject_plot_receipt_submit_button')));
      await tester.pumpAndSettle();

      expect(fakePlotRepo.rejectedId, 'nl-1');
      expect(fakePlotRepo.rejectedReason, 'Bukan getah kebun ini');
    });

    test('UC-16-T6: SQL migration enforces dead code, stopped tenancy, commodity, stale QR rule, and insert-only collector RLS', () {
      final sql = File(
        'supabase/migrations/20261229000009_uc16_plot_receipt_validation.sql',
      ).readAsStringSync();

      expect(sql, contains('validasi_nota_lahan_pengepul'));
      expect(sql, contains('kode_mati'));
      expect(sql, contains('garapan_berhenti'));
      expect(sql, contains('komoditas_tidak_cocok'));
      expect(sql, contains('aturan_qr_usang'));
      expect(sql, contains('hitung_bagian_pemilik_r4'));
      expect(sql, contains('FOR INSERT'));
      expect(sql, isNot(contains('nota_lahan_select_from_collector')));
    });
  });
}
