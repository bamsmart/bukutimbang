import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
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
  late MemberRepository repo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_mem_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'mem.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
    idGen = SequenceIdGenerator();
    repo = MemberRepository(db: db, clock: clock, idGenerator: idGen);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('K1: member without WA number can be saved offline and appears in weighing picker', () async {
    final created = await repo.createMember(
      businessId: 'biz-1',
      name: 'Pak Slamet',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );

    expect(created.name, 'Pak Slamet');
    expect(created.whatsappNumber, isNull);
    expect(created.invitationStatus, InvitationStatus.notInvited);
    expect(created.debtState, DebtState.normal);
    expect(created.isActive, isTrue);

    final pickerList = await repo.listForWeighingPicker(businessId: 'biz-1');
    expect(pickerList.map((m) => m.id), [created.id]);

    // Empty name is rejected.
    await expectLater(
      repo.createMember(
        businessId: 'biz-1',
        name: '   ',
        actorAccountId: 'acc-1',
        deviceCode: 'K7QD',
      ),
      throwsArgumentError,
    );
  });

  test('UC-05-T1: detects duplicate names case-insensitively and scopes by business', () async {
    final budi1 = await repo.createMember(
      businessId: 'biz-1',
      name: 'Budi Santoso',
      nickname: 'Budi RT 01',
      whatsappNumber: '0812-1111-2222',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );
    await repo.createMember(
      businessId: 'biz-2',
      name: 'Budi Santoso',
      actorAccountId: 'acc-2',
      deviceCode: 'ABCD',
    );

    // Same business with different casing and extra spaces triggers duplicate.
    final dup = await repo.findDuplicateNames(
      businessId: 'biz-1',
      name: '  budi   SANTOSO ',
    );
    expect(dup.hasDuplicate, isTrue);
    expect(dup.matchingMembers.single.id, budi1.id);
    expect(dup.matchingMembers.single.last4PhoneDigits, '2222');

    // Excluding self when editing does not falsely report duplicate.
    final selfCheck = await repo.findDuplicateNames(
      businessId: 'biz-1',
      name: 'Budi Santoso',
      excludeMemberId: budi1.id,
    );
    expect(selfCheck.hasDuplicate, isFalse);

    // Adding a second Budi with a nickname is allowed and both appear in list.
    final budi2 = await repo.createMember(
      businessId: 'biz-1',
      name: 'Budi Santoso',
      nickname: 'Budi Pasar',
      whatsappNumber: '0813-9999-4444',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );
    final dupAfter = await repo.findDuplicateNames(
      businessId: 'biz-1',
      name: 'Budi Santoso',
    );
    expect(dupAfter.matchingMembers.map((m) => m.id), [budi2.id, budi1.id]);
  });

  test('UC-05-T1: searches members by name, nickname, and last 4 phone digits', () async {
    final m1 = await repo.createMember(
      businessId: 'biz-1',
      name: 'Budi Santoso',
      nickname: 'Budi Pasar',
      whatsappNumber: '0812-1111-2222',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );
    final m2 = await repo.createMember(
      businessId: 'biz-1',
      name: 'Budi Santoso',
      nickname: 'Pak Kumis',
      whatsappNumber: '0813-5555-7890',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );
    final m3 = await repo.createMember(
      businessId: 'biz-1',
      name: 'Siti Aminah',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );
    // Member in another business must never leak into search.
    await repo.createMember(
      businessId: 'biz-2',
      name: 'Siti Aminah',
      nickname: 'Pak Kumis',
      actorAccountId: 'acc-2',
      deviceCode: 'ABCD',
    );

    // Search by nickname.
    final byNickname = await repo.listMembers(
      businessId: 'biz-1',
      query: 'kumis',
    );
    expect(byNickname.map((m) => m.id), [m2.id]);

    // Search by partial name matches both Budis.
    final byName = await repo.listMembers(
      businessId: 'biz-1',
      query: 'budi',
    );
    expect(byName.map((m) => m.id), [m1.id, m2.id]);

    // Search by last 4 phone digits distinguishes duplicate names.
    final byLast4 = await repo.listMembers(
      businessId: 'biz-1',
      query: '7890',
    );
    expect(byLast4.map((m) => m.id), [m2.id]);

    // Inactive member is hidden from weighing picker but visible when activeOnly is false.
    await db.execute('UPDATE anggota SET aktif = 0 WHERE id = ?', [m3.id]);
    final picker = await repo.listForWeighingPicker(businessId: 'biz-1');
    expect(picker.map((m) => m.id), [m1.id, m2.id]);

    final all = await repo.listMembers(businessId: 'biz-1');
    expect(all.map((m) => m.id), [m1.id, m2.id, m3.id]);
  });

  test('UC-05 edge case: changing WA number expires pending invitations and logs history', () async {
    final member = await repo.createMember(
      businessId: 'biz-1',
      name: 'Andi',
      whatsappNumber: '0812-0000-1111',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );

    // Simulate an active pending invitation for this member.
    await db.execute(
      "UPDATE anggota SET status_undangan = 'diundang' WHERE id = ?",
      [member.id],
    );
    await db.execute(
      '''
      INSERT INTO undangan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        jenis, target_id, token_hash, kedaluwarsa_pada, diterima_pada
      ) VALUES (?, ?, ?, ?, 'anggota', ?, 'hash-old', '2027-01-04T08:00:00.000Z', NULL)
      ''',
      ['inv-1', clock.nowIsoUtc(), 'acc-1', 'K7QD', member.id],
    );

    clock.advance(const Duration(hours: 2));
    final updated = await repo.updateMember(
      memberId: member.id,
      businessId: 'biz-1',
      whatsappNumber: '0813-2222-3333',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );

    expect(updated.whatsappNumber, '081322223333');
    expect(updated.invitationStatus, InvitationStatus.notInvited);

    final inviteRow = await db.get(
      'SELECT kedaluwarsa_pada FROM undangan WHERE id = ?',
      ['inv-1'],
    );
    expect(inviteRow['kedaluwarsa_pada'], clock.nowIsoUtc());

    final history = await db.getAll(
      "SELECT kolom, nilai_lama, nilai_baru FROM riwayat_perubahan WHERE tabel = 'anggota' AND baris_id = ?",
      [member.id],
    );
    expect(history.single['kolom'], 'nomor_wa');
    expect(history.single['nilai_lama'], '081200001111');
    expect(history.single['nilai_baru'], '081322223333');
  });

  test('K4 & UC-05-T7: unlinkAccount clears akun_id, preserves receipts/debt, and allows new invite', () async {
    final member = await repo.createMember(
      businessId: 'biz-1',
      name: 'Pak Joko',
      whatsappNumber: '0812-3333-4444',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );

    // Simulate wrong account having accepted an invitation.
    await db.execute(
      "UPDATE anggota SET akun_id = 'acc-wrong', status_undangan = 'aktif' WHERE id = ?",
      [member.id],
    );

    const ledger = CashLedger();
    await ledger.writeEntry(
      db,
      id: 'bk-debt-1',
      createdAt: clock.nowIsoUtc(),
      createdBy: 'acc-1',
      deviceCode: 'K7QD',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.newDebt,
      amount: 150000,
      source: LedgerSource.cash,
      businessId: 'biz-1',
      memberId: member.id,
    );

    final unlinked = await repo.unlinkAccount(
      memberId: member.id,
      businessId: 'biz-1',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );

    expect(unlinked.accountId, isNull);
    expect(unlinked.invitationStatus, InvitationStatus.notInvited);

    // Balance is completely untouched after unlinking.
    final balance = await repo.getMemberBalanceSummary(
      businessId: 'biz-1',
      memberId: member.id,
    );
    expect(balance.debtRupiah, 150000);

    // A brand-new invitation can immediately be issued.
    final newInvite = await repo.createMemberInvitation(
      memberId: member.id,
      businessId: 'biz-1',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );
    expect(newInvite.record.targetId, member.id);
    expect(
      (await repo.getById(member.id))!.invitationStatus,
      InvitationStatus.invited,
    );
  });

  test('K5 & UC-05-T7: deactivating member with Rp300.000 debt hides from weighing picker but keeps debt intact', () async {
    final member = await repo.createMember(
      businessId: 'biz-1',
      name: 'Pak Darto',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );

    const ledger = CashLedger();
    // Rp300.000 debt + Rp50.000 deposit + Rp400.000 unpaid receipt.
    await ledger.writeEntry(
      db,
      id: 'bk-1',
      createdAt: clock.nowIsoUtc(),
      createdBy: 'acc-1',
      deviceCode: 'K7QD',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.newDebt,
      amount: 300000,
      source: LedgerSource.cash,
      businessId: 'biz-1',
      memberId: member.id,
    );
    await ledger.writeEntry(
      db,
      id: 'bk-2',
      createdAt: clock.nowIsoUtc(),
      createdBy: 'acc-1',
      deviceCode: 'K7QD',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.deposit,
      amount: 50000,
      source: LedgerSource.cash,
      businessId: 'biz-1',
      memberId: member.id,
    );
    await ledger.writeEntry(
      db,
      id: 'bk-3',
      createdAt: clock.nowIsoUtc(),
      createdBy: 'acc-1',
      deviceCode: 'K7QD',
      book: LedgerBook.collectorMember,
      type: LedgerEntryType.harvestValue,
      amount: 400000,
      source: LedgerSource.nonCash,
      businessId: 'biz-1',
      memberId: member.id,
      rootReceiptId: 'nota-1',
    );

    final balanceBefore = await repo.getMemberBalanceSummary(
      businessId: 'biz-1',
      memberId: member.id,
    );
    expect(balanceBefore.debtRupiah, 300000);
    expect(balanceBefore.depositRupiah, 50000);
    expect(balanceBefore.unpaidHarvestRupiah, 400000);
    expect(balanceBefore.unpaidReceiptCount, 1);
    expect(balanceBefore.hasOutstandingBalance, isTrue);

    // Deactivate member.
    final deactivated = await repo.deactivateMember(
      memberId: member.id,
      businessId: 'biz-1',
      actorAccountId: 'acc-1',
      deviceCode: 'K7QD',
    );
    expect(deactivated.isActive, isFalse);

    // Hidden from weighing picker.
    final picker = await repo.listForWeighingPicker(businessId: 'biz-1');
    expect(picker, isEmpty);

    // K5: Debt of Rp300.000 still appears in debt list and balance is unchanged.
    final debtors = await repo.listMembersWithDebt(businessId: 'biz-1');
    expect(debtors.length, 1);
    expect(debtors.single.member.id, member.id);
    expect(debtors.single.member.isActive, isFalse);
    expect(debtors.single.debtRupiah, 300000);
  });
}
