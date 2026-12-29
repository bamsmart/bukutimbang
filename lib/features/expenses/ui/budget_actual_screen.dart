import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BudgetActualArgs {
  final String plotId;
  final String plotName;
  final int year;
  final String actorAccountId;
  final String deviceCode;

  const BudgetActualArgs({
    required this.plotId,
    required this.plotName,
    required this.year,
    required this.actorAccountId,
    required this.deviceCode,
  });
}

/// Annual budget vs actual realization, cost per hectare & per kg, completed
/// tasks count, and fertilizer/chemical stock alerts (`UC-22-T4`, `K2`, `K4`).
class BudgetActualScreen extends ConsumerStatefulWidget {
  final BudgetActualArgs args;
  final BudgetActualSummary? preloadedSummary;

  const BudgetActualScreen({
    super.key,
    required this.args,
    this.preloadedSummary,
  });

  @override
  ConsumerState<BudgetActualScreen> createState() => _BudgetActualScreenState();
}

class _BudgetActualScreenState extends ConsumerState<BudgetActualScreen> {
  BudgetActualSummary? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    if (widget.preloadedSummary != null) {
      _summary = widget.preloadedSummary;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final summary = await ref.read(expenseRepositoryProvider).loadBudgetVsActual(
      plotId: widget.args.plotId,
      year: widget.args.year,
    );
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
  }

  String _formatQty(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final s = _summary;

    return Scaffold(
      key: const Key('budget_actual_screen'),
      appBar: AppBar(title: Text(l10n.expenseBudgetScreenTitle)),
      body: _loading || s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.args.plotName} • ${s.year}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        _MetricRow(
                          label: l10n.expenseBudgetLabel,
                          value: formatRupiah(s.totalBudgetRupiah),
                        ),
                        _MetricRow(
                          label: l10n.expenseActualLabel,
                          value: formatRupiah(s.totalActualRupiah),
                        ),
                        _MetricRow(
                          key: const Key('budget_variance_row'),
                          label: l10n.expenseVarianceLabel,
                          value: formatRupiah(s.varianceRupiah),
                        ),
                        const Divider(),
                        _MetricRow(
                          key: const Key('cost_per_ha_row'),
                          label: l10n.expenseCostPerHaLabel,
                          value: '${formatRupiah(s.costPerHectareRupiah)}/ha',
                        ),
                        if (s.costPerKgRupiah != null)
                          _MetricRow(
                            key: const Key('cost_per_kg_row'),
                            label: l10n.expenseCostPerKgLabel,
                            value: '${formatRupiah(s.costPerKgRupiah!)}/kg',
                          ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.expenseCompletedTasksCount(s.completedTasksCount),
                          key: const Key('completed_tasks_count'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                for (final c in s.categories)
                  Card(
                    child: ListTile(
                      title: Text(c.category),
                      subtitle: Text(
                        '${l10n.expenseBudgetLabel}: ${formatRupiah(c.budgetRupiah)} • ${l10n.expenseActualLabel}: ${formatRupiah(c.actualRupiah)}',
                      ),
                      trailing: Text(formatRupiah(c.varianceRupiah)),
                    ),
                  ),
                if (s.stockItems.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    l10n.expenseStockSectionTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final st in s.stockItems)
                    Card(
                      color: st.needsExplanationAfter30Days
                          ? scheme.errorContainer
                          : null,
                      child: ListTile(
                        title: Text(st.category),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_formatQty(st.remainingQuantity)} ${st.unit} (${_formatQty(st.boughtQuantity)} - ${_formatQty(st.usedQuantity)})',
                            ),
                            if (st.needsExplanationAfter30Days)
                              Text(
                                l10n.expenseStockRemainingAlert(
                                  _formatQty(st.remainingQuantity),
                                  st.unit,
                                ),
                                key: Key('stock_alert_${st.category}'),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  final String label;
  final String value;

  const _MetricRow({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}
