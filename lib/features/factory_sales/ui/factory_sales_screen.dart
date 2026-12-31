import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/factory_sales/data/factory_sales_repository.dart';
import 'package:bukutimbang/features/factory_sales/domain/profit_calculator.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Collector owner-only screen displaying remaining session stock, factory
/// sales history, shrinkage, and profit (`UC-27-T3`).
class FactorySalesScreen extends ConsumerStatefulWidget {
  final String businessId;

  const FactorySalesScreen({super.key, required this.businessId});

  @override
  ConsumerState<FactorySalesScreen> createState() => _FactorySalesScreenState();
}

class _FactorySalesScreenState extends ConsumerState<FactorySalesScreen> {
  List<SessionStockSummary> _stocks = const [];
  List<FactorySaleRecord> _sales = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(factorySalesRepositoryProvider);
    final stocks = await repo.listSessionStocks(widget.businessId);
    final sales = await repo.listSalesWithProfit(widget.businessId);
    if (!mounted) return;
    setState(() {
      _stocks = stocks;
      _sales = sales;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    final totalProfit = _sales.fold<int>(
      0,
      (acc, s) => acc + s.profit.profitRupiah,
    );
    final anyProvisional = _sales.any((s) => s.profit.isProvisional);

    return Scaffold(
      key: const Key('factory_sales_screen'),
      appBar: AppBar(title: Text(l10n.factorySalesScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                children: [
                  Container(
                    key: const Key('factory_sales_profit_card'),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: totalProfit < 0
                          ? AppTheme.errorColor
                          : AppTheme.darkGreenColor,
                      borderRadius: BorderRadius.circular(
                        AppTheme.numberCardRadius,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          totalProfit < 0
                              ? l10n.factorySalesTotalLossLabel
                              : l10n.factorySalesTotalProfitLabel,
                          style: const TextStyle(
                            color: AppTheme.onDarkGreenMutedColor,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          formatRupiah(totalProfit),
                          key: const Key('factory_sales_total_profit_value'),
                          style: const TextStyle(
                            color: AppTheme.onPrimaryColor,
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (anyProvisional) ...[
                          const SizedBox(height: 8),
                          Container(
                            key: const Key('factory_sales_provisional_badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.warningBackgroundColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              l10n.factorySalesProvisionalBadge,
                              style: const TextStyle(
                                color: AppTheme.warningTextColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.factorySalesStockSectionTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (_stocks.isEmpty)
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          l10n.factorySalesStockEmpty,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  else
                    for (final stock in _stocks) ...[
                      Card(
                        key: Key('session_stock_${stock.sessionId}'),
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          title: Text(
                            '${formatDateForPeople(stock.dateYmd)}${stock.locationName.isNotEmpty ? ' • ${stock.locationName}' : ''}',
                          ),
                          subtitle: Text(
                            l10n.factorySalesStockRemainingLabel(
                              formatKg(stock.remainingGram),
                            ),
                          ),
                          trailing: Text(
                            formatKg(stock.boughtNettoGram),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.cardGap),
                    ],
                  const SizedBox(height: 12),
                  Text(
                    l10n.factorySalesHistoryTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (_sales.isEmpty)
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          l10n.factorySalesHistoryEmpty,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  else
                    for (final sale in _sales) ...[
                      Card(
                        key: Key('factory_sale_row_${sale.id}'),
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${sale.factoryName} • ${formatDateForPeople(sale.dateYmd)}',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                  if (sale.profit.isProvisional)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.warningBackgroundColor,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        l10n.factorySalesProvisionalBadge,
                                        style: const TextStyle(
                                          color: AppTheme.warningTextColor,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 14,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    l10n.factorySalesShrinkageLabel(
                                      formatKg(sale.profit.shrinkageGram),
                                    ),
                                  ),
                                  Text(
                                    l10n.factorySalesBuyCostLabel(
                                      formatRupiah(
                                        sale.profit.weightedBuyCostRupiah,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    l10n.factorySalesExpenseLabel(
                                      formatRupiah(
                                        sale.profit.totalExpensesRupiah,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.factorySalesProfitLabel(
                                  formatRupiah(sale.profit.profitRupiah),
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                  color: sale.profit.isLoss
                                      ? AppTheme.errorColor
                                      : AppTheme.primaryColor,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.cardGap),
                    ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const Key('factory_sales_record_button'),
                    icon: const Icon(Icons.local_shipping_outlined),
                    label: Text(l10n.factorySalesRecordButton),
                    onPressed: () async {
                      await context.push(
                        recordFactorySaleRoute,
                        extra: widget.businessId,
                      );
                      await _load();
                    },
                  ),
                ],
              ),
      ),
    );
  }
}
