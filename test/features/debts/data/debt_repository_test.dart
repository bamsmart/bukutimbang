import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/debts/domain/debt_models.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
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

  const actorId = 'acc-collector';
  const deviceCode = 'K7QD';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_uc10_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'uc10.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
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

  Future<({String businessId, String memberId})> seedMember() async {
    final biz = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );
    final member = await memberRepo.createMember(
      businessId: biz.id,
      name: 'Pak Darto',
      whatsappNumber: '081234567890',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    return (businessId: biz.id, memberId: member.id);
  }

  test('UC-10-T1 & K1: debt Rp500.000 minus installment Rp200.000 equals Rp300.000 via SQL SUM', () async {
    final seed = await seedMember();

    await debtRepo.recordNewDebt(
      businessId: seed.businessId,
      memberId: seed.memberId,
      amountRupiah: 500000,
      dueDateYmd: '2027-01-15',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(
      await debtRepo.getDebtBalance(
        businessId: seed.businessId,
        memberId: seed.memberId,
      ),
      500000,
    );

    await debtRepo.recordInstallment(
      businessId: seed.businessId,
      memberId: seed.memberId,
      paymentAmountRupiah: 200000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(
      await debtRepo.getDebtBalance(
        businessId: seed.businessId,
        memberId: seed.memberId,
      ),
      300000,
    );
  });

  test('UC-10-T2: excess installment rejected by default, or splits into cicilan + titipan', () async {
    final seed = await seedMember();
    await debtRepo.recordNewDebt(
      businessId: seed.businessId,
      memberId: seed.memberId,
      amountRupiah: 300000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    await expectLater(
      () => debtRepo.recordInstallment(
        businessId: seed.businessId,
        memberId: seed.memberId,
        paymentAmountRupiah: 450000,
        excessAction: InstallmentExcessAction.reject,
        actorAccountId: actorId,
        deviceCode: deviceCode,
      ),
      throwsA(isA<InstallmentExceedsDebtException>()),
    );
    expect(
      await debtRepo.getDebtBalance(
        businessId: seed.businessId,
        memberId: seed.memberId,
      ),
      300000,
    );

    final result = await debtRepo.recordInstallment(
      businessId: seed.businessId,
      memberId: seed.memberId,
      paymentAmountRupiah: 450000,
      excessAction: InstallmentExcessAction.storeAsDeposit,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(result.allocation.debtPortionRupiah, 300000);
    expect(result.allocation.depositPortionRupiah, 150000);
    expect(
      await debtRepo.getDebtBalance(
        businessId: seed.businessId,
        memberId: seed.memberId,
      ),
      0,
    );
    expect(
      await debtRepo.getDepositBalance(
        businessId: seed.businessId,
        memberId: seed.memberId,
      ),
      150000,
    );
  });

  test('UC-10-T3 & K2: reversing mistaken installment restores balance, keeps both rows, and cannot reverse twice', () async {
    final seed = await seedMember();

    await debtRepo.recordNewDebt(
      businessId: seed.businessId,
      memberId: seed.memberId,
      amountRupiah: 500000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final payment = await debtRepo.recordInstallment(
      businessId: seed.businessId,
      memberId: seed.memberId,
      paymentAmountRupiah: 200000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final instId = payment.installmentEntry!.id;

    final reversal = await debtRepo.reverseDebtEntry(
      entryId: instId,
      reason: 'Salah orang',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(reversal.type, LedgerEntryType.reversal);
    expect(reversal.debtEffectRupiah, 200000);
    expect(reversal.reversesId, instId);

    // K2: Balance restored to Rp500.000 and both original & reversal rows remain visible.
    expect(
      await debtRepo.getDebtBalance(
        businessId: seed.businessId,
        memberId: seed.memberId,
      ),
      500000,
    );
    final history = await debtRepo.listDebtHistory(
      businessId: seed.businessId,
      memberId: seed.memberId,
    );
    expect(history.where((e) => e.id == instId).single.isReversed, isTrue);
    expect(history.where((e) => e.id == reversal.id), hasLength(1));

    // UC-10-T3: Reversing the same row twice is strictly rejected.
    await expectLater(
      () => debtRepo.reverseDebtEntry(
        entryId: instId,
        reason: 'Coba balik lagi',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      ),
      throwsA(isA<AlreadyReversedException>()),
    );

    // Reversing a reversal row itself is also rejected.
    await expectLater(
      () => debtRepo.reverseDebtEntry(
        entryId: reversal.id,
        reason: 'Balik pembalik',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      ),
      throwsA(isA<AlreadyReversedException>()),
    );
  });

  test('UC-10-T4 & K3: saldo awal, dipersoalkan, and dibekukan with ahli waris', () async {
    final seed = await seedMember();

    // 1. Opening balance ("saldo awal") with old book photo.
    final opening = await debtRepo.recordNewDebt(
      businessId: seed.businessId,
      memberId: seed.memberId,
      amountRupiah: 200000,
      isOpeningBalance: true,
      note: 'Buku catatan 2025',
      localPhotoPath: '/local/buku_lama.jpg',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(opening.isOpeningBalance, isTrue);
    expect(opening.note, contains('saldo awal'));

    // 2. Mark disputed (`dipersoalkan`).
    await debtRepo.updateMemberDebtState(
      businessId: seed.businessId,
      memberId: seed.memberId,
      newState: DebtState.disputed,
      reason: 'Anggota merasa hanya Rp150.000',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final disputedMember = (await memberRepo.getById(seed.memberId))!;
    expect(disputedMember.debtState, DebtState.disputed);
    expect(
      suggestedAutoDebtDeduction(
        debtState: disputedMember.debtState,
        currentDebtBalance: 200000,
        remainingReceiptBill: 1000000,
        totalReceiptValue: 1000000,
      ),
      0,
    );

    // 3. Freezing requires heir name (`ahli_waris`).
    await expectLater(
      () => debtRepo.updateMemberDebtState(
        businessId: seed.businessId,
        memberId: seed.memberId,
        newState: DebtState.frozen,
        heirName: '',
        actorAccountId: actorId,
        deviceCode: deviceCode,
      ),
      throwsA(isA<ArgumentError>()),
    );

    await debtRepo.updateMemberDebtState(
      businessId: seed.businessId,
      memberId: seed.memberId,
      newState: DebtState.frozen,
      heirName: 'Bu Darto (Istri)',
      reason: 'Anggota meninggal dunia',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    final frozenMember = (await memberRepo.getById(seed.memberId))!;
    expect(frozenMember.debtState, DebtState.frozen);
    expect(frozenMember.heir, 'Bu Darto (Istri)');
    expect(shouldOfferAutoDebtDeduction(frozenMember.debtState), isFalse);

    final auditRows = await db.getAll(
      "SELECT kolom, nilai_baru FROM riwayat_perubahan WHERE tabel = 'anggota' AND baris_id = ?",
      [seed.memberId],
    );
    expect(auditRows.map((r) => r['nilai_baru']), containsAll(['dipersoalkan', 'dibekukan', 'Bu Darto (Istri)']));
  });

  test('UC-10-T6 & K5: agreement photos (initial and follow-up) queue offline and never alter amount', () async {
    final seed = await seedMember();

    // Without photo first.
    final entryWithoutPhoto = await debtRepo.recordNewDebt(
      businessId: seed.businessId,
      memberId: seed.memberId,
      amountRupiah: 300000,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(entryWithoutPhoto.hasAgreementPhotos, isFalse);

    // Attach follow-up photo later (`UC-10-T6`).
    final followUp = await debtRepo.attachAgreementPhoto(
      businessId: seed.businessId,
      memberId: seed.memberId,
      ledgerEntryId: entryWithoutPhoto.id,
      localPhotoPath: '/local/foto_kwitansi_susulan.jpg',
      photoSource: AgreementPhotoSource.gallery,
      note: 'Foto kwitansi ditandatangani',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );
    expect(followUp.photoPath, contains('foto_kesepakatan/'));
    expect(followUp.photoSource, AgreementPhotoSource.gallery);

    // Debt balance & entry amount are strictly unchanged.
    expect(
      await debtRepo.getDebtBalance(
        businessId: seed.businessId,
        memberId: seed.memberId,
      ),
      300000,
    );

    // K5: History returns the attached photo for opening from the row.
    final history = await debtRepo.listDebtHistory(
      businessId: seed.businessId,
      memberId: seed.memberId,
    );
    expect(history.single.agreementPhotos, hasLength(1));
    expect(history.single.agreementPhotos.single.photoPath, followUp.photoPath);

    // Offline photo queue has the queued upload row.
    final queued = await db.getAll(
      "SELECT * FROM antrean_foto WHERE tabel = 'foto_kesepakatan' AND baris_id = ?",
      [followUp.id],
    );
    expect(queued, hasLength(1));
    expect(queued.single['path_hp'], '/local/foto_kwitansi_susulan.jpg');
  });
}
