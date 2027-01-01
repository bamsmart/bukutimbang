import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/data/collector_home_repository.dart';
import 'package:bukutimbang/features/deductions/data/deduction_repository.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryBusinessRepo implements BusinessRepository {
  Business business = const Business(
    id: 'biz-1',
    name: 'Timbangan Karet',
    commodity: Commodity.rubber,
    ownerAccountId: 'acc-1',
    roundingGram: 0,
    canOverrideDeduction: true,
    maxDeductionBp: null,
  );

  @override
  Future<Business?> getPrimaryBusiness(String ownerAccountId) async => business;

  @override
  Future<List<WeighingLocation>> listLocations(String businessId) async =>
      const [
        WeighingLocation(
          id: 'loc-1',
          businessId: 'biz-1',
          name: 'Rumah Yu Sri',
          isActive: true,
        ),
      ];

  @override
  Future<List<QualityGrade>> listQualities(String businessId) async => const [
    QualityGrade(
      id: 'qual-1',
      businessId: 'biz-1',
      name: 'Umum',
      isActive: true,
    ),
  ];

  @override
  Future<List<ChangeHistoryEntry>> listChangeHistory(String businessId) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCollectorHomeRepo implements CollectorHomeRepository {
  @override
  Future<CollectorDailySummary> loadDailySummary({
    required String businessId,
    required String dateIsoYmd,
  }) async => const CollectorDailySummary();
}

class _FakeMemberRepo implements MemberRepository {
  @override
  Future<List<Member>> listForWeighingPicker({
    required String businessId,
    String? query,
  }) async => const [];

  @override
  Future<List<Member>> listMembers({
    required String businessId,
    String? query,
    bool activeOnly = false,
  }) async => const [
    Member(
      id: 'mem-budi',
      businessId: 'biz-1',
      name: 'Budi',
      invitationStatus: InvitationStatus.notInvited,
      debtState: DebtState.normal,
      isActive: true,
      createdAt: '2026-12-01',
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _InMemoryDeductionRepo implements DeductionRepository {
  final _InMemoryBusinessRepo businessRepo;
  final List<DeductionRule> rules = [];
  int _seq = 0;

  _InMemoryDeductionRepo(this.businessRepo);

  @override
  Future<List<DeductionRule>> listRules({
    required String businessId,
    bool activeOnlyOnDate = false,
    String? dateYmd,
  }) async => List.unmodifiable(rules);

  @override
  Future<DeductionRule> saveRule({
    required String businessId,
    String? locationId,
    String? qualityId,
    String? memberId,
    required String name,
    required DeductionMethod method,
    required int value,
    required String validFrom,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    _seq++;
    final rule = DeductionRule(
      id: 'rule-$_seq',
      businessId: businessId,
      locationId: locationId,
      qualityId: qualityId,
      memberId: memberId,
      name: name.trim(),
      method: method,
      value: value,
      validFrom: validFrom,
      createdAt: '2026-12-28T08:00:00Z',
    );
    rules.add(rule);
    return rule;
  }

  @override
  Future<void> updateBusinessDeductionSettings({
    required String businessId,
    required int roundingGram,
    required bool canOverrideDeduction,
    int? maxDeductionBp,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    businessRepo.business = Business(
      id: businessRepo.business.id,
      name: businessRepo.business.name,
      commodity: businessRepo.business.commodity,
      ownerAccountId: businessRepo.business.ownerAccountId,
      roundingGram: roundingGram,
      canOverrideDeduction: canOverrideDeduction,
      maxDeductionBp: canOverrideDeduction ? maxDeductionBp : null,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Widget buildApp({
    required _InMemoryBusinessRepo businessRepo,
    required _InMemoryDeductionRepo deductionRepo,
  }) {
    final session = UserSession(
      accountId: 'acc-1',
      name: 'Pak Budi',
      deviceId: 'dev-1',
      deviceCode: 'K7QD',
      activeMode: AppMode.collector,
      signedInAt: '2026-12-28T07:00:00Z',
      consentVersion: currentConsentVersion,
      consentAcceptedAt: '2026-12-28T07:00:00Z',
    );

    return ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(
          FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0)),
        ),
        businessRepositoryProvider.overrideWithValue(businessRepo),
        collectorHomeRepositoryProvider.overrideWithValue(
          _FakeCollectorHomeRepo(),
        ),
        memberRepositoryProvider.overrideWithValue(_FakeMemberRepo()),
        deductionRepositoryProvider.overrideWithValue(deductionRepo),
        sessionControllerProvider.overrideWith(
          () => SessionController(initialSession: session),
        ),
      ],
      child: const BukuTimbangApp(),
    );
  }

  testWidgets('daftar potongan menyebut untuk siapa aturannya', (tester) async {
    final businessRepo = _InMemoryBusinessRepo();
    final deductionRepo = _InMemoryDeductionRepo(businessRepo);
    for (final (member, value) in [(null, 500), ('mem-budi', 300)]) {
      await deductionRepo.saveRule(
        businessId: 'biz-1',
        memberId: member,
        name: 'Air',
        method: DeductionMethod.percent,
        value: value,
        validFrom: '2026-12-01',
        actorAccountId: 'acc-1',
        deviceCode: 'K7QD',
      );
    }
    await tester.pumpWidget(
      buildApp(businessRepo: businessRepo, deductionRepo: deductionRepo),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav_business_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_open_deductions_tile')));
    await tester.pumpAndSettle();
    expect(find.text('Semua bisnis'), findsOneWidget);
    expect(find.text('Anggota: Budi'), findsOneWidget);
  });

  testWidgets(
    'UC-07-T4 & T5: live 100 kg example updates on typing, and override switch toggles max limit',
    (tester) async {
      final businessRepo = _InMemoryBusinessRepo();
      final deductionRepo = _InMemoryDeductionRepo(businessRepo);

      await tester.pumpWidget(
        buildApp(businessRepo: businessRepo, deductionRepo: deductionRepo),
      );
      await tester.pumpAndSettle();

      // Navigate Settings -> Deductions.
      await tester.tap(find.byKey(const Key('nav_business_settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_open_deductions_tile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('deductions_screen')), findsOneWidget);

      // UC-07-T5: Toggle override switch OFF -> max limit TextField becomes disabled.
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('deductions_max_limit_field')))
            .enabled,
        isTrue,
      );
      await tester.tap(
        find.byKey(const Key('deductions_allow_override_switch')),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('deductions_max_limit_field')))
            .enabled,
        isFalse,
      );

      // Save settings with override OFF and rounding 100g.
      await tester.tap(find.byKey(const Key('rounding_100')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('deductions_save_settings_button')),
      );
      await tester.pumpAndSettle();
      expect(businessRepo.business.canOverrideDeduction, isFalse);
      expect(businessRepo.business.roundingGram, 100);

      // Toggle override back ON -> max limit TextField becomes enabled.
      await tester.tap(
        find.byKey(const Key('deductions_allow_override_switch')),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('deductions_max_limit_field')))
            .enabled,
        isTrue,
      );

      // UC-07-T4: Open add deduction form and check live 100 kg preview.
      await tester.tap(find.byKey(const Key('deductions_add_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('deduction_form_screen')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('deduction_name_field')),
        'Air',
      );
      await tester.enterText(
        find.byKey(const Key('deduction_value_field')),
        '5',
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Text>(find.byKey(const Key('deduction_example_text')))
            .data,
        contains('5 kg'),
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('deduction_example_text')))
            .data,
        contains('95 kg'),
      );

      // Change value to 8% -> live preview updates to 8 kg / 92 kg.
      await tester.enterText(
        find.byKey(const Key('deduction_value_field')),
        '8',
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('deduction_example_text')))
            .data,
        contains('8 kg'),
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('deduction_example_text')))
            .data,
        contains('92 kg'),
      );

      // Save rule and verify it appears in the list.
      await tester.tap(find.byKey(const Key('deduction_save_button')));
      await tester.pumpAndSettle();
      expect(deductionRepo.rules, hasLength(1));
      expect(deductionRepo.rules.single.value, 800);
      expect(find.text('Air'), findsOneWidget);
      expect(find.text('8%'), findsOneWidget);
    },
  );
}
