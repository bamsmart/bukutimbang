import 'dart:io';

import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/data/collector_home_repository.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/members/ui/single_contact_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSingleContactPicker implements SingleContactPicker {
  PickedContact? nextContact;
  int callCount = 0;

  @override
  Future<PickedContact?> pickSingleContact() async {
    callCount++;
    return nextContact;
  }
}

class _FakeWhatsappLauncher implements WhatsappLauncher {
  final List<String> launchedMessages = [];

  @override
  Future<bool> openInvite({
    String? whatsappNumber,
    required String message,
  }) async {
    launchedMessages.add(message);
    return true;
  }
}

class _FakeBusinessRepo implements BusinessRepository {
  static const _business = Business(
    id: 'biz-1',
    name: 'Karet Makmur',
    commodity: Commodity.rubber,
    ownerAccountId: 'acc-1',
  );

  @override
  Future<Business?> getPrimaryBusiness(String ownerAccountId) async => _business;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCollectorHomeRepo implements CollectorHomeRepository {
  @override
  Future<CollectorDailySummary> loadDailySummary({
    required String businessId,
    required String dateIsoYmd,
  }) async {
    return const CollectorDailySummary();
  }
}

class _InMemoryMemberRepo implements MemberRepository {
  final List<Member> _members = [];
  final Map<String, MemberBalanceSummary> _balances = {};
  int _seq = 0;

  void setBalance(String memberId, MemberBalanceSummary balance) {
    _balances[memberId] = balance;
  }

  void linkAccountForTest(String memberId, String accountId) {
    final index = _members.indexWhere((m) => m.id == memberId);
    final existing = _members[index];
    _members[index] = Member(
      id: existing.id,
      businessId: existing.businessId,
      name: existing.name,
      nickname: existing.nickname,
      whatsappNumber: existing.whatsappNumber,
      accountId: accountId,
      invitationStatus: InvitationStatus.active,
      debtState: existing.debtState,
      heir: existing.heir,
      isActive: existing.isActive,
      createdAt: existing.createdAt,
    );
  }

  @override
  Future<Member> createMember({
    required String businessId,
    required String name,
    String? nickname,
    String? whatsappNumber,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    _seq++;
    final member = Member(
      id: 'mem-$_seq',
      businessId: businessId,
      name: name.trim(),
      nickname: normalizeOptionalText(nickname),
      whatsappNumber: normalizeWhatsappNumber(whatsappNumber),
      invitationStatus: InvitationStatus.notInvited,
      debtState: DebtState.normal,
      isActive: true,
      createdAt: '2026-12-28T08:00:00Z',
    );
    _members.add(member);
    return member;
  }

  @override
  Future<Member?> getById(String memberId) async {
    for (final m in _members) {
      if (m.id == memberId) return m;
    }
    return null;
  }

  @override
  Future<List<Member>> listMembers({
    required String businessId,
    bool activeOnly = false,
    String? query,
  }) async {
    final cleanQuery = query?.trim() ?? '';
    final filtered = _members.where((m) {
      if (m.businessId != businessId) return false;
      if (activeOnly && !m.isActive) return false;
      if (cleanQuery.isNotEmpty && !matchesMemberQuery(m, cleanQuery)) {
        return false;
      }
      return true;
    }).toList();
    filtered.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return filtered;
  }

  @override
  Future<List<Member>> listForWeighingPicker({
    required String businessId,
    String? query,
  }) => listMembers(businessId: businessId, activeOnly: true, query: query);

  @override
  Future<DuplicateNameCheck> findDuplicateNames({
    required String businessId,
    required String name,
    String? excludeMemberId,
  }) async {
    final target = normalizeMemberName(name);
    final matches = _members
        .where(
          (m) =>
              m.businessId == businessId &&
              m.id != excludeMemberId &&
              normalizeMemberName(m.name) == target,
        )
        .toList();
    return DuplicateNameCheck(matches);
  }

  @override
  Future<Member> updateMember({
    required String memberId,
    required String businessId,
    String? name,
    String? nickname,
    bool clearNickname = false,
    String? whatsappNumber,
    bool clearWhatsappNumber = false,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final index = _members.indexWhere(
      (m) => m.id == memberId && m.businessId == businessId,
    );
    final existing = _members[index];
    final updated = Member(
      id: existing.id,
      businessId: existing.businessId,
      name: name != null ? name.trim() : existing.name,
      nickname: clearNickname
          ? null
          : (nickname != null ? normalizeOptionalText(nickname) : existing.nickname),
      whatsappNumber: clearWhatsappNumber
          ? null
          : (whatsappNumber != null
                ? normalizeWhatsappNumber(whatsappNumber)
                : existing.whatsappNumber),
      accountId: existing.accountId,
      invitationStatus: existing.invitationStatus,
      debtState: existing.debtState,
      heir: existing.heir,
      isActive: existing.isActive,
      createdAt: existing.createdAt,
    );
    _members[index] = updated;
    return updated;
  }

  @override
  Future<CreatedInvitation> createMemberInvitation({
    required String memberId,
    required String businessId,
    required String actorAccountId,
    required String deviceCode,
    String baseWebUrl = defaultWebNotaBaseUrl,
    String? rawTokenForTest,
  }) async {
    final index = _members.indexWhere((m) => m.id == memberId);
    final existing = _members[index];
    _members[index] = Member(
      id: existing.id,
      businessId: existing.businessId,
      name: existing.name,
      nickname: existing.nickname,
      whatsappNumber: existing.whatsappNumber,
      accountId: existing.accountId,
      invitationStatus: InvitationStatus.invited,
      debtState: existing.debtState,
      heir: existing.heir,
      isActive: existing.isActive,
      createdAt: existing.createdAt,
    );
    final raw = rawTokenForTest ?? 'test-token-$memberId';
    return CreatedInvitation(
      record: InvitationRecord(
        id: 'inv-$memberId',
        kind: InvitationKind.member,
        targetId: memberId,
        tokenHash: hashInvitationToken(raw),
        expiresAt: '2027-01-04T08:00:00Z',
      ),
      rawToken: raw,
      inviteUrl: buildInvitationUrl(baseWebUrl: baseWebUrl, rawToken: raw),
    );
  }

  @override
  Future<MemberBalanceSummary> getMemberBalanceSummary({
    required String businessId,
    required String memberId,
  }) async {
    return _balances[memberId] ?? const MemberBalanceSummary();
  }

  @override
  Future<List<MemberDebtSummary>> listMembersWithDebt({
    required String businessId,
  }) async {
    return _members
        .where((m) => m.businessId == businessId && (_balances[m.id]?.debtRupiah ?? 0) > 0)
        .map((m) => MemberDebtSummary(member: m, debtRupiah: _balances[m.id]!.debtRupiah))
        .toList();
  }

  @override
  Future<String?> getLinkedAccountName(String accountId) async => 'Akun Salah';

  @override
  Future<Member> unlinkAccount({
    required String memberId,
    required String businessId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final index = _members.indexWhere((m) => m.id == memberId);
    final existing = _members[index];
    final updated = Member(
      id: existing.id,
      businessId: existing.businessId,
      name: existing.name,
      nickname: existing.nickname,
      whatsappNumber: existing.whatsappNumber,
      accountId: null,
      invitationStatus: InvitationStatus.notInvited,
      debtState: existing.debtState,
      heir: existing.heir,
      isActive: existing.isActive,
      createdAt: existing.createdAt,
    );
    _members[index] = updated;
    return updated;
  }

  @override
  Future<Member> deactivateMember({
    required String memberId,
    required String businessId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final index = _members.indexWhere((m) => m.id == memberId);
    final existing = _members[index];
    final updated = Member(
      id: existing.id,
      businessId: existing.businessId,
      name: existing.name,
      nickname: existing.nickname,
      whatsappNumber: existing.whatsappNumber,
      accountId: existing.accountId,
      invitationStatus: existing.invitationStatus,
      debtState: existing.debtState,
      heir: existing.heir,
      isActive: false,
      createdAt: existing.createdAt,
    );
    _members[index] = updated;
    return updated;
  }
}

void main() {
  test('UC-05-T2: AndroidManifest never requests READ_CONTACTS permission', () {
    final manifestFile = File('android/app/src/main/AndroidManifest.xml');
    expect(manifestFile.existsSync(), isTrue);
    final manifest = manifestFile.readAsStringSync();
    expect(manifest.contains('READ_CONTACTS'), isFalse);
  });

  testWidgets(
    'UC-05-T2: lists, adds via single-contact picker & without WA, warns on duplicate name, searches by nickname, and edits detail',
    (tester) async {
      final memberRepo = _InMemoryMemberRepo();
      final contactPicker = _FakeSingleContactPicker();
      final waLauncher = _FakeWhatsappLauncher();
      const session = UserSession(
        accountId: 'acc-1',
        name: 'Pak Hendra',
        deviceId: 'dev-1',
        deviceCode: 'K7QD',
        activeMode: AppMode.collector,
        signedInAt: '2026-12-01T08:00:00Z',
        consentVersion: currentConsentVersion,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(
              FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0)),
            ),
            businessRepositoryProvider.overrideWithValue(_FakeBusinessRepo()),
            memberRepositoryProvider.overrideWithValue(memberRepo),
            collectorHomeRepositoryProvider.overrideWithValue(
              _FakeCollectorHomeRepo(),
            ),
            singleContactPickerProvider.overrideWithValue(contactPicker),
            whatsappLauncherProvider.overrideWithValue(waLauncher),
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: session),
            ),
          ],
          child: const BukuTimbangApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate to Members list from CollectorHomeScreen bottom nav "Orang".
      await tester.tap(find.byKey(const Key('nav_members')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('members_list_screen')), findsOneWidget);
      expect(find.byKey(const Key('members_empty_state')), findsOneWidget);

      // 1. Add first member via zero-permission single-contact picker.
      contactPicker.nextContact = const PickedContact(
        name: 'Budi Santoso',
        phoneNumber: '0812-3456-7890',
      );
      await tester.tap(find.byKey(const Key('add_member_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pick_single_contact_button')));
      await tester.pumpAndSettle();
      expect(contactPicker.callCount, 1);

      await tester.tap(find.byKey(const Key('save_member_button')));
      await tester.pumpAndSettle();

      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('•••7890'), findsOneWidget);

      // 2. Add duplicate-name member without WA number (K1) -> warns & prompts nickname.
      await tester.tap(find.byKey(const Key('add_member_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('add_member_name_field')),
        'Budi Santoso',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('duplicate_name_warning')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('add_member_nickname_field')),
        'Budi Pasar',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save_member_button')));
      await tester.pumpAndSettle();

      expect(find.text('Budi Pasar'), findsOneWidget);

      // 3. Search by nickname filters list accurately.
      await tester.enterText(
        find.byKey(const Key('members_search_field')),
        'Pasar',
      );
      await tester.pumpAndSettle();
      expect(find.text('Budi Pasar'), findsOneWidget);
      expect(find.text('•••7890'), findsNothing);

      // 4. Open member detail, invite via WA, edit WhatsApp number, and test deactivate with debt (K5).
      memberRepo.setBalance(
        'mem-2',
        const MemberBalanceSummary(debtRupiah: 300000),
      );
      await tester.tap(find.text('Budi Pasar'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('member_detail_screen')), findsOneWidget);

      await tester.tap(find.byKey(const Key('invite_member_button')));
      await tester.pumpAndSettle();
      expect(waLauncher.launchedMessages.length, 1);
      expect(waLauncher.launchedMessages.single, contains('undangan.html?token='));

      // Allow invite SnackBar to dismiss before tapping bottom save button.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('detail_member_whatsapp_field')),
        '0813-9999-1234',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('detail_save_member_button')));
      await tester.pumpAndSettle();

      // K5: Deactivate with Rp300.000 debt displays debt amount and asks confirmation.
      await tester.ensureVisible(
        find.byKey(const Key('deactivate_member_button')),
      );
      await tester.tap(find.byKey(const Key('deactivate_member_button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Rp300.000'), findsWidgets);

      await tester.tap(find.byKey(const Key('confirm_deactivate_member_button')));
      await tester.pumpAndSettle();

      // Navigate back and verify updated last 4 digits and Nonaktif badge appear in list.
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('member_detail_screen')),
          matching: find.byType(BackButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Budi Pasar • •••1234'), findsOneWidget);
      expect(find.text('Nonaktif'), findsOneWidget);

      // Clear search and test K4 (Lepaskan akun) on linked member mem-1.
      await tester.tap(find.byKey(const Key('members_search_clear_button')));
      await tester.pumpAndSettle();
      memberRepo.linkAccountForTest('mem-1', 'acc-wrong');

      await tester.tap(find.byKey(const Key('member_tile_mem-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('linked_account_label')), findsOneWidget);
      expect(find.textContaining('Akun Salah'), findsOneWidget);

      await tester.tap(find.byKey(const Key('unlink_account_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_unlink_account_button')));
      await tester.pumpAndSettle();

      // After unlinking, new invite button is immediately available.
      expect(find.byKey(const Key('unlink_account_button')), findsNothing);
      expect(find.byKey(const Key('invite_member_button')), findsOneWidget);
    },
  );
}
