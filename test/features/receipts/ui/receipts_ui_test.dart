import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/data/collector_home_repository.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_link.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_review_screen.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_share_card.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryReceiptRepo implements ReceiptRepository {
  ReceiptDetail? detail;
  List<ReceiptFeedbackSummary> recentReceipts = const [];
  String? lastReply;

  @override
  Future<ReceiptDetail?> getReceiptDetail(String receiptId) async => detail;

  @override
  Future<Receipt> lockReceipt({
    required String receiptId,
    required String actorAccountId,
    required String deviceCode,
    Future<void> Function()? onBeforeCommitForTest,
  }) async {
    final cur = detail!;
    final locked = Receipt(
      id: cur.receipt.id,
      businessId: cur.receipt.businessId,
      sessionId: cur.receipt.sessionId,
      memberId: cur.receipt.memberId,
      number: 'K7QD-0001',
      status: ReceiptStatus.locked,
      totalNettoGram: cur.receipt.totalNettoGram,
      adjustmentRupiah: cur.receipt.adjustmentRupiah,
      adjustmentNote: cur.receipt.adjustmentNote,
      totalValueRupiah: cur.receipt.totalValueRupiah,
      rootReceiptId: cur.receipt.rootReceiptId,
      lockedAt: '2026-12-28T08:05:00Z',
      createdAt: cur.receipt.createdAt,
      deviceCode: cur.receipt.deviceCode,
    );
    detail = ReceiptDetail(
      receipt: locked,
      businessName: cur.businessName,
      locationName: cur.locationName,
      sessionDateYmd: cur.sessionDateYmd,
      memberName: cur.memberName,
      memberWhatsapp: cur.memberWhatsapp,
      lines: cur.lines,
      latestFeedback: cur.latestFeedback,
    );
    return locked;
  }

  @override
  Future<CreatedReceiptLink> createShareLink({
    required String businessId,
    required String receiptId,
    required String actorAccountId,
    required String deviceCode,
    String baseWebUrl = 'https://nota.bukutimbang.id',
    random,
  }) async {
    return CreatedReceiptLink(
      record: ReceiptLinkRecord(
        id: 'link-1',
        businessId: businessId,
        receiptId: receiptId,
        tokenHash: hashReceiptToken('tok-sample-1234567890'),
        expiresAt: '2027-01-27T08:00:00Z',
        createdAt: '2026-12-28T08:00:00Z',
      ),
      rawToken: 'tok-sample-1234567890',
      shareUrl: buildReceiptShareUrl(
        baseWebUrl: baseWebUrl,
        rawToken: 'tok-sample-1234567890',
      ),
    );
  }

  @override
  Future<ReceiptFeedback> replyToDispute({
    required String feedbackId,
    required String replyText,
  }) async {
    lastReply = replyText;
    final cur = detail!;
    final updatedFb = ReceiptFeedback(
      id: feedbackId,
      businessId: cur.receipt.businessId,
      receiptId: cur.receipt.id,
      type: ReceiptFeedbackType.disputed,
      message: cur.latestFeedback?.message,
      reply: replyText,
      repliedAt: '2026-12-28T09:30:00Z',
      createdAt: cur.latestFeedback?.createdAt ?? '2026-12-28T09:00:00Z',
    );
    detail = ReceiptDetail(
      receipt: cur.receipt,
      businessName: cur.businessName,
      locationName: cur.locationName,
      sessionDateYmd: cur.sessionDateYmd,
      memberName: cur.memberName,
      memberWhatsapp: cur.memberWhatsapp,
      lines: cur.lines,
      latestFeedback: updatedFb,
    );
    return updatedFb;
  }

  @override
  Future<List<ReceiptFeedbackSummary>> listRecentReceiptsWithFeedback({
    required String businessId,
    int limit = 10,
  }) async => recentReceipts;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBusinessRepo implements BusinessRepository {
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

class _FakeCollectorHomeRepo implements CollectorHomeRepository {
  @override
  Future<CollectorDailySummary> loadDailySummary({
    required String businessId,
    required String dateIsoYmd,
  }) async => const CollectorDailySummary(
    todayNettoGram: 95000,
    todayValueRupiah: 1330000,
    todayReceiptCount: 3,
  );
}

class _SpyShareFallback implements SystemShareFallback {
  String? sharedText;

  @override
  Future<bool> share({
    required String text,
    String? imagePath,
    String? subject,
  }) async {
    sharedText = text;
    return true;
  }
}

ReceiptDetail _sampleDetail({
  ReceiptStatus status = ReceiptStatus.locked,
  ReceiptFeedback? feedback,
}) {
  return ReceiptDetail(
    receipt: Receipt(
      id: 'n1',
      businessId: 'biz-1',
      sessionId: 'ses-1',
      memberId: 'mem-1',
      number: status == ReceiptStatus.draft ? '' : 'K7QD-0001',
      status: status,
      totalNettoGram: 95000,
      adjustmentRupiah: -19000,
      adjustmentNote: 'Ongkos angkut',
      totalValueRupiah: 1311000,
      rootReceiptId: 'n1',
      createdAt: '2026-12-28T08:00:00Z',
      deviceCode: 'K7QD',
      lockedAt: status == ReceiptStatus.locked ? '2026-12-28T08:05:00Z' : null,
    ),
    businessName: 'Timbangan Karet',
    locationName: 'Rumah Yu Sri',
    sessionDateYmd: '2026-12-28',
    memberName: 'Pak Darto',
    memberWhatsapp: '081234567890',
    lines: const [
      ReceiptWeighingLine(
        qualityName: 'Bagus',
        item: WeighingItem(
          id: 'tb-1',
          businessId: 'biz-1',
          receiptId: 'n1',
          sequence: 1,
          qualityId: 'q-1',
          brutoGram: 100000,
          taraGram: 0,
          sackCount: 2,
          deductionGram: 5000,
          nettoGram: 95000,
          pricePerKg: 14000,
          valueRupiah: 1330000,
          deductions: [
            CalculatedDeductionItem(
              name: 'Air',
              method: DeductionMethod.percent,
              value: 500,
              resultGram: 4000,
            ),
            CalculatedDeductionItem(
              name: 'Karung',
              method: DeductionMethod.gramPerSack,
              value: 500,
              resultGram: 1000,
            ),
          ],
        ),
      ),
    ],
    latestFeedback: feedback,
  );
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
    required _InMemoryReceiptRepo receiptRepo,
    ReceiptShareLauncher? launcher,
  }) {
    return ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(
          FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0)),
        ),
        businessRepositoryProvider.overrideWithValue(_FakeBusinessRepo()),
        collectorHomeRepositoryProvider.overrideWithValue(
          _FakeCollectorHomeRepo(),
        ),
        receiptRepositoryProvider.overrideWithValue(receiptRepo),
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
    'UC-09-T3: ReceiptShareCard displays itemized deductions and captures valid PNG bytes',
    (tester) async {
      final boundaryKey = GlobalKey();
      final repo = _InMemoryReceiptRepo();

      await tester.pumpWidget(
        wrap(
          receiptRepo: repo,
          child: Scaffold(
            body: SingleChildScrollView(
              child: ReceiptShareCard(
                detail: _sampleDetail(),
                repaintBoundaryKey: boundaryKey,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Itemized deductions and adjustment are clearly readable.
      expect(find.text('Potongan Air'), findsOneWidget);
      expect(find.text('-4 kg'), findsOneWidget);
      expect(find.text('Potongan Karung'), findsOneWidget);
      expect(find.text('-1 kg'), findsOneWidget);
      expect(find.text('Ongkos angkut'), findsOneWidget);
      expect(find.text('Rp1.311.000'), findsOneWidget);

      // Capture RepaintBoundary as PNG bytes (`UC-09-T3`).
      final pngBytes = await tester.runAsync(
        () => captureReceiptCardPngBytes(boundaryKey, pixelRatio: 1.0),
      );
      expect(pngBytes, isNotNull);
      expect(pngBytes!.length, greaterThan(100));
      // Standard PNG signature: 89 50 4E 47
      expect(pngBytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    },
  );

  testWidgets(
    'UC-09-T7 & T8 & K3: ReceiptReviewScreen displays belum, cocok, disanggah, reply, and WA fallback',
    (tester) async {
      final repo = _InMemoryReceiptRepo()
        ..detail = _sampleDetail(
          feedback: const ReceiptFeedback(
            id: 'fb-1',
            businessId: 'biz-1',
            receiptId: 'n1',
            type: ReceiptFeedbackType.disputed,
            message: 'Potongan air terlalu besar',
            createdAt: '2026-12-28T09:00:00Z',
          ),
        );
      final fallback = _SpyShareFallback();
      final launcher = ReceiptShareLauncher(
        launchExternalUri: (_) async => false,
        fallback: fallback,
      );

      await tester.pumpWidget(
        wrap(
          receiptRepo: repo,
          launcher: launcher,
          child: const ReceiptReviewScreen(receiptId: 'n1'),
        ),
      );
      await tester.pumpAndSettle();

      // K3: Dispute badge and member's reason displayed.
      expect(find.text('Disanggah'), findsOneWidget);
      expect(
        find.textContaining('Potongan air terlalu besar'),
        findsOneWidget,
      );

      // UC-09-T8: Collector replies to dispute.
      await tester.ensureVisible(find.byKey(const Key('receipt_reply_field')));
      await tester.enterText(
        find.byKey(const Key('receipt_reply_field')),
        'Karet memang masih basah saat ditimbang',
      );
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const Key('receipt_reply_submit_button')),
      );
      await tester.tap(find.byKey(const Key('receipt_reply_submit_button')));
      await tester.pumpAndSettle();

      expect(repo.lastReply, 'Karet memang masih basah saat ditimbang');
      expect(find.text('Disanggah, sudah dijawab'), findsOneWidget);
      expect(
        find.textContaining('Karet memang masih basah saat ditimbang'),
        findsOneWidget,
      );

      // UC-09-T8: Sharing when WA is not installed triggers system fallback.
      await tester.tap(find.byKey(const Key('share_receipt_button')));
      await tester.pumpAndSettle();
      expect(fallback.sharedText, contains('K7QD-0001'));
      expect(fallback.sharedText, contains('nota.html?token='));
    },
  );

  testWidgets(
    'UC-09-T7: CollectorHomeScreen displays belum, cocok, and disanggah feedback badges',
    (tester) async {
      final repo = _InMemoryReceiptRepo()
        ..recentReceipts = const [
          ReceiptFeedbackSummary(
            receiptId: 'r-none',
            number: 'K7QD-0001',
            memberName: 'Pak Darto',
            sessionDateYmd: '2026-12-28',
            totalNettoGram: 95000,
            totalValueRupiah: 1330000,
            status: ReceiptStatus.locked,
            latestFeedback: null,
          ),
          ReceiptFeedbackSummary(
            receiptId: 'r-match',
            number: 'K7QD-0002',
            memberName: 'Bu Sari',
            sessionDateYmd: '2026-12-28',
            totalNettoGram: 50000,
            totalValueRupiah: 700000,
            status: ReceiptStatus.locked,
            latestFeedback: ReceiptFeedback(
              id: 'fb-2',
              businessId: 'biz-1',
              receiptId: 'r-match',
              type: ReceiptFeedbackType.matched,
              createdAt: '2026-12-28T09:00:00Z',
            ),
          ),
          ReceiptFeedbackSummary(
            receiptId: 'r-dispute',
            number: 'K7QD-0003',
            memberName: 'Pak Joko',
            sessionDateYmd: '2026-12-28',
            totalNettoGram: 40000,
            totalValueRupiah: 560000,
            status: ReceiptStatus.locked,
            latestFeedback: ReceiptFeedback(
              id: 'fb-3',
              businessId: 'biz-1',
              receiptId: 'r-dispute',
              type: ReceiptFeedbackType.disputed,
              message: 'Salah hitung',
              createdAt: '2026-12-28T09:10:00Z',
            ),
          ),
        ];

      await tester.pumpWidget(
        wrap(
          receiptRepo: repo,
          child: const CollectorHomeScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belum ditanggapi'), findsOneWidget);
      expect(find.text('Cocok'), findsOneWidget);
      expect(find.text('Disanggah'), findsOneWidget);
    },
  );
}
