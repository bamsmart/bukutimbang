import 'package:bukutimbang/app/widgets/app_screen_parts.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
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

  Future<void> _setBudget([String? category, int? amount]) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SetBudgetScreen(
          args: widget.args,
          initialCategory: category,
          initialAmountRupiah: amount,
        ),
      ),
    );
    if (mounted && widget.preloadedSummary == null) await _load();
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
      appBar: AppBar(title: Text(l10n.costBudgetTitle)),
      bottomNavigationBar: AppBottomButtons(
        primaryKey: const Key('set_budget_button'),
        primaryLabel: l10n.budgetSetButton,
        onPrimary: _setBudget,
      ),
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
                        const SizedBox(height: 8),
                        Text(
                          s.totalBudgetRupiah > 0
                              ? l10n.budgetUsedSentence(
                                  formatRupiah(s.totalActualRupiah),
                                  formatRupiah(s.totalBudgetRupiah),
                                )
                              : l10n.budgetNotSetSentence(
                                  formatRupiah(s.totalActualRupiah),
                                ),
                          key: const Key('budget_used_sentence'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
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
                      key: Key('budget_category_${c.category}'),
                      title: Text(c.category),
                      subtitle: Text(
                        c.budgetRupiah > 0
                            ? l10n.budgetUsedSentence(
                                formatRupiah(c.actualRupiah),
                                formatRupiah(c.budgetRupiah),
                              )
                            : l10n.budgetNotSetSentence(
                                formatRupiah(c.actualRupiah),
                              ),
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _setBudget(
                        c.category,
                        c.budgetRupiah > 0 ? c.budgetRupiah : null,
                      ),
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
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        children: [
          Text(label),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ),
      ),
    );
  }
}

/// Fills in one category of the yearly budget (`UC-22-T4`).
class SetBudgetScreen extends ConsumerStatefulWidget {
  final BudgetActualArgs args;
  final String? initialCategory;
  final int? initialAmountRupiah;

  const SetBudgetScreen({
    super.key,
    required this.args,
    this.initialCategory,
    this.initialAmountRupiah,
  });

  @override
  ConsumerState<SetBudgetScreen> createState() => _SetBudgetScreenState();
}

class _SetBudgetScreenState extends ConsumerState<SetBudgetScreen> {
  late final _category = TextEditingController(text: widget.initialCategory);
  late final _amount = TextEditingController(
    text: widget.initialAmountRupiah?.toString(),
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _category.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final amount = parseTypedRupiah(_amount.text);
    final missing = _category.text.trim().isEmpty
        ? l10n.costOtherMissing
        : amount == null
        ? l10n.costAmountMissing
        : null;
    if (missing != null) {
      setState(() => _error = missing);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(expenseRepositoryProvider)
          .saveAnnualBudget(
            plotId: widget.args.plotId,
            year: widget.args.year,
            category: _category.text,
            budgetRupiah: amount!,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
          );
      if (!mounted) return;
      showSavedMessage(context, l10n.budgetSaved);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.costSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AppStepForm(
      key: const Key('set_budget_screen'),
      title: '${widget.args.plotName} ${widget.args.year}',
      question: l10n.budgetSetQuestion,
      buttonKey: const Key('save_budget_button'),
      buttonLabel: l10n.budgetSave,
      errorText: _error,
      onPressed: _saving ? null : _save,
      children: [
        Text(l10n.budgetCategoryLabel),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in [
              l10n.expenseCategoryFertilizer,
              l10n.costCategoryChemical,
              l10n.costCategoryTool,
              l10n.costCategoryTransport,
            ])
              ChoiceChip(
                label: Text(name),
                selected: _category.text == name,
                onSelected: (_) => setState(() => _category.text = name),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('budget_category_field'),
          controller: _category,
          decoration: InputDecoration(labelText: l10n.costOtherLabel),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('budget_amount_field'),
          controller: _amount,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.budgetAmountLabel,
            prefixText: 'Rp',
          ),
        ),
      ],
    );
  }
}
