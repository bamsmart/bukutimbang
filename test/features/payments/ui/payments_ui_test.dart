import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:bukutimbang/features/payments/ui/duplicate_payments_screen.dart';
import 'package:bukutimbang/features/payments/ui/pay_receipt_screen.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/correction.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestSessionController extends SessionController {
  final UserSession _initial;
  _TestSessionController(this._initial);

  @override
  UserSession? build() => _initial;
}

class _InMemoryPaymentRepo implements PaymentRepository {
  final ReceiptPaymentSummary summary;
  List<DuplicatePaymentAlert> alerts;
  DuplicatePaymentResolution? lastDuplicateResolution;
  int? lastCashPaid;
  OverpaymentAction? lastOverpaymentAction;

  _InMemoryPaymentRepo({
    required this.summary,
    this.alerts = const [],
  });

  @override
  Future<ReceiptPaymentSummary?> getReceiptPaymentSummary(
    String receiptId,
  ) async => summary;

  @override
  Future<({String paymentGroupId, SingleReceiptPaymentPlan plan})> payReceipt({
    required String receiptId,
    int debtDeductionRupiah = 0,
    int depositUsedRupiah = 0,
    int cashOrTransferRupiah = 0,
    LedgerSource cashSource = LedgerSource.cash,
    int roundingDownRupiah = 0,
    int roundingUpRupiah = 0,
    OverpaymentAction? overpaymentAction,
    String? receiverOrNote,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    lastCashPaid = cashOrTransferRupiah;
    lastOverpaymentAction = overpaymentAction;
    final plan = HitungBayar.rencanakanBayarSatuNota(
      sisaTagihan: summary.remainingBillRupiah,
      totalNilai: summary.totalValueRupiah!,
      sisaUtang: summary.memberDebtBalanceRupiah,
      saldoTitipan: summary.memberDepositBalanceRupiah,
      jumlahBagianPemilik: summary.ownerSharesTotalRupiah,
      potongUtang: debtDeductionRupiah,
      pakaiTitipan: depositUsedRupiah,
      bayarTunai: cashOrTransferRupiah,
      pembulatanTurun: roundingDownRupiah,
      pembulatanNaik: roundingUpRupiah,
      aksiKelebihan: overpaymentAction,
    );
    return (paymentGroupId: 'grp-1', plan: plan);
  }

  @override
  Future<List<DuplicatePaymentAlert>> listDuplicatePaymentAlerts(
    String businessId,
  ) async => List.unmodifiable(alerts);

  @override
  Future<void> resolveDuplicatePayment({
    required String businessId,
    required String receiptId,
    required String targetPaymentGroupId,
    required DuplicatePaymentResolution resolution,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    lastDuplicateResolution = resolution;
    alerts = alerts.where((a) => a.receiptId != receiptId).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeReceiptRepo implements ReceiptRepository {
  List<OrphanedPaymentOnCancelledReceipt> orphans;
  String? convertedReceiptId;
  _FakeReceiptRepo(this.orphans);

  @override
  Future<List<OrphanedPaymentOnCancelledReceipt>>
  listOrphanedPaymentsOnCancelledReceipts(String businessId) async => orphans;

  @override
  Future<void> convertOrphanedPaymentToDeposit({
    required String receiptId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    convertedReceiptId = receiptId;
    orphans = const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const session = UserSession(
    accountId: 'acc-collector',
    name: 'Pak Bams',
    deviceId: 'dev-1',
    deviceCode: 'K7QD',
    signedInAt: '2026-12-28T00:00:00Z',
    activeMode: AppMode.collector,
    consentVersion: currentConsentVersion,
    consentAcceptedAt: '2026-12-28T00:00:00Z',
  );

  Widget wrap(
    Widget child,
    _InMemoryPaymentRepo repo, {
    _FakeReceiptRepo? receipts,
  }) {
    return ProviderScope(
      overrides: [
        sessionControllerProvider.overrideWith(
          () => _TestSessionController(session),
        ),
        paymentRepositoryProvider.overrideWithValue(repo),
        receiptRepositoryProvider.overrideWithValue(
          receipts ?? _FakeReceiptRepo(const []),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('id'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );
  }

  testWidgets('UC-11-T3 & K2: PayReceiptScreen blocks exceeding R6 owner-share cap and Rp1.000 rounding limit', (tester) async {
    final repo = _InMemoryPaymentRepo(
      summary: const ReceiptPaymentSummary(
        receiptId: 'nota-1',
        businessId: 'biz-1',
        rootReceiptId: 'nota-1',
        receiptNumber: 'K7QD-0001',
        memberId: 'mem-1',
        memberName: 'Pak Darto',
        memberDebtState: DebtState.normal,
        totalNettoGram: 95000,
        totalValueRupiah: 1330000,
        ownerSharesTotalRupiah: 665000,
        totalPaidRupiah: 0,
        remainingBillRupiah: 1330000,
        status: ReceiptPaymentStatus.unpaid,
        memberDebtBalanceRupiah: 1000000,
        memberDepositBalanceRupiah: 0,
        maxDebtDeductionRupiah: 665000,
        paymentGroups: [],
      ),
    );

    await tester.pumpWidget(wrap(const PayReceiptScreen(receiptId: 'nota-1'), repo));
    await tester.pumpAndSettle();

    // K2: Owner share note and Rp665.000 cap are shown.
    expect(find.byKey(const Key('pay_owner_share_note')), findsOneWidget);
    expect(find.textContaining('Rp665.000'), findsWidgets);

    // Entering debt deduction above Rp665.000 disables submit button.
    await tester.enterText(find.byKey(const Key('pay_debt_field')), '700000');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('pay_submit_button')))
          .onPressed,
      isNull,
    );

    // Returning to valid Rp665.000 re-enables submit.
    await tester.enterText(find.byKey(const Key('pay_debt_field')), '665000');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('pay_submit_button')))
          .onPressed,
      isNotNull,
    );

    // Rounding above Rp1.000 disables submit.
    await tester.ensureVisible(find.byKey(const Key('pay_round_down')));
    await tester.tap(find.byKey(const Key('pay_round_down')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('pay_rounding_field')), '1500');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('pay_submit_button')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('UC-11-T3 & K3: overpayment shows titipan/utang choices and submits cleanly', (tester) async {
    final repo = _InMemoryPaymentRepo(
      summary: const ReceiptPaymentSummary(
        receiptId: 'nota-2',
        businessId: 'biz-1',
        rootReceiptId: 'nota-2',
        receiptNumber: 'K7QD-0002',
        memberId: 'mem-1',
        memberName: 'Pak Darto',
        memberDebtState: DebtState.normal,
        totalNettoGram: 100000,
        totalValueRupiah: 1000000,
        ownerSharesTotalRupiah: 0,
        totalPaidRupiah: 0,
        remainingBillRupiah: 1000000,
        status: ReceiptPaymentStatus.unpaid,
        memberDebtBalanceRupiah: 0,
        memberDepositBalanceRupiah: 0,
        maxDebtDeductionRupiah: 0,
        paymentGroups: [],
      ),
    );

    await tester.pumpWidget(wrap(const PayReceiptScreen(receiptId: 'nota-2'), repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('pay_cash_field')), '1100000');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pay_overpayment_card')), findsOneWidget);
    await tester.tap(find.byKey(const Key('pay_submit_button')));
    await tester.pumpAndSettle();

    expect(repo.lastCashPaid, 1100000);
    expect(repo.lastOverpaymentAction, OverpaymentAction.deposit);
  });

  testWidgets('UC-13-T6: pembayaran di nota batal bisa jadi titipan', (
    tester,
  ) async {
    final receipts = _FakeReceiptRepo(const [
      OrphanedPaymentOnCancelledReceipt(
        receiptId: 'n-batal',
        rootReceiptId: 'n-batal',
        receiptNumber: 'HP01-0009',
        memberId: 'mem-1',
        memberName: 'Pak Darto',
        paymentDeviceCode: 'HP01',
        cancellationDeviceCode: 'HP02',
        paidAmountRupiah: 250000,
        paymentRowIds: ['r9'],
      ),
    ]);
    await tester.pumpWidget(
      wrap(
        const DuplicatePaymentsScreen(businessId: 'biz-1'),
        _InMemoryPaymentRepo(
          summary: const ReceiptPaymentSummary(
            receiptId: 'n-batal',
            businessId: 'biz-1',
            rootReceiptId: 'n-batal',
            receiptNumber: 'HP01-0009',
            memberId: 'mem-1',
            memberName: 'Pak Darto',
            memberDebtState: DebtState.normal,
            totalNettoGram: 0,
            totalValueRupiah: 0,
            ownerSharesTotalRupiah: 0,
            totalPaidRupiah: 250000,
            remainingBillRupiah: 0,
            status: ReceiptPaymentStatus.overpaid,
            memberDebtBalanceRupiah: 0,
            memberDepositBalanceRupiah: 0,
            maxDebtDeductionRupiah: 0,
            paymentGroups: [],
          ),
        ),
        receipts: receipts,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('250.000'), findsOneWidget);
    await tester.tap(find.byKey(const Key('orphan_to_deposit_n-batal')));
    await tester.pumpAndSettle();
    expect(receipts.convertedReceiptId, 'n-batal');
    expect(find.byKey(const Key('orphan_payment_n-batal')), findsNothing);
  });

  testWidgets('UC-11-T4: DuplicatePaymentsScreen lets owner choose deposit or reversal', (tester) async {
    const grp = PaymentGroupSummary(
      groupId: 'grp-2',
      deviceCode: 'HP02',
      createdAt: '2026-12-28T09:05:00Z',
      primarySource: LedgerSource.cash,
      cashOrTransferRupiah: 1000000,
      debtDeductionRupiah: 0,
      depositUsedRupiah: 0,
      roundingDownRupiah: 0,
      roundingUpRupiah: 0,
      isCancelled: false,
      rowIds: ['r2'],
    );
    final repo = _InMemoryPaymentRepo(
      summary: const ReceiptPaymentSummary(
        receiptId: 'nota-dup',
        businessId: 'biz-1',
        rootReceiptId: 'nota-dup',
        receiptNumber: 'HP01-0001',
        memberId: 'mem-1',
        memberName: 'Pak Darto',
        memberDebtState: DebtState.normal,
        totalNettoGram: 100000,
        totalValueRupiah: 1000000,
        ownerSharesTotalRupiah: 0,
        totalPaidRupiah: 2000000,
        remainingBillRupiah: -1000000,
        status: ReceiptPaymentStatus.overpaid,
        memberDebtBalanceRupiah: 0,
        memberDepositBalanceRupiah: 0,
        maxDebtDeductionRupiah: 0,
        paymentGroups: [grp],
      ),
      alerts: const [
        DuplicatePaymentAlert(
          receiptId: 'nota-dup',
          rootReceiptId: 'nota-dup',
          receiptNumber: 'HP01-0001',
          memberId: 'mem-1',
          memberName: 'Pak Darto',
          overpaidRupiah: 1000000,
          deviceCodes: ['HP01', 'HP02'],
          paymentGroups: [grp],
        ),
      ],
    );

    await tester.pumpWidget(
      wrap(const DuplicatePaymentsScreen(businessId: 'biz-1'), repo),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('duplicate_alert_nota-dup')), findsOneWidget);
    await tester.tap(find.byKey(const Key('dup_both_paid_nota-dup')));
    await tester.pumpAndSettle();

    expect(
      repo.lastDuplicateResolution,
      DuplicatePaymentResolution.bothPaidToDeposit,
    );
    expect(find.byKey(const Key('duplicate_alert_nota-dup')), findsNothing);
  });
}
