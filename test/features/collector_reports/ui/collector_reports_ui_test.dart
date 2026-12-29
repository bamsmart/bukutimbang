import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/collector_reports/data/collector_report_repository.dart';
import 'package:bukutimbang/features/collector_reports/domain/report_models.dart';
import 'package:bukutimbang/features/collector_reports/ui/collector_reports_screen.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeReportRepo implements CollectorReportRepository {
  CollectorRecapSummary recap = const CollectorRecapSummary();
  List<UnpaidReceiptItem> unpaid = const [];
  List<MonthlyChartPoint> chartPoints = const [];

  @override
  Future<List<CollectorSessionOption>> listSessions(String businessId) async =>
      const [
        CollectorSessionOption(
          id: 'ses-1',
          dateYmd: '2026-12-20',
          locationName: 'Gudang Utama',
        ),
      ];

  @override
  Future<CollectorRecapSummary> loadRecap({
    required String businessId,
    String? sessionId,
    String? yearMonth,
    String? startYmd,
    String? endYmd,
    bool includeCancelled = false,
  }) async => recap;

  @override
  Future<List<UnpaidReceiptItem>> listUnpaidReceipts(String businessId) async =>
      unpaid;

  @override
  Future<List<MonthlyChartPoint>> loadMonthlySeries({
    required String businessId,
    required List<String> yearMonths,
  }) async => chartPoints;
}

void main() {
  testWidgets(
    'UC-14-T2 & T3: Rekap taps open receipt, Unpaid shows oldest first, Grafik renders two separate charts',
    (tester) async {
      String? openedReceiptId;
      final fakeRepo = _FakeReportRepo()
        ..recap = const CollectorRecapSummary(
          lockedReceiptCount: 2,
          totalNettoGram: 95000,
          totalValueRupiah: 1330000,
          totalPaidRupiah: 300000,
          totalUnpaidRupiah: 1030000,
          pendingPriceCount: 1,
          pendingPriceNettoGram: 20000,
          averagePricePerKg: 14000,
          isUpdated: true,
          members: [
            MemberRecapRow(
              memberId: 'm1',
              memberName: 'Pak Darto',
              receiptCount: 1,
              totalNettoGram: 95000,
              totalValueRupiah: 1330000,
              totalPaidRupiah: 300000,
              totalUnpaidRupiah: 1030000,
              receipts: [
                ReceiptRecapItem(
                  receiptId: 'r-1',
                  rootReceiptId: 'r-1',
                  number: 'RPT1-0001',
                  memberId: 'm1',
                  memberName: 'Pak Darto',
                  sessionDateYmd: '2026-12-10',
                  status: ReceiptStatus.locked,
                  nettoGram: 95000,
                  totalValueRupiah: 1330000,
                  paidRupiah: 300000,
                  unpaidRupiah: 1030000,
                ),
              ],
            ),
          ],
        )
        ..unpaid = const [
          UnpaidReceiptItem(
            receiptId: 'r-old',
            rootReceiptId: 'r-old',
            number: 'RPT1-0000',
            memberId: 'm2',
            memberName: 'Bu Sari',
            sessionDateYmd: '2026-12-01',
            lockedAt: '2026-12-01T08:00:00Z',
            nettoGram: 50000,
            totalValueRupiah: 700000,
            paidRupiah: 0,
            unpaidRupiah: 700000,
          ),
        ]
        ..chartPoints = const [
          MonthlyChartPoint(
            yearMonth: '2026-10',
            nettoGram: 95000,
            averagePricePerKg: 14000,
          ),
          MonthlyChartPoint(yearMonth: '2026-11'),
          MonthlyChartPoint(
            yearMonth: '2026-12',
            nettoGram: 50000,
            averagePricePerKg: 15000,
          ),
        ];

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const CollectorReportsScreen(businessId: 'biz-1'),
          ),
          GoRoute(
            path: receiptReviewRoute,
            builder: (_, state) {
              openedReceiptId = state.extra as String?;
              return Scaffold(
                body: Text('OPENED:$openedReceiptId'),
              );
            },
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(
              FixedClock(DateTime.utc(2026, 12, 20, 8, 0, 0)),
            ),
            collectorReportRepositoryProvider.overrideWithValue(fakeRepo),
          ],
          child: MaterialApp.router(
            locale: const Locale('id'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: AppTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Rekap totals, Diperbarui badge, and pending-price callout shown.
      expect(find.byKey(const Key('reports_updated_badge')), findsOneWidget);
      expect(find.text('95 kg'), findsOneWidget);
      expect(find.text('Rp1.330.000'), findsWidgets);
      expect(
        find.byKey(const Key('reports_pending_price_callout')),
        findsOneWidget,
      );

      // Tapping a receipt row opens that exact receipt (`UC-14-T2`).
      await tester.ensureVisible(find.byKey(const Key('recap_receipt_r-1')));
      await tester.tap(find.byKey(const Key('recap_receipt_r-1')));
      await tester.pumpAndSettle();
      expect(openedReceiptId, 'r-1');

      router.pop();
      await tester.pumpAndSettle();

      // Switch to Belum dibayar tab & tap oldest unpaid receipt.
      await tester.tap(find.byKey(const Key('reports_tab_unpaid')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('unpaid_receipt_r-old')), findsOneWidget);
      await tester.tap(find.byKey(const Key('unpaid_receipt_r-old')));
      await tester.pumpAndSettle();
      expect(openedReceiptId, 'r-old');

      router.pop();
      await tester.pumpAndSettle();

      // Switch to Grafik tab -> two separate chart cards (`UC-14-T3`).
      await tester.tap(find.byKey(const Key('reports_tab_charts')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chart_kg_card')), findsOneWidget);
      expect(find.byKey(const Key('chart_price_card')), findsOneWidget);
      expect(find.textContaining('Rp14.000/kg'), findsOneWidget);
    },
  );
}
