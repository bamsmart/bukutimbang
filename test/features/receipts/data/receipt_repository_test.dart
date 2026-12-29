import 'dart:io';
import 'dart:math';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_link.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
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
  late WeighingRepository weighingRepo;
  late ReceiptRepository receiptRepo;

  const actorId = 'acc-collector';
  const deviceCode = 'K7QD';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_uc09_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'uc09.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
    idGen = SequenceIdGenerator();
    businessRepo = BusinessRepository(db: db, clock: clock, idGenerator: idGen);
    memberRepo = MemberRepository(db: db, clock: clock, idGenerator: idGen);
    weighingRepo = WeighingRepository(db: db, clock: clock, idGenerator: idGen);
    receiptRepo = ReceiptRepository(db: db, clock: clock, idGenerator: idGen);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<({String businessId, String sessionId, String memberId, String qualityId, String draftId})>
  seedDraftReceipt() async {
    final biz = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet Makmur',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );
    final loc = (await businessRepo.listLocations(biz.id)).single;
    final qual = (await businessRepo.listQualities(biz.id)).single;
    final member = await memberRepo.createMember(
      businessId: biz.id,
      name: 'Pak Darto',
      whatsappNumber: '081234567890',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final session = await weighingRepo.openOrContinueSession(
      businessId: biz.id,
      locationId: loc.id,
      dateYmd: '2026-12-28',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final draft = await weighingRepo.createDraftReceipt(
      businessId: biz.id,
      sessionId: session.id,
      memberId: member.id,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    await weighingRepo.addWeighingItem(
      businessId: biz.id,
      receiptId: draft.id,
      qualityId: qual.id,
      brutoGram: 52400,
      deductions: const [
        DeductionInput(name: 'Air', method: DeductionMethod.percent, value: 500),
      ],
      pricePerKg: 14000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    await weighingRepo.addWeighingItem(
      businessId: biz.id,
      receiptId: draft.id,
      qualityId: qual.id,
      brutoGram: 47600,
      deductions: const [
        DeductionInput(name: 'Air', method: DeductionMethod.percent, value: 500),
      ],
      pricePerKg: 14000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    return (
      businessId: biz.id,
      sessionId: session.id,
      memberId: member.id,
      qualityId: qual.id,
      draftId: draft.id,
    );
  }

  test('UC-09-T1: mid-transaction failure rolls back BOTH nota and buku_kas', () async {
    final seed = await seedDraftReceipt();

    await expectLater(
      () => receiptRepo.lockReceipt(
        receiptId: seed.draftId,
        actorAccountId: actorId,
        deviceCode: deviceCode,
        onBeforeCommitForTest: () async {
          throw StateError('Simulated crash mid-lock');
        },
      ),
      throwsA(isA<StateError>()),
    );

    final afterFail = await weighingRepo.getReceiptById(seed.draftId);
    expect(afterFail!.status, ReceiptStatus.draft);
    expect(afterFail.number, isEmpty);
    expect(afterFail.lockedAt, isNull);

    final ledgerRows = await db.getAll('SELECT * FROM buku_kas');
    expect(ledgerRows, isEmpty);
  });

  test('UC-09-T1: locking is atomic and tapping lock twice only locks once', () async {
    final seed = await seedDraftReceipt();

    final firstLock = await receiptRepo.lockReceipt(
      receiptId: seed.draftId,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(firstLock.status, ReceiptStatus.locked);
    expect(firstLock.number, 'K7QD-0001');
    expect(firstLock.rootReceiptId, seed.draftId);
    expect(firstLock.totalNettoGram, 95000);
    expect(firstLock.totalValueRupiah, 1330000);
    expect(firstLock.lockedAt, isNotNull);

    // Calling lock a second time must be idempotent: same number, single ledger row.
    final secondLock = await receiptRepo.lockReceipt(
      receiptId: seed.draftId,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(secondLock.number, 'K7QD-0001');
    expect(secondLock.status, ReceiptStatus.locked);

    final ledgerRows = await db.getAll(
      "SELECT * FROM buku_kas WHERE jenis = 'nilai_panen'",
    );
    expect(ledgerRows, hasLength(1));
    expect(ledgerRows.single['jumlah'], 1330000);
    expect(ledgerRows.single['efek_panen'], 1330000);
    expect(ledgerRows.single['nota_akar_id'], seed.draftId);
  });

  test('UC-09 K1: locked receipt rejects weighing additions, edits, and deletion', () async {
    final seed = await seedDraftReceipt();
    await receiptRepo.lockReceipt(
      receiptId: seed.draftId,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    await expectLater(
      () => weighingRepo.addWeighingItem(
        businessId: seed.businessId,
        receiptId: seed.draftId,
        qualityId: seed.qualityId,
        brutoGram: 10000,
        deductions: const [],
        pricePerKg: 14000,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      ),
      throwsA(isA<ReceiptLockedException>()),
    );

    await expectLater(
      () => weighingRepo.updateDraftDetails(
        receiptId: seed.draftId,
        adjustmentRupiah: -5000,
        adjustmentNote: 'Ubah ilegal',
      ),
      throwsA(isA<ReceiptLockedException>()),
    );

    await expectLater(
      () => weighingRepo.deleteDraftReceipt(seed.draftId),
      throwsA(isA<ReceiptLockedException>()),
    );
  });

  test('UC-09-T4: share link stores ONLY SHA-256 hash, never raw token', () async {
    final seed = await seedDraftReceipt();
    await receiptRepo.lockReceipt(
      receiptId: seed.draftId,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final created = await receiptRepo.createShareLink(
      businessId: seed.businessId,
      receiptId: seed.draftId,
      actorAccountId: actorId,
      deviceCode: deviceCode,
      random: Random(7),
    );

    final rows = await db.getAll('SELECT * FROM tautan_nota');
    expect(rows, hasLength(1));
    final storedHash = rows.single['token_hash'] as String;
    expect(storedHash, hashReceiptToken(created.rawToken));
    expect(storedHash, isNot(equals(created.rawToken)));
    expect(rows.single.values.join('|'), isNot(contains(created.rawToken)));

    // 30-day expiry verified.
    final expiry = DateTime.parse(rows.single['kedaluwarsa_pada'] as String);
    expect(expiry.difference(clock.nowUtc()).inDays, 30);
  });

  test('UC-09 K3 & T8: dispute reason surfaces and collector reply preserves numbers', () async {
    final seed = await seedDraftReceipt();
    await receiptRepo.lockReceipt(
      receiptId: seed.draftId,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    final dispute = await receiptRepo.recordFeedback(
      businessId: seed.businessId,
      receiptId: seed.draftId,
      type: ReceiptFeedbackType.disputed,
      message: 'Karung kedua harusnya 48 kg',
      actorAccountId: 'acc-member',
      deviceCode: 'WEB0',
    );

    final beforeReply = await receiptRepo.getReceiptDetail(seed.draftId);
    expect(beforeReply!.feedbackStatus, ReceiptFeedbackStatus.disputed);
    expect(beforeReply.latestFeedback!.message, 'Karung kedua harusnya 48 kg');

    await receiptRepo.replyToDispute(
      feedbackId: dispute.id,
      replyText: 'Timbangan sudah dicek ulang bersama, memang 47,6 kg.',
    );

    final afterReply = await receiptRepo.getReceiptDetail(seed.draftId);
    expect(afterReply!.feedbackStatus, ReceiptFeedbackStatus.disputedReplied);
    expect(afterReply.latestFeedback!.message, 'Karung kedua harusnya 48 kg');
    expect(
      afterReply.latestFeedback!.reply,
      'Timbangan sudah dicek ulang bersama, memang 47,6 kg.',
    );
    expect(afterReply.receipt.totalValueRupiah, 1330000);
    expect(afterReply.receipt.totalNettoGram, 95000);

    final recent = await receiptRepo.listRecentReceiptsWithFeedback(
      businessId: seed.businessId,
    );
    expect(recent, hasLength(1));
    expect(recent.single.feedbackStatus, ReceiptFeedbackStatus.disputedReplied);
  });

  test('UC-09 K4 & T8: two consecutive corrections resolve latest and do not copy old Cocok', () async {
    final seed = await seedDraftReceipt();
    await receiptRepo.lockReceipt(
      receiptId: seed.draftId,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    // Original receipt answered "Cocok" by member.
    await receiptRepo.recordFeedback(
      businessId: seed.businessId,
      receiptId: seed.draftId,
      type: ReceiptFeedbackType.matched,
      actorAccountId: 'acc-member',
      deviceCode: 'WEB0',
    );

    // Correction #1 (`nota-corr-1`) replaces original receipt.
    await db.execute(
      '''
      INSERT INTO nota (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        bisnis_id, sesi_id, anggota_id, nomor, status,
        total_netto_gram, penyesuaian, total_nilai, nota_akar_id,
        mengoreksi_nota_id, alasan_koreksi, dikunci_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, 'K7QD-0002', 'dibatalkan', 94000, 0, 1316000, ?, ?, 'Salah potong', ?)
      ''',
      [
        'nota-corr-1',
        '2026-12-28T09:00:00Z',
        actorId,
        deviceCode,
        seed.businessId,
        seed.sessionId,
        seed.memberId,
        seed.draftId,
        seed.draftId,
        '2026-12-28T09:00:00Z',
      ],
    );

    // Correction #2 (`nota-corr-2`) replaces correction #1.
    await db.execute(
      '''
      INSERT INTO nota (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        bisnis_id, sesi_id, anggota_id, nomor, status,
        total_netto_gram, penyesuaian, total_nilai, nota_akar_id,
        mengoreksi_nota_id, alasan_koreksi, dikunci_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, 'K7QD-0003', 'terkunci', 96000, 0, 1344000, ?, ?, 'Perbaikan akhir', ?)
      ''',
      [
        'nota-corr-2',
        '2026-12-28T10:00:00Z',
        actorId,
        deviceCode,
        seed.businessId,
        seed.sessionId,
        seed.memberId,
        seed.draftId,
        'nota-corr-1',
        '2026-12-28T10:00:00Z',
      ],
    );

    final oldDetail = await receiptRepo.getReceiptDetail(seed.draftId);
    expect(oldDetail!.replacedByReceipt?.id, 'nota-corr-2');
    expect(oldDetail.replacedByReceipt?.number, 'K7QD-0003');

    final latestDetail = await receiptRepo.getReceiptDetail('nota-corr-2');
    expect(latestDetail!.feedbackStatus, ReceiptFeedbackStatus.none);
    expect(latestDetail.latestFeedback, isNull);
  });
}
