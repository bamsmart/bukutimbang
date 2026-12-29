import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

void main() {
  group('UC-05-T3 invitation domain', () {
    test('generates >=128-bit random URL-safe tokens and SHA-256 hex hashes', () {
      final t1 = generateInvitationToken();
      final t2 = generateInvitationToken();

      // 24 bytes base64url without padding = 32 chars (192 bits >= 128 bits).
      expect(t1.length, greaterThanOrEqualTo(22));
      expect(t1, isNot(equals(t2)));
      expect(RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(t1), isTrue);

      final hash = hashInvitationToken(t1);
      expect(hash.length, 64);
      expect(hash, isNot(equals(t1)));
      expect(hashInvitationToken(t1), equals(hash));
    });

    test('formats Indonesian phone numbers and builds WhatsApp invite URI', () {
      expect(formatWhatsappE164Digits('0812-3456-7890'), '6281234567890');
      expect(formatWhatsappE164Digits('+62 813 0000 1111'), '6281300001111');
      expect(formatWhatsappE164Digits('6281299998888'), '6281299998888');
      expect(formatWhatsappE164Digits(null), isNull);

      final withPhone = buildWhatsappInviteUri(
        whatsappNumber: '0812-3456-7890',
        message: 'Halo Pak Budi, buka tautan ini',
      );
      expect(withPhone.host, 'wa.me');
      expect(withPhone.path, '/6281234567890');
      expect(withPhone.queryParameters['text'], 'Halo Pak Budi, buka tautan ini');

      final withoutPhone = buildWhatsappInviteUri(
        message: 'Halo',
      );
      expect(withoutPhone.host, 'wa.me');
      expect(withoutPhone.path, '/');
    });
  });

  group('UC-05-T3 invitation persistence', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late FixedClock clock;
    late SequenceIdGenerator idGen;
    late MemberRepository repo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bukutimbang_inv_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'inv.db'));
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

    test('stores only SHA-256 token_hash (never raw token) with 7-day expiry and expires old invite', () async {
      final member = await repo.createMember(
        businessId: 'biz-1',
        name: 'Pak Slamet',
        whatsappNumber: '0812-3456-7890',
        actorAccountId: 'acc-1',
        deviceCode: 'K7QD',
      );

      final first = await repo.createMemberInvitation(
        memberId: member.id,
        businessId: 'biz-1',
        actorAccountId: 'acc-1',
        deviceCode: 'K7QD',
        rawTokenForTest: 'raw-secret-token-1234567890abcdef',
      );

      // Token hash is stored; raw token is NEVER stored anywhere in `undangan`.
      final rows = await db.getAll(
        'SELECT id, token_hash, kedaluwarsa_pada, diterima_pada FROM undangan WHERE target_id = ?',
        [member.id],
      );
      expect(rows.length, 1);
      final storedHash = rows.single['token_hash'] as String;
      expect(storedHash, equals(hashInvitationToken(first.rawToken)));
      expect(storedHash, isNot(contains('raw-secret-token')));
      expect(first.inviteUrl.queryParameters['token'], first.rawToken);

      // Expiry is exactly 7 days from creation.
      expect(
        DateTime.parse(rows.single['kedaluwarsa_pada'] as String).toUtc(),
        DateTime.utc(2027, 1, 4, 8, 0, 0),
      );

      // Member status transitions to `diundang`.
      final updatedMember = await repo.getById(member.id);
      expect(updatedMember!.invitationStatus, InvitationStatus.invited);

      // Creating a second invitation expires the first pending one.
      clock.advance(const Duration(hours: 3));
      final second = await repo.createMemberInvitation(
        memberId: member.id,
        businessId: 'biz-1',
        actorAccountId: 'acc-1',
        deviceCode: 'K7QD',
      );
      final oldRow = await db.get(
        'SELECT kedaluwarsa_pada FROM undangan WHERE id = ?',
        [first.record.id],
      );
      expect(oldRow['kedaluwarsa_pada'], clock.nowIsoUtc());
      expect(second.record.tokenHash, hashInvitationToken(second.rawToken));
    });
  });
}
