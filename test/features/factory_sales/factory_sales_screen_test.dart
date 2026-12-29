import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/factory_sales/data/factory_sales_repository.dart';
import 'package:bukutimbang/features/factory_sales/domain/profit_calculator.dart';
import 'package:bukutimbang/features/factory_sales/ui/factory_sales_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeFactorySalesRepository implements FactorySalesRepository {
  final List<SessionStockSummary> stocks;
  final List<FactorySaleRecord> sales;

  _FakeFactorySalesRepository({required this.stocks, required this.sales});

  @override
  Future<List<SessionStockSummary>> listSessionStocks(String businessId) async =>
      stocks;

  @override
  Future<List<FactorySaleRecord>> listSalesWithProfit(String businessId) async =>
      sales;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('UC-27 K1 UI: displays shrinkage 30 kg and profit Rp735.000', (tester) async {
    const k1Profit = ProfitResult(
      boughtGram: 1000000,
      factoryAcceptedGram: 970000,
      shrinkageGram: 30000,
      salePricePerKg: 15500,
      saleValueRupiah: 15035000,
      weightedBuyCostRupiah: 14000000,
      weightedBuyPricePerKg: 14000,
      totalExpensesRupiah: 300000,
      profitRupiah: 735000,
      isProvisional: false,
    );

    final repo = _FakeFactorySalesRepository(
      stocks: const [
        SessionStockSummary(
          sessionId: 's1',
          dateYmd: '2026-12-20',
          locationName: 'Gudang Utama',
          boughtNettoGram: 1000000,
          boughtTotalValueRupiah: 14000000,
          soldGram: 1000000,
          hasPendingPriceReceipt: false,
        ),
      ],
      sales: const [
        FactorySaleRecord(
          id: 'sale-1',
          businessId: 'biz-1',
          factoryName: 'PT Karet Nusantara',
          dateYmd: '2026-12-22',
          factoryAcceptedGram: 970000,
          salePricePerKg: 15500,
          saleValueRupiah: 15035000,
          allocations: [],
          expenses: [],
          profit: k1Profit,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          factorySalesRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const FactorySalesScreen(businessId: 'biz-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rp735.000'), findsOneWidget);
    expect(find.textContaining('30 kg'), findsOneWidget);
    expect(find.byKey(const Key('factory_sale_row_sale-1')), findsOneWidget);
  });
}
