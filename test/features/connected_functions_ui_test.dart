import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/kasbon/data/kasbon_repository.dart';
import 'package:bukutimbang/features/kasbon/domain/kasbon_models.dart';
import 'package:bukutimbang/features/kasbon/ui/plot_kasbon_screen.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart'
    hide AgreementMethod;
import 'package:bukutimbang/features/points/data/points_repository.dart';
import 'package:bukutimbang/features/points/domain/points_calculator.dart';
import 'package:bukutimbang/features/points/ui/points_screen.dart';
import 'package:bukutimbang/features/settlement/data/settlement_repository.dart';
import 'package:bukutimbang/features/settlement/domain/settlement_calculator.dart';
import 'package:bukutimbang/features/settlement/ui/settlement_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Buttons for functions that had no way in from any screen (UC-24, 32, 33).
class _Session extends SessionController {
  @override
  UserSession? build() => const UserSession(
    accountId: 'akun-1',
    name: 'Ratna',
    deviceId: 'dev-1',
    deviceCode: 'K7QD',
    signedInAt: '2026-12-28T00:00:00Z',
    activeMode: AppMode.owner,
    consentVersion: currentConsentVersion,
    consentAcceptedAt: '2026-12-28T00:00:00Z',
  );
}

class _Settlement implements SettlementRepository {
  SettlementRecord? record;
  bool paid = false;
  LedgerSource? paidWith;
  int? soldGram;
  int? deduction;
  _Settlement(this.record);

  @override
  Future<SettlementRecord?> refreshOpenSettlement({
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
  }) async => record;
  @override
  Future<TenancyStatus?> getTenancyStatus(String tenancyId) async =>
      TenancyStatus.settling;
  @override
  Future<bool> workerAgreesOnPaper(String tenancyId) async => false;
  @override
  Future<bool> isSettlementPaid(String settlementId) async => paid;
  @override
  Future<SettlementRecord> updateLoanDeduction({
    required String tenancyId,
    required int loanDeductionRupiah,
  }) async {
    deduction = loanDeductionRupiah;
    return record!;
  }

  @override
  Future<void> recordSettlementPayment({
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    LedgerSource source = LedgerSource.transfer,
  }) async => paidWith = source;
  @override
  Future<({int ownerShareRupiah, String plotReceiptId, int workerShareRupiah})>
  recordPostStopSaleOfOldHarvest({
    required String harvestId,
    required String saleDateYmd,
    required String collectorName,
    required int nettoGram,
    required int pricePerKg,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    soldGram = nettoGram;
    return (plotReceiptId: 'n', ownerShareRupiah: 1, workerShareRupiah: 1);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Garden implements GardenRepository {
  @override
  Future<List<HarvestRemainingSummary>> listHarvestsWithRemaining({
    required List<String> tenancyIds,
    String? plotIdFilter,
  }) async => const [
    HarvestRemainingSummary(
      harvest: HarvestRecord(
        id: 'p1',
        plotId: 'l1',
        tenancyId: 'g1',
        timeIso: '2026-07-09T07:00:00Z',
        fieldWeightGram: 50000,
        state: HarvestState.diKebun,
        createdAt: '2026-07-09T07:00:00Z',
      ),
      soldGram: 0,
    ),
  ];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Kasbon implements KasbonRepository {
  final calls = <String>[];
  @override
  dynamic noSuchMethod(Invocation i) {
    calls.add(
      '${i.memberName.toString().split('"')[1]} '
      '${i.namedArguments[#amountRupiah] ?? i.namedArguments[#reason]}',
    );
    return Future<KasbonRecord>.value(_loan);
  }
}

class _Points implements PointsRepository {
  String? sentReason;
  String? sentRowId;
  bool? accepted;
  @override
  Future<String> submitExcuse({
    required String plotId,
    required String tenancyId,
    required ReportingHabit habit,
    required String tableName,
    required String rowId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    sentReason = reason;
    sentRowId = rowId;
    return 'x';
  }

  @override
  Future<void> respondToExcuse({
    required String excuseId,
    required bool accept,
    required String actorAccountId,
  }) async => accepted = accept;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _loan = KasbonRecord(
  id: 'k1',
  party: KasbonParty.plotOwner,
  requestedBy: KasbonRequester.lender,
  isOpeningBalance: false,
  requestedAmountRupiah: 200000,
  approvedAmountRupiah: 200000,
  status: KasbonStatus.received,
  agreementMethod: AgreementMethod.app,
  createdAt: '2026-07-01T00:00:00Z',
  createdBy: 'akun-1',
);

SettlementRecord _settlement({bool approved = false}) => SettlementRecord(
  id: 's1',
  plotId: 'l1',
  tenancyId: 'g1',
  remainingShareRupiah: 0,
  reimbursementRupiah: 150000,
  totalLoanRupiah: 200000,
  loanDeductionRupiah: 200000,
  ownerPaysRupiah: -50000,
  ownerApprovedAt: approved ? '2026-07-10T00:00:00Z' : null,
  workerApprovedAt: approved ? '2026-07-10T00:00:00Z' : null,
  createdAt: '2026-07-10T00:00:00Z',
);

void main() {
  // Tall enough that every button is built.
  Future<void> show(WidgetTester tester, Widget home, List<Object> o) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionControllerProvider.overrideWith(_Session.new),
          ...o.cast(),
        ],
        child: MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder key(String k) => find.byKey(Key(k));
  Future<void> tap(WidgetTester tester, String k) async {
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  group('UC-24 penyelesaian', () {
    const args = SettlementScreenArgs(
      tenancyId: 'g1',
      isOwner: true,
      actorAccountId: 'akun-1',
      deviceCode: 'K7QD',
    );
    List<Object> repos(_Settlement s) => [
      settlementRepositoryProvider.overrideWithValue(s),
      gardenRepositoryProvider.overrideWithValue(_Garden()),
    ];

    testWidgets('potongan pinjaman dan panen lama bisa diisi', (tester) async {
      final repo = _Settlement(_settlement());
      await show(tester, const SettlementScreen(args: args), repos(repo));

      await tap(tester, 'settlement_edit_loan_button');
      await tester.enterText(key('settlement_loan_deduction_field'), '300000');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(repo.deduction, isNull);
      await tap(tester, 'settlement_edit_loan_button');
      await tester.enterText(key('settlement_loan_deduction_field'), '100000');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(repo.deduction, 100000);

      await tap(tester, 'sell_old_harvest_p1');
      await tap(tester, 'old_harvest_save_button');
      expect(key('old_harvest_error_text'), findsOneWidget);
      await tester.enterText(key('old_harvest_collector_field'), 'Pak Jaya');
      await tester.enterText(key('old_harvest_weight_field'), '48,5');
      await tester.enterText(key('old_harvest_price_field'), '14.000');
      await tap(tester, 'old_harvest_save_button');
      expect(repo.soldGram, 48500);
      expect(key('settlement_record_payment_button'), findsNothing);
      expect(key('settlement_paper_approve_button'), findsNothing);
    });

    testWidgets('pembayaran akhir dicatat setelah keduanya setuju', (
      tester,
    ) async {
      final repo = _Settlement(_settlement(approved: true));
      await show(tester, const SettlementScreen(args: args), repos(repo));
      await tap(tester, 'settlement_record_payment_button');
      await tap(tester, 'settlement_pay_cash');
      expect(repo.paidWith, LedgerSource.cash);
      expect(key('settlement_paid_text'), findsOneWidget);
      expect(key('settlement_record_payment_button'), findsNothing);
    });

    testWidgets('tanpa penyelesaian tampil penjelasan', (tester) async {
      await show(
        tester,
        const SettlementScreen(args: args),
        repos(_Settlement(null)),
      );
      expect(key('settlement_not_found_text'), findsOneWidget);
    });
  });

  group('UC-33 kasbon dicatat pemilik', () {
    PlotKasbonSummary summary({bool hasAccount = true}) => PlotKasbonSummary(
      plotId: 'l1',
      plotName: 'Kebun Simpang',
      tenancyId: 'g1',
      workerName: 'Budi',
      workerHasAccount: hasAccount,
      tenancyIsActive: true,
      remainingBalanceRupiah: 200000,
      averageWorkerShare3MonthsRupiah: 0,
      requests: const [_loan],
    );
    Future<_Kasbon> open(
      WidgetTester tester, {
      bool isOwner = true,
      bool hasAccount = true,
    }) async {
      final repo = _Kasbon();
      await show(
        tester,
        PlotKasbonScreen(
          args: PlotKasbonScreenArgs(
            tenancyId: 'g1',
            isOwner: isOwner,
            preloadedSummary: summary(hasAccount: hasAccount),
            onPickPhoto: (_) async => '/tmp/foto.jpg',
          ),
        ),
        [kasbonRepositoryProvider.overrideWithValue(repo)],
      );
      return repo;
    }

    testWidgets('uang baru, kasbon lama, dan salah catat', (tester) async {
      final repo = await open(tester);
      await tap(tester, 'kasbon_owner_record_button');
      await tester.enterText(key('owner_kasbon_amount_field'), '200000');
      await tester.enterText(key('owner_kasbon_purpose_field'), 'Obat');
      await tap(tester, 'owner_kasbon_save_button');

      await tap(tester, 'kasbon_owner_record_button');
      await tap(tester, 'owner_kasbon_kind_opening');
      await tester.enterText(key('owner_kasbon_amount_field'), '150000');
      await tap(tester, 'owner_kasbon_save_button');
      expect(key('owner_kasbon_error_text'), findsOneWidget);
      await tap(tester, 'owner_kasbon_photo_button');
      await tap(tester, 'owner_kasbon_save_button');

      await tap(tester, 'kasbon_cancel_received_k1');
      await tester.enterText(key('kasbon_cancel_received_field'), 'Salah');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(repo.calls, [
        'createOwnerInitiatedKasbon 200000',
        'recordOpeningBalance 150000',
        'cancelReceivedKasbonWithReversal Salah',
      ]);
    });

    testWidgets('penggarap tanpa akun wajib foto kertas', (tester) async {
      final repo = await open(tester, hasAccount: false);
      await tap(tester, 'kasbon_owner_record_button');
      expect(key('owner_kasbon_kind_new'), findsNothing);
      await tester.enterText(key('owner_kasbon_amount_field'), '50000');
      await tester.enterText(key('owner_kasbon_purpose_field'), 'Bensin');
      await tap(tester, 'owner_kasbon_save_button');
      expect(repo.calls, isEmpty);
      await tap(tester, 'owner_kasbon_photo_button');
      await tap(tester, 'owner_kasbon_save_button');
      expect(repo.calls, ['recordPaperKasbonForNoAccountWorker 50000']);
    });

    testWidgets('penggarap tidak melihat tombol pemilik', (tester) async {
      await open(tester, isOwner: false);
      expect(key('kasbon_owner_record_button'), findsNothing);
      expect(key('kasbon_cancel_received_k1'), findsNothing);
    });
  });

  group('UC-32 alasan terlambat', () {
    const late = HabitObligationDetail(
      habit: ReportingHabit.kabar,
      tableName: 'kabar_panen',
      rowId: '2026-07-06',
      dateYmd: '2026-07-06',
      isOnTime: false,
      summary: 'Kabar minggu 2026-07-06',
      excuseRowId: 'id-minggu',
    );
    const tally = HabitTally(onTime: 0, required: 1);
    const report = TenancyPointsReport(
      plotId: 'l1',
      plotName: 'Kebun Simpang',
      tenancyId: 'g1',
      workerName: 'Budi',
      workerHasAccount: true,
      ownerFarmsOwnPlot: false,
      monthYm: '2026-07',
      isClosed: false,
      habits: MonthlyHabitsInput(
        kabar: tally,
        panen: tally,
        jual: tally,
        setor: tally,
        kerja: tally,
        jawab: tally,
      ),
      result: MonthlyPointsResult(
        score: 0,
        tier: DiligenceTier.needsHelp,
        bonusMaxRupiah: 0,
        bonusRupiah: 0,
        bonusStatus: MonthlyBonusStatus.noBonus,
        habitBp: {},
      ),
      details: [late],
      ownerPromise: OwnerPromiseSummary(
        remittancesConfirmedWithin3Days: 0,
        totalRemittancesConfirmed: 0,
        questionsAnsweredWithin3Days: 0,
        totalQuestionsAnswered: 0,
      ),
      suggestRelaxation: false,
    );
    const waiting = LateExcuse(
      id: 'a1',
      habit: ReportingHabit.kabar,
      tableName: 'kabar_panen',
      rowId: 'id-minggu',
      reason: 'Sinyal hilang',
    );

    Future<_Points> open(
      WidgetTester tester, {
      required bool isOwner,
      List<LateExcuse> excuses = const [],
    }) async {
      final repo = _Points();
      await show(
        tester,
        PointsScreen(
          args: PointsScreenArgs(
            tenancyId: 'g1',
            monthYm: '2026-07',
            isOwner: isOwner,
            preloadedReport: report,
            preloadedExcuses: excuses,
          ),
        ),
        [pointsRepositoryProvider.overrideWithValue(repo)],
      );
      return repo;
    }

    testWidgets('penggarap menulis alasan', (tester) async {
      final repo = await open(tester, isOwner: false);
      await tap(tester, 'points_write_excuse_2026-07-06');
      await tester.enterText(key('points_excuse_field'), 'Sinyal hilang');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(repo.sentReason, 'Sinyal hilang');
      expect(repo.sentRowId, 'id-minggu');
    });

    testWidgets('pemilik menjawab, penggarap melihat menunggu', (tester) async {
      final repo = await open(tester, isOwner: true, excuses: [waiting]);
      expect(key('points_write_excuse_2026-07-06'), findsNothing);
      await tap(tester, 'points_excuse_accept_a1');
      expect(repo.accepted, isTrue);

      await open(tester, isOwner: false, excuses: [waiting]);
      expect(key('points_excuse_card'), findsNothing);
      expect(key('points_excuse_status_2026-07-06'), findsOneWidget);
    });
  });
}
