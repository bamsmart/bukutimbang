import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/debts/domain/debt_models.dart';
import 'package:bukutimbang/features/debts/ui/debt_history_screen.dart';
import 'package:bukutimbang/features/debts/ui/pay_debt_screen.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_link.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryMemberRepo implements MemberRepository {
  Member member;

  _InMemoryMemberRepo(this.member);

  @override
  Future<Member?> getById(String memberId) async => member;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _InMemoryBusinessRepo implements BusinessRepository {
  @override
  Future<Business?> getPrimaryBusiness(String ownerAccountId) async =>
      const Business(
        id: 'biz-1',
        name: 'Timbangan Karet',
        commodity: Commodity.rubber,
        ownerAccountId: 'acc-1',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _InMemoryDebtRepo implements DebtRepository {
  int balance;
  int deposit = 0;
  final List<DebtEntry> entries;
  InstallmentAllocation? lastAllocation;

  _InMemoryDebtRepo({required this.balance, required this.entries});

  @override
  Future<int> getDebtBalance({
    required String businessId,
    required String memberId,
  }) async => balance;

  @override
  Future<int> getDepositBalance({
    required String businessId,
    required String memberId,
  }) async => deposit;

  @override
  Future<List<DebtEntry>> listDebtHistory({
    required String businessId,
    required String memberId,
  }) async => List.unmodifiable(entries);

  @override
  Future<({DebtEntry? installmentEntry, InstallmentAllocation allocation})>
  recordInstallment({
    required String businessId,
    required String memberId,
    required int paymentAmountRupiah,
    LedgerSource source = LedgerSource.cash,
    InstallmentExcessAction excessAction = InstallmentExcessAction.reject,
    String? note,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final alloc = allocateInstallmentPayment(
      currentDebtBalance: balance,
      paymentAmount: paymentAmountRupiah,
      excessAction: excessAction,
    );
    balance -= alloc.debtPortionRupiah;
    deposit += alloc.depositPortionRupiah;
    lastAllocation = alloc;
    return (installmentEntry: null, allocation: alloc);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const session = UserSession(
    accountId: 'acc-1',
    name: 'Pak Budi',
    deviceId: 'dev-1',
    deviceCode: 'K7QD',
    activeMode: AppMode.collector,
    signedInAt: '2026-12-28T07:00:00Z',
    consentVersion: currentConsentVersion,
    consentAcceptedAt: '2026-12-28T07:00:00Z',
  );

  Widget wrap({
    required Widget child,
    required _InMemoryMemberRepo memberRepo,
    required _InMemoryDebtRepo debtRepo,
    ReceiptShareLauncher? launcher,
  }) {
    return ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(
          FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0)),
        ),
        businessRepositoryProvider.overrideWithValue(_InMemoryBusinessRepo()),
        memberRepositoryProvider.overrideWithValue(memberRepo),
        debtRepositoryProvider.overrideWithValue(debtRepo),
        if (launcher != null)
          receiptShareLauncherProvider.overrideWithValue(launcher),
        sessionControllerProvider.overrideWith(
          () => SessionController(initialSession: session),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('id'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: AppTheme.light(),
        home: child,
      ),
    );
  }

  testWidgets(
    'UC-10-T2: PayDebtScreen warns when installment exceeds debt, rejects by default, or saves excess as titipan',
    (tester) async {
      final memberRepo = _InMemoryMemberRepo(
        const Member(
          id: 'mem-1',
          businessId: 'biz-1',
          name: 'Pak Darto',
          whatsappNumber: '081234567890',
          invitationStatus: InvitationStatus.active,
          debtState: DebtState.normal,
          isActive: true,
          createdAt: '2026-12-01T00:00:00Z',
        ),
      );
      final debtRepo = _InMemoryDebtRepo(balance: 300000, entries: []);

      await tester.pumpWidget(
        wrap(
          memberRepo: memberRepo,
          debtRepo: debtRepo,
          child: const PayDebtScreen(businessId: 'biz-1', memberId: 'mem-1'),
        ),
      );
      await tester.pumpAndSettle();

      // Enter Rp400.000 (exceeds Rp300.000 debt).
      await tester.enterText(
        find.byKey(const Key('pay_debt_amount_field')),
        '400000',
      );
      await tester.pumpAndSettle();

      // Excess warning is shown.
      expect(find.byKey(const Key('pay_debt_excess_warning')), findsOneWidget);
      expect(find.textContaining('Rp300.000'), findsWidgets);

      // Default action is reject -> tapping submit rejects and keeps balance Rp300.000.
      await tester.tap(find.byKey(const Key('pay_debt_submit_button')));
      await tester.pumpAndSettle();
      expect(debtRepo.balance, 300000);
      expect(debtRepo.lastAllocation, isNull);

      // Select "Jadikan kelebihannya titipan (Rp100.000)" and submit.
      await tester.ensureVisible(
        find.byKey(const Key('pay_debt_excess_deposit')),
      );
      await tester.tap(find.byKey(const Key('pay_debt_excess_deposit')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pay_debt_submit_button')));
      await tester.pumpAndSettle();

      expect(debtRepo.balance, 0);
      expect(debtRepo.deposit, 100000);
      expect(debtRepo.lastAllocation?.depositPortionRupiah, 100000);
    },
  );

  testWidgets(
    'UC-10 K4, K5 & T7: DebtHistoryScreen opens agreement photo and builds WA detail (including member without WA)',
    (tester) async {
      Uri? openedUri;
      final launcher = ReceiptShareLauncher(
        launchExternalUri: (uri) async {
          openedUri = uri;
          return true;
        },
      );

      // Member WITHOUT WhatsApp number (`UC-10-T7` edge case).
      final memberRepo = _InMemoryMemberRepo(
        const Member(
          id: 'mem-1',
          businessId: 'biz-1',
          name: 'Pak Darto',
          whatsappNumber: null,
          invitationStatus: InvitationStatus.notInvited,
          debtState: DebtState.normal,
          isActive: true,
          createdAt: '2026-12-01T00:00:00Z',
        ),
      );
      final debtRepo = _InMemoryDebtRepo(
        balance: 500000,
        entries: const [
          DebtEntry(
            id: 'debt-new',
            businessId: 'biz-1',
            memberId: 'mem-1',
            type: LedgerEntryType.newDebt,
            amountRupiah: 300000,
            debtEffectRupiah: 300000,
            harvestEffectRupiah: 0,
            source: LedgerSource.cash,
            createdAt: '2026-12-28T08:00:00Z',
            isReversed: false,
            agreementPhotos: [
              AgreementPhoto(
                id: 'ph-1',
                ledgerEntryId: 'debt-new',
                businessId: 'biz-1',
                memberId: 'mem-1',
                photoPath: 'foto_kesepakatan/biz-1/ph-1.jpg',
                photoSource: AgreementPhotoSource.camera,
                createdAt: '2026-12-28T08:00:00Z',
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        wrap(
          memberRepo: memberRepo,
          debtRepo: debtRepo,
          launcher: launcher,
          child: const DebtHistoryScreen(
            businessId: 'biz-1',
            memberId: 'mem-1',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Balance shows Rp500.000.
      expect(
        tester.widget<Text>(find.byKey(const Key('debt_balance_value'))).data,
        'Rp500.000',
      );

      // K5: Open agreement photo directly from the history row.
      await tester.ensureVisible(
        find.byKey(const Key('debt_view_photos_debt-new')),
      );
      await tester.tap(find.byKey(const Key('debt_view_photos_debt-new')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('debt_photos_dialog')), findsOneWidget);
      expect(find.text('foto_kesepakatan/biz-1/ph-1.jpg'), findsOneWidget);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      // K4 & T7: Send detail opens WA with Rp300.000 and sisa Rp500.000 (works without WA number).
      await tester.ensureVisible(
        find.byKey(const Key('debt_send_wa_debt-new')),
      );
      await tester.tap(find.byKey(const Key('debt_send_wa_debt-new')));
      await tester.pumpAndSettle();

      expect(openedUri, isNotNull);
      expect(openedUri!.host, 'wa.me');
      expect(openedUri!.path, '/'); // No phone -> opens WA contact picker.
      final text = openedUri!.queryParameters['text'] ?? '';
      expect(text, contains('Rp300.000'));
      expect(text, contains('Rp500.000'));
      expect(text, isNot(contains('ph-1.jpg')));
    },
  );
}
