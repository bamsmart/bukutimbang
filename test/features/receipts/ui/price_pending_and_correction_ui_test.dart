import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/correction.dart';
import 'package:bukutimbang/features/receipts/domain/price_pending.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/features/receipts/ui/price_pending_list_screen.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_chain_section.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_correction_screen.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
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

class _InMemoryReceiptRepo implements ReceiptRepository {
  List<PendingPriceReceiptSummary> pendingList;
  ReceiptDetail? detail;
  Map<String, int>? lastFilledPrices;
  String? lastCorrectionReason;

  _InMemoryReceiptRepo({
    this.pendingList = const [],
    this.detail,
  });

  @override
  Future<List<PendingPriceReceiptSummary>> listPricePendingReceipts(
    String businessId,
  ) async => List.unmodifiable(pendingList);

  @override
  Future<List<PriceFillOutcome>> fillPendingPrices({
    required String businessId,
    required List<String> receiptIds,
    required Map<String, int> pricePerKgByQualityId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    lastFilledPrices = Map.of(pricePerKgByQualityId);
    final outcomes = pendingList
        .where((r) => receiptIds.contains(r.receiptId))
        .map(
          (r) => evaluatePriceFillForReceipt(
            receipt: r,
            pricePerKgByQualityId: pricePerKgByQualityId,
          ),
        )
        .toList();
    pendingList = pendingList
        .where(
          (r) => !outcomes.any((o) => o.receiptId == r.receiptId && o.becomesLocked),
        )
        .toList();
    return outcomes;
  }

  @override
  Future<ReceiptDetail?> getReceiptDetail(String receiptId) async => detail;

  @override
  Future<List<CorrectionComparison>> correctMultipleReceipts({
    required String businessId,
    required List<String> receiptIds,
    required String reason,
    int? newPricePerKg,
    Map<String, int> newPricePerKgByQualityId = const {},
    String? targetQualityId,
    int? weightDeltaGram,
    required String actorAccountId,
    required String deviceCode,
    Future<void> Function(int index)? onBeforeEachForTest,
  }) async {
    lastCorrectionReason = reason;
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const session = UserSession(
    accountId: 'acc-1',
    name: 'Pak Bams',
    deviceId: 'dev-1',
    deviceCode: 'K7QD',
    signedInAt: '2026-12-28T00:00:00Z',
    activeMode: AppMode.collector,
    consentVersion: currentConsentVersion,
    consentAcceptedAt: '2026-12-28T00:00:00Z',
  );

  Widget wrap(Widget child, _InMemoryReceiptRepo repo) {
    return ProviderScope(
      overrides: [
        sessionControllerProvider.overrideWith(
          () => _TestSessionController(session),
        ),
        receiptRepositoryProvider.overrideWithValue(repo),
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

  testWidgets('UC-12-T2 & T4: PricePendingListScreen shows 3 receipts / 2 qualities as Menunggu harga (never Rp0) and bulk-fills prices', (tester) async {
    final repo = _InMemoryReceiptRepo(
      pendingList: const [
        PendingPriceReceiptSummary(
          receiptId: 'r1',
          rootReceiptId: 'r1',
          number: 'K7QD-0001',
          memberId: 'm1',
          memberName: 'Pak Darto',
          sessionDateYmd: '2026-12-28',
          totalNettoGram: 95000,
          adjustmentRupiah: 0,
          advancePaidRupiah: 500000,
          items: [
            PendingWeighingSnapshot(
              itemId: 'i1',
              qualityId: 'qA',
              qualityName: 'Bagus',
              nettoGram: 95000,
            ),
          ],
        ),
        PendingPriceReceiptSummary(
          receiptId: 'r2',
          rootReceiptId: 'r2',
          number: 'K7QD-0002',
          memberId: 'm2',
          memberName: 'Bu Sari',
          sessionDateYmd: '2026-12-28',
          totalNettoGram: 50000,
          adjustmentRupiah: 0,
          advancePaidRupiah: 0,
          items: [
            PendingWeighingSnapshot(
              itemId: 'i2',
              qualityId: 'qA',
              qualityName: 'Bagus',
              nettoGram: 30000,
            ),
            PendingWeighingSnapshot(
              itemId: 'i3',
              qualityId: 'qB',
              qualityName: 'Biasa',
              nettoGram: 20000,
            ),
          ],
        ),
        PendingPriceReceiptSummary(
          receiptId: 'r3',
          rootReceiptId: 'r3',
          number: 'K7QD-0003',
          memberId: 'm3',
          memberName: 'Pak Yanto',
          sessionDateYmd: '2026-12-28',
          totalNettoGram: 40000,
          adjustmentRupiah: 0,
          advancePaidRupiah: 0,
          items: [
            PendingWeighingSnapshot(
              itemId: 'i4',
              qualityId: 'qB',
              qualityName: 'Biasa',
              nettoGram: 40000,
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      wrap(const PricePendingListScreen(businessId: 'biz-1'), repo),
    );
    await tester.pumpAndSettle();

    // T4: Displays "Menunggu harga" and NEVER "Rp0".
    expect(find.textContaining('Menunggu harga'), findsNWidgets(3));
    expect(find.textContaining('Rp0'), findsNothing);

    // Fill both qualities and submit.
    await tester.enterText(
      find.byKey(const Key('pending_price_field_qA')),
      '14000',
    );
    await tester.enterText(
      find.byKey(const Key('pending_price_field_qB')),
      '12000',
    );
    await tester.pumpAndSettle();

    // Live preview for r1 shows Rp1.330.000 and remaining Rp830.000 (K1).
    expect(find.textContaining('Rp1.330.000'), findsOneWidget);
    expect(find.textContaining('Rp830.000'), findsOneWidget);

    await tester.tap(find.byKey(const Key('pending_price_submit_button')));
    await tester.pumpAndSettle();

    expect(repo.lastFilledPrices, {'qA': 14000, 'qB': 12000});
  });

  testWidgets('UC-13-T2: ReceiptCorrectionScreen blocks submission without mandatory reason', (tester) async {
    final repo = _InMemoryReceiptRepo(
      detail: const ReceiptDetail(
        receipt: Receipt(
          id: 'n1',
          businessId: 'biz-1',
          sessionId: 's1',
          memberId: 'm1',
          number: 'K7QD-0001',
          status: ReceiptStatus.locked,
          totalNettoGram: 95000,
          adjustmentRupiah: 0,
          totalValueRupiah: 1330000,
          rootReceiptId: 'n1',
          createdAt: '2026-12-28T08:00:00Z',
          deviceCode: 'K7QD',
        ),
        businessName: 'Timbangan Karet',
        locationName: 'Rumah Yu Sri',
        sessionDateYmd: '2026-12-28',
        memberName: 'Pak Darto',
        lines: [
          ReceiptWeighingLine(
            item: WeighingItem(
              id: 'w1',
              businessId: 'biz-1',
              receiptId: 'n1',
              sequence: 1,
              qualityId: 'qA',
              brutoGram: 95000,
              taraGram: 0,
              sackCount: 0,
              deductionGram: 0,
              nettoGram: 95000,
              pricePerKg: 14000,
              valueRupiah: 1330000,
            ),
            qualityName: 'Bagus',
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      wrap(const ReceiptCorrectionScreen(receiptId: 'n1'), repo),
    );
    await tester.pumpAndSettle();

    // Without reason, submit button MUST be disabled.
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('correction_submit_button')))
          .onPressed,
      isNull,
    );

    // Filling reason enables submit button.
    await tester.enterText(
      find.byKey(const Key('correction_reason_field')),
      'Harga salah ketik',
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('correction_submit_button')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('UC-13-T3: ReceiptChainSection renders 2 consecutive corrections with status badges', (tester) async {
    const chain = [
      Receipt(
        id: 'n1',
        businessId: 'biz-1',
        sessionId: 's1',
        memberId: 'm1',
        number: 'K7QD-0001',
        status: ReceiptStatus.cancelled,
        totalNettoGram: 50000,
        adjustmentRupiah: 0,
        totalValueRupiah: 500000,
        rootReceiptId: 'n1',
        createdAt: '2026-12-28T08:00:00Z',
        deviceCode: 'K7QD',
      ),
      Receipt(
        id: 'n2',
        businessId: 'biz-1',
        sessionId: 's1',
        memberId: 'm1',
        number: 'K7QD-0002',
        status: ReceiptStatus.cancelled,
        totalNettoGram: 50000,
        adjustmentRupiah: 0,
        totalValueRupiah: 550000,
        rootReceiptId: 'n1',
        correctsReceiptId: 'n1',
        correctionReason: 'Koreksi 1',
        createdAt: '2026-12-28T08:05:00Z',
        deviceCode: 'K7QD',
      ),
      Receipt(
        id: 'n3',
        businessId: 'biz-1',
        sessionId: 's1',
        memberId: 'm1',
        number: 'K7QD-0003',
        status: ReceiptStatus.locked,
        totalNettoGram: 50000,
        adjustmentRupiah: 0,
        totalValueRupiah: 600000,
        rootReceiptId: 'n1',
        correctsReceiptId: 'n2',
        correctionReason: 'Koreksi 2',
        createdAt: '2026-12-28T08:10:00Z',
        deviceCode: 'K7QD',
      ),
    ];

    await tester.pumpWidget(
      wrap(
        const Scaffold(
          body: ReceiptChainSection(
            chain: chain,
            currentReceiptId: 'n3',
          ),
        ),
        _InMemoryReceiptRepo(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('chain_receipt_n1')), findsOneWidget);
    expect(find.byKey(const Key('chain_receipt_n2')), findsOneWidget);
    expect(find.byKey(const Key('chain_receipt_n3')), findsOneWidget);
    expect(find.text('Dibatalkan'), findsNWidgets(2));
    expect(find.text('Berlaku'), findsOneWidget);
  });
}
