import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('member_models', () {
    test('InvitationStatus and DebtState round-trip DB values', () {
      for (final status in InvitationStatus.values) {
        expect(InvitationStatus.fromDbValue(status.dbValue), status);
      }
      for (final debtState in DebtState.values) {
        expect(DebtState.fromDbValue(debtState.dbValue), debtState);
      }
      expect(
        () => InvitationStatus.fromDbValue('tidak_ada'),
        throwsArgumentError,
      );
      expect(
        () => DebtState.fromDbValue('tidak_ada'),
        throwsArgumentError,
      );
    });

    test('normalizeMemberName trims, collapses spaces, and lowercases', () {
      expect(normalizeMemberName('  Pak   Budi  '), 'pak budi');
      expect(normalizeMemberName('PAK BUDI'), 'pak budi');
      expect(normalizeMemberName('   '), '');
    });

    test('normalizeWhatsappNumber cleans punctuation and handles empty input', () {
      expect(normalizeWhatsappNumber(null), isNull);
      expect(normalizeWhatsappNumber('   '), isNull);
      expect(normalizeWhatsappNumber('---'), isNull);
      expect(normalizeWhatsappNumber('0812-3456-7890'), '081234567890');
      expect(normalizeWhatsappNumber('+62 812 3456 7890'), '+6281234567890');
    });

    test('last4PhoneDigits and disambiguationParts format duplicate hints', () {
      const member = Member(
        id: 'm1',
        businessId: 'biz-1',
        name: 'Budi',
        nickname: 'Budi RT 02',
        whatsappNumber: '0812-3456-7890',
        invitationStatus: InvitationStatus.notInvited,
        debtState: DebtState.normal,
        isActive: true,
        createdAt: '2026-12-28T08:00:00Z',
      );
      expect(member.last4PhoneDigits, '7890');
      expect(member.disambiguationParts, ['Budi RT 02', '•••7890']);

      const noPhone = Member(
        id: 'm2',
        businessId: 'biz-1',
        name: 'Budi',
        invitationStatus: InvitationStatus.notInvited,
        debtState: DebtState.normal,
        isActive: true,
        createdAt: '2026-12-28T08:00:00Z',
      );
      expect(noPhone.last4PhoneDigits, isNull);
      expect(noPhone.disambiguationParts, isEmpty);
    });

    test('validateMemberInput requires name and warns for duplicate without nickname', () {
      final empty = validateMemberInput(name: '   ');
      expect(empty.isValid, isFalse);
      expect(empty.nameError, 'required');

      final duplicateNoNickname = validateMemberInput(
        name: 'Budi',
        hasDuplicateName: true,
      );
      expect(duplicateNoNickname.isValid, isTrue);
      expect(duplicateNoNickname.needsNicknameWarning, isTrue);

      final duplicateWithNickname = validateMemberInput(
        name: 'Budi',
        nickname: 'Budi Pasar',
        hasDuplicateName: true,
      );
      expect(duplicateWithNickname.isValid, isTrue);
      expect(duplicateWithNickname.needsNicknameWarning, isFalse);
    });

    test('matchesMemberQuery searches name, nickname, and last 4 phone digits', () {
      const member = Member(
        id: 'm1',
        businessId: 'biz-1',
        name: 'Slamet Raharjo',
        nickname: 'Pak Kumis',
        whatsappNumber: '+6281234567890',
        invitationStatus: InvitationStatus.notInvited,
        debtState: DebtState.normal,
        isActive: true,
        createdAt: '2026-12-28T08:00:00Z',
      );

      expect(matchesMemberQuery(member, ''), isTrue);
      expect(matchesMemberQuery(member, 'slamet'), isTrue);
      expect(matchesMemberQuery(member, 'KUMIS'), isTrue);
      expect(matchesMemberQuery(member, '7890'), isTrue);
      expect(matchesMemberQuery(member, '0812-3456'), isFalse);
      expect(matchesMemberQuery(member, '8123-4567'), isTrue);
      expect(matchesMemberQuery(member, 'siti'), isFalse);
    });
  });
}
