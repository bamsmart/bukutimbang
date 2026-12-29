import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/features/expenses/ui/budget_actual_screen.dart';
import 'package:bukutimbang/features/expenses/ui/pay_reimbursement_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExpensesScreenArgs {
  final String plotId;
  final String? tenancyId;
  final String plotName;
  final int plotShareOwnerBp;
  final bool isOwner;
  final String actorAccountId;
  final String deviceCode;

  const ExpensesScreenArgs({
    required this.plotId,
    this.tenancyId,
    required this.plotName,
    required this.plotShareOwnerBp,
    required this.isOwner,
    required this.actorAccountId,
    required this.deviceCode,
  });
}

/// Plantation expenses & owner approval screen (`UC-22-T3`).
/// Workers can record expenses, but Approve/Reject buttons are ONLY shown to
/// the plot owner (server RLS + repo also enforce this).
class ExpensesScreen extends ConsumerStatefulWidget {
  final ExpensesScreenArgs args;
  final List<PlotExpense>? preloadedExpenses;
  final int? preloadedReimbursementBalance;
  final Future<void> Function(String expenseId)? onApproveOverride;
  final Future<void> Function(String expenseId, String reason)? onRejectOverride;

  const ExpensesScreen({
    super.key,
    required this.args,
    this.preloadedExpenses,
    this.preloadedReimbursementBalance,
    this.onApproveOverride,
    this.onRejectOverride,
  });

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  List<PlotExpense> _expenses = const [];
  int _reimbursementBalance = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    if (widget.preloadedExpenses != null) {
      _expenses = widget.preloadedExpenses!;
      _reimbursementBalance = widget.preloadedReimbursementBalance ?? 0;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(expenseRepositoryProvider);
    final list = await repo.listExpensesForPlot(widget.args.plotId);
    final bal = await repo.getReimbursementBalance(
      plotId: widget.args.plotId,
      tenancyId: widget.args.tenancyId,
    );
    if (!mounted) return;
    setState(() {
      _expenses = list;
      _reimbursementBalance = bal;
      _loading = false;
    });
  }

  Future<void> _approve(PlotExpense e) async {
    if (!widget.args.isOwner) return;
    if (widget.onApproveOverride != null) {
      await widget.onApproveOverride!(e.id);
    } else {
      await ref.read(expenseRepositoryProvider).approveExpense(
        expenseId: e.id,
        actorAccountId: widget.args.actorAccountId,
        deviceCode: widget.args.deviceCode,
      );
      await _load();
    }
  }

  Future<void> _reject(PlotExpense e) async {
    if (!widget.args.isOwner) return;
    final l10n = AppLocalizations.of(context)!;
    final ctrl = TextEditingController();
    String? reason;
    try {
      reason = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.expenseRejectButton),
          content: TextField(
            key: const Key('reject_expense_reason_field'),
            controller: ctrl,
            decoration: InputDecoration(
              labelText: l10n.expenseRejectReasonLabel,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.plotsBackButton),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: Text(l10n.expenseRejectButton),
            ),
          ],
        ),
      );
    } finally {
      ctrl.dispose();
    }
    if (reason == null || reason.isEmpty) return;
    if (widget.onRejectOverride != null) {
      await widget.onRejectOverride!(e.id, reason);
    } else {
      await ref.read(expenseRepositoryProvider).rejectExpense(
        expenseId: e.id,
        actorAccountId: widget.args.actorAccountId,
        deviceCode: widget.args.deviceCode,
        reason: reason,
      );
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      key: const Key('expenses_screen'),
      appBar: AppBar(
        title: Text(l10n.expenseScreenTitle),
        actions: [
          if (widget.args.isOwner)
            IconButton(
              key: const Key('open_budget_actual_button'),
              icon: const Icon(Icons.bar_chart),
              tooltip: l10n.expenseBudgetScreenTitle,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => BudgetActualScreen(
                      args: BudgetActualArgs(
                        plotId: widget.args.plotId,
                        plotName: widget.args.plotName,
                        year: ref.read(clockProvider).nowUtc().year,
                        actorAccountId: widget.args.actorAccountId,
                        deviceCode: widget.args.deviceCode,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_reimbursementBalance > 0) ...[
                  Card(
                    color: scheme.secondaryContainer,
                    child: ListTile(
                      title: Text(l10n.expenseReimbursementBalanceLabel),
                      subtitle: Text(
                        formatRupiah(_reimbursementBalance),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      trailing: widget.args.isOwner &&
                              widget.args.tenancyId != null
                          ? FilledButton(
                              key: const Key('open_pay_reimbursement_button'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 48),
                              ),
                              onPressed: () async {
                                final paid = await Navigator.of(context).push<bool>(
                                  MaterialPageRoute<bool>(
                                    builder: (_) => PayReimbursementScreen(
                                      args: PayReimbursementArgs(
                                        plotId: widget.args.plotId,
                                        tenancyId: widget.args.tenancyId!,
                                        outstandingRupiah:
                                            _reimbursementBalance,
                                        actorAccountId:
                                            widget.args.actorAccountId,
                                        deviceCode: widget.args.deviceCode,
                                      ),
                                    ),
                                  ),
                                );
                                if (paid == true) await _load();
                              },
                              child: Text(l10n.expensePayReimbursementButton),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (!widget.args.isOwner) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      l10n.expenseWorkerCannotApproveNote,
                      key: const Key('worker_cannot_approve_note'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
                if (_expenses.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: Text(l10n.expenseEmptyList)),
                  )
                else
                  for (final e in _expenses)
                    Card(
                      key: Key('expense_card_${e.id}'),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  e.category,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(
                                  formatRupiah(e.amountRupiah),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${e.payDateYmd} • ${e.paidBy == ExpensePayer.owner ? l10n.expensePayerOwner : l10n.expensePayerWorker}',
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                Chip(
                                  label: Text(
                                    e.isApproved
                                        ? l10n.expenseStatusApproved
                                        : e.isRejected
                                            ? l10n.expenseStatusRejected
                                            : l10n.expenseStatusPending,
                                  ),
                                ),
                                if (e.hasDuplicatePhotoFlag)
                                  Chip(
                                    key: Key('expense_dup_badge_${e.id}'),
                                    backgroundColor: scheme.errorContainer,
                                    label: Text(l10n.expenseDuplicatePhotoBadge),
                                  ),
                                if (e.hasHighUnitPriceFlag)
                                  Chip(
                                    key: Key('expense_price_badge_${e.id}'),
                                    backgroundColor: scheme.tertiaryContainer,
                                    label: Text(
                                      l10n.expenseHighUnitPriceBadge,
                                    ),
                                  ),
                              ],
                            ),
                            if (e.isRejected &&
                                e.rejectedReason != null &&
                                e.rejectedReason!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                e.rejectedReason!,
                                style: TextStyle(color: scheme.error),
                              ),
                            ],
                            if (widget.args.isOwner &&
                                !e.isApproved &&
                                !e.isRejected &&
                                !e.isCancelled) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton(
                                      key: Key('approve_expense_${e.id}'),
                                      onPressed: () => _approve(e),
                                      child: Text(l10n.expenseApproveButton),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton(
                                      key: Key('reject_expense_${e.id}'),
                                      onPressed: () => _reject(e),
                                      child: Text(l10n.expenseRejectButton),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    key: const Key('add_expense_button'),
                    onPressed: () async {
                      final added = await Navigator.of(context).push<bool>(
                        MaterialPageRoute<bool>(
                          builder: (_) => AddExpenseScreen(
                            args: AddExpenseArgs(
                              plotId: widget.args.plotId,
                              tenancyId: widget.args.tenancyId,
                              plotShareOwnerBp: widget.args.plotShareOwnerBp,
                              isOwner: widget.args.isOwner,
                              actorAccountId: widget.args.actorAccountId,
                              deviceCode: widget.args.deviceCode,
                            ),
                          ),
                        ),
                      );
                      if (added == true) await _load();
                    },
                    icon: const Icon(Icons.add),
                    label: Text(l10n.expenseAddScreenTitle),
                  ),
                ),
              ],
            ),
    );
  }
}
