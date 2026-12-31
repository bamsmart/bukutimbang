import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_screen_parts.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
import 'package:bukutimbang/app/widgets/ask_text_dialog.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/features/expenses/ui/budget_actual_screen.dart';
import 'package:bukutimbang/features/expenses/ui/expense_detail_screen.dart';
import 'package:bukutimbang/features/expenses/ui/expense_labels.dart';
import 'package:bukutimbang/features/expenses/ui/pay_reimbursement_screen.dart';
import 'package:bukutimbang/features/expenses/ui/request_spending_screen.dart';
import 'package:bukutimbang/features/expenses/ui/tools_screen.dart';
import 'package:bukutimbang/features/expenses/ui/work_rates_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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

  AddExpenseArgs get forForms => AddExpenseArgs(
    plotId: plotId,
    tenancyId: tenancyId,
    plotShareOwnerBp: plotShareOwnerBp,
    isOwner: isOwner,
    actorAccountId: actorAccountId,
    deviceCode: deviceCode,
  );
}

/// Plantation expenses & owner approval screen (`UC-22-T3`, `T8`).
/// Workers can record expenses, but Approve/Reject buttons are ONLY shown to
/// the plot owner (server RLS + repo also enforce this).
class ExpensesScreen extends ConsumerStatefulWidget {
  final ExpensesScreenArgs args;
  final List<PlotExpense>? preloadedExpenses;
  final int? preloadedReimbursementBalance;
  final Future<void> Function(String expenseId)? onApproveOverride;
  final Future<void> Function(String expenseId, String reason)?
  onRejectOverride;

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
  int? _limit;
  bool _loading = true;
  bool _busy = false;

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
    if (widget.preloadedExpenses != null) return;
    final args = widget.args;
    final repo = ref.read(expenseRepositoryProvider);
    final list = await repo.listExpensesForPlot(args.plotId);
    final balance = await repo.getReimbursementBalance(
      plotId: args.plotId,
      tenancyId: args.tenancyId,
    );
    final limit = args.tenancyId == null
        ? null
        : await ref
              .read(expenseControlsRepositoryProvider)
              .getSpendingLimit(args.tenancyId!);
    if (!mounted) return;
    setState(() {
      _expenses = list;
      _reimbursementBalance = balance;
      _limit = limit;
      _loading = false;
    });
  }

  /// Runs one answer at a time and explains when it could not be saved.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _load();
    } catch (_) {
      if (mounted) {
        showSavedMessage(context, AppLocalizations.of(context)!.costSaveFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(
      context,
    ).push<Object?>(MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _load();
  }

  Future<void> _approve(PlotExpense e) => _run(() async {
    if (widget.onApproveOverride != null) {
      await widget.onApproveOverride!(e.id);
    } else {
      await ref
          .read(expenseRepositoryProvider)
          .approveExpense(
            expenseId: e.id,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
          );
    }
  });

  Future<void> _reject(PlotExpense e) async {
    final l10n = AppLocalizations.of(context)!;
    final reason = await askForText(
      context,
      title: l10n.costRejectQuestion,
      label: l10n.expenseRejectReasonLabel,
      missing: l10n.costReasonMissing,
      button: l10n.expenseRejectButton,
      fieldKey: const Key('reject_expense_reason_field'),
    );
    if (reason == null || !mounted) return;
    await _run(() async {
      if (widget.onRejectOverride != null) {
        await widget.onRejectOverride!(e.id, reason);
      } else {
        await ref
            .read(expenseRepositoryProvider)
            .rejectExpense(
              expenseId: e.id,
              actorAccountId: widget.args.actorAccountId,
              deviceCode: widget.args.deviceCode,
              reason: reason,
            );
      }
    });
  }

  Future<void> _answerPermission(PlotExpense e, {required bool allow}) async {
    final l10n = AppLocalizations.of(context)!;
    final reason = allow
        ? null
        : await askForText(
            context,
            title: l10n.costDenyQuestion,
            label: l10n.costDenyReasonLabel,
            missing: l10n.costReasonMissing,
            button: l10n.costDenyButton,
            fieldKey: const Key('deny_spending_reason_field'),
          );
    if (!mounted || (!allow && reason == null)) return;
    await _run(
      () => ref
          .read(expenseControlsRepositoryProvider)
          .answerSpending(
            expenseId: e.id,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
            denyReason: reason,
          ),
    );
  }

  bool _isMine(PlotExpense e) => e.createdBy == widget.args.actorAccountId;

  bool _needsMe(PlotExpense e) => widget.args.isOwner
      ? e.stage == ExpenseStage.waitingApproval ||
            e.stage == ExpenseStage.askingPermission
      : e.stage == ExpenseStage.permissionGranted && _isMine(e);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final args = widget.args;
    final waiting = _expenses.where(_needsMe).toList();
    final others = _expenses.where((e) => !_needsMe(e)).toList();

    return Scaffold(
      key: const Key('expenses_screen'),
      appBar: AppBar(title: Text(l10n.expenseScreenTitle)),
      bottomNavigationBar: AppBottomButtons(
        primaryKey: const Key('add_expense_button'),
        primaryLabel: l10n.costRecordButton,
        onPrimary: () => _open(AddExpenseScreen(args: args.forForms)),
        secondaryKey: const Key('ask_spending_button'),
        secondaryLabel: !args.isOwner && args.tenancyId != null
            ? l10n.costAskPermissionButton
            : null,
        onSecondary: () => _open(RequestSpendingScreen(args: args.forForms)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              children: [
                Text(
                  args.plotName,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (!args.isOwner) ...[
                  Text(
                    l10n.expenseWorkerCannotApproveNote,
                    key: const Key('worker_cannot_approve_note'),
                  ),
                  if (_limit != null)
                    Text(
                      l10n.costLimitForWorker(formatRupiah(_limit!)),
                      key: const Key('spending_limit_note'),
                    ),
                  const SizedBox(height: 8),
                ],
                if (_reimbursementBalance > 0) _reimbursementCard(l10n),
                if (_expenses.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(l10n.costEmptyHint),
                  ),
                if (waiting.isNotEmpty) ...[
                  AppSectionTitle(
                    args.isOwner
                        ? l10n.costNeedsAnswerTitle
                        : l10n.costNeedsReceiptTitle,
                  ),
                  for (final e in waiting) _expenseCard(l10n, e),
                ],
                if (others.isNotEmpty) ...[
                  AppSectionTitle(l10n.costAllTitle),
                  for (final e in others) _expenseCard(l10n, e),
                ],
                AppSectionTitle(l10n.costMoreTitle),
                AppLinkRow(
                  key: const Key('open_work_rates_button'),
                  icon: Icons.sell_outlined,
                  title: l10n.costRatesTitle,
                  onTap: () => _open(WorkRatesScreen(args: args.forForms)),
                ),
                if (args.tenancyId != null)
                  AppLinkRow(
                    key: const Key('open_tools_button'),
                    icon: Icons.handyman_outlined,
                    title: l10n.toolsTitle,
                    onTap: () => _open(ToolsScreen(args: args.forForms)),
                  ),
                if (args.isOwner)
                  AppLinkRow(
                    key: const Key('open_budget_actual_button'),
                    icon: Icons.bar_chart,
                    title: l10n.costBudgetTitle,
                    onTap: () => _open(
                      BudgetActualScreen(
                        args: BudgetActualArgs(
                          plotId: args.plotId,
                          plotName: args.plotName,
                          year: ref
                              .read(clockProvider)
                              .nowUtc()
                              .toLocal()
                              .year,
                          actorAccountId: args.actorAccountId,
                          deviceCode: args.deviceCode,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _reimbursementCard(AppLocalizations l10n) {
    final args = widget.args;
    return AppListCard(
      children: [
        Text(l10n.expenseReimbursementBalanceLabel),
        Text(
          formatRupiah(_reimbursementBalance),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (args.isOwner && args.tenancyId != null) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('open_pay_reimbursement_button'),
            onPressed: () => _open(
              PayReimbursementScreen(
                args: PayReimbursementArgs(
                  plotId: args.plotId,
                  tenancyId: args.tenancyId!,
                  outstandingRupiah: _reimbursementBalance,
                  actorAccountId: args.actorAccountId,
                  deviceCode: args.deviceCode,
                ),
              ),
            ),
            child: Text(l10n.expensePayReimbursementButton),
          ),
        ],
      ],
    );
  }

  Widget _expenseCard(AppLocalizations l10n, PlotExpense e) {
    final theme = Theme.of(context);
    final args = widget.args;
    final reason = e.stage == ExpenseStage.rejected
        ? e.rejectedReason
        : e.stage == ExpenseStage.permissionDenied
        ? e.permissionDeniedReason
        : null;
    return AppListCard(
      key: Key('expense_card_${e.id}'),
      children: [
        Text(e.category, style: theme.textTheme.titleMedium),
        Text(
          e.isPaid
              ? formatRupiah(e.amountRupiah)
              : l10n.costEstimateWas(formatRupiah(e.amountRupiah)),
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          [
            formatDateForPeople(e.dateForList),
            if (e.isPaid)
              e.paidBy == ExpensePayer.owner
                  ? l10n.expensePayerOwner
                  : l10n.expensePayerWorker,
          ].join(' • '),
        ),
        Text(
          expenseStageText(l10n, e.stage),
          key: Key('expense_stage_${e.id}'),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          expenseShareSentence(
            l10n,
            amountRupiah: e.amountRupiah,
            ownerPortionBp: e.ownerPortionBp,
            isOwner: args.isOwner,
          ),
          key: Key('expense_share_${e.id}'),
        ),
        if (reason != null && reason.isNotEmpty)
          Text(l10n.costReasonGiven(reason)),
        ...expenseQuestionNotes(l10n, e),
        const SizedBox(height: 4),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            key: Key('expense_detail_${e.id}'),
            onPressed: () =>
                _open(ExpenseDetailScreen(args: args.forForms, expense: e)),
            child: Text(l10n.costDetailButton),
          ),
        ),
        if (args.isOwner && e.stage == ExpenseStage.waitingApproval)
          _twoButtons(
            mainKey: Key('approve_expense_${e.id}'),
            mainLabel: l10n.expenseApproveButton,
            onMain: () => _approve(e),
            otherKey: Key('reject_expense_${e.id}'),
            otherLabel: l10n.expenseRejectButton,
            onOther: () => _reject(e),
          ),
        if (args.isOwner && e.stage == ExpenseStage.askingPermission)
          _twoButtons(
            mainKey: Key('allow_spending_${e.id}'),
            mainLabel: l10n.costAllowButton,
            onMain: () => _answerPermission(e, allow: true),
            otherKey: Key('deny_spending_${e.id}'),
            otherLabel: l10n.costDenyButton,
            onOther: () => _answerPermission(e, allow: false),
          ),
        if (_isMine(e) &&
            (e.stage == ExpenseStage.permissionGranted ||
                e.stage == ExpenseStage.askingPermission))
          FilledButton.tonal(
            key: Key('complete_spending_${e.id}'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: () =>
                _open(CompleteSpendingScreen(args: args.forForms, expense: e)),
            child: Text(l10n.costCompleteButton),
          ),
        // The owner answers first, so one card never shows three buttons.
        if (e.canConfirmArrival && !_needsMe(e))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton(
              key: Key('goods_arrived_${e.id}'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: () =>
                  _open(GoodsArrivedScreen(args: args.forForms, expense: e)),
              child: Text(l10n.costArrivalButton),
            ),
          ),
      ],
    );
  }

  Widget _twoButtons({
    required Key mainKey,
    required String mainLabel,
    required VoidCallback onMain,
    required Key otherKey,
    required String otherLabel,
    required VoidCallback onOther,
  }) => Row(
    children: [
      Expanded(
        child: OutlinedButton(
          key: otherKey,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
          ),
          onPressed: _busy ? null : onOther,
          child: Text(otherLabel, textAlign: TextAlign.center),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: FilledButton(
          key: mainKey,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: _busy ? null : onMain,
          child: Text(mainLabel, textAlign: TextAlign.center),
        ),
      ),
    ],
  );
}

/// Every question about an expense, each written once.
List<Widget> expenseQuestionNotes(AppLocalizations l10n, PlotExpense e) => [
  if (e.hasDuplicatePhotoFlag)
    AppQuestionNote(
      l10n.costDuplicatePhotoQuestion,
      key: Key('expense_dup_badge_${e.id}'),
    ),
  if (e.hasHighUnitPriceFlag)
    AppQuestionNote(
      l10n.costHighPriceQuestion,
      key: Key('expense_price_badge_${e.id}'),
    ),
  for (final q in e.questions)
    if (q.type != 'biaya_foto_ganda' && q.type != 'biaya_harga_satuan_tinggi')
      AppQuestionNote(
        [
          q.message,
          if (q.explanation?.isNotEmpty ?? false)
            l10n.costReasonGiven(q.explanation!),
        ].join('\n'),
        key: Key('expense_question_${e.id}_${q.type}'),
      ),
];
