import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_screen_parts.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
import 'package:bukutimbang/app/widgets/ask_text_dialog.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/evidence_photo.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/features/expenses/ui/expense_labels.dart';
import 'package:bukutimbang/features/expenses/ui/expenses_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Photos, names, and questions of one expense, and the owner's rarer answers:
/// approving with another share, or cancelling an approval.
class ExpenseDetailScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;
  final PlotExpense expense;

  const ExpenseDetailScreen({
    super.key,
    required this.args,
    required this.expense,
  });

  @override
  ConsumerState<ExpenseDetailScreen> createState() =>
      _ExpenseDetailScreenState();
}

class _ExpenseDetailScreenState extends ConsumerState<ExpenseDetailScreen> {
  List<DailyWorkerInput> _workers = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadWorkers();
  }

  Future<void> _loadWorkers() async {
    final workers = await ref
        .read(expenseControlsRepositoryProvider)
        .listDailyWorkers(widget.expense.id);
    if (mounted) setState(() => _workers = workers);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        showSavedMessage(context, AppLocalizations.of(context)!.costSaveFailed);
      }
    }
  }

  Future<void> _cancel() async {
    final l10n = AppLocalizations.of(context)!;
    final reason = await askForText(
      context,
      title: l10n.costCancelQuestion,
      label: l10n.costCancelReasonLabel,
      missing: l10n.costReasonMissing,
      button: l10n.costCancelButton,
      fieldKey: const Key('cancel_expense_reason_field'),
    );
    if (reason == null || !mounted) return;
    await _run(
      () => ref
          .read(expenseRepositoryProvider)
          .cancelApprovedExpense(
            expenseId: widget.expense.id,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
            reason: reason,
          ),
    );
  }

  Future<void> _approveWithOtherShare() async {
    final l10n = AppLocalizations.of(context)!;
    final amount = widget.expense.amountRupiah;
    final ownerBp = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.costWhoBears),
        children: [
          for (final bp in {10000, 0, widget.args.plotShareOwnerBp})
            SimpleDialogOption(
              key: Key('expense_share_choice_$bp'),
              padding: const EdgeInsets.all(16),
              onPressed: () => Navigator.of(ctx).pop(bp),
              child: Text(
                expenseShareSentence(
                  l10n,
                  amountRupiah: amount,
                  ownerPortionBp: bp,
                  isOwner: true,
                ),
              ),
            ),
        ],
      ),
    );
    if (ownerBp == null || !mounted) return;
    await _run(
      () => ref
          .read(expenseRepositoryProvider)
          .approveExpense(
            expenseId: widget.expense.id,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
            overrideOwnerPortionBp: ownerBp,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final e = widget.expense;
    final isOwner = widget.args.isOwner;
    final photo = e.photoPath;
    final arrival = e.arrivalPhotoPath;
    final photoLabel = e.isPaid
        ? l10n.costReceiptPhotoLabel
        : l10n.costStatePhotoLabel;
    return Scaffold(
      key: const Key('expense_detail_screen'),
      appBar: AppBar(title: Text(e.category)),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.screenPadding),
        children: [
          Text(
            formatRupiah(e.amountRupiah),
            style: theme.textTheme.headlineMedium,
          ),
          Text(expenseStageText(l10n, e.stage)),
          Text(formatDateForPeople(e.dateForList)),
          if (e.quantityBought != null)
            Text(
              l10n.costQuantityLine(
                '${formatQuantity(e.quantityBought!)} ${e.unit ?? ''}'.trim(),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            expenseShareSentence(
              l10n,
              amountRupiah: e.amountRupiah,
              ownerPortionBp: e.ownerPortionBp,
              isOwner: isOwner,
            ),
          ),
          ...expenseQuestionNotes(l10n, e),
          AppSectionTitle(photoLabel),
          if (photo == null)
            Text(l10n.costNoPhotoAtAll)
          else
            EvidencePhoto(path: photo, label: photoLabel),
          if (arrival != null) ...[
            AppSectionTitle(l10n.costArrivalPhotoLabel),
            EvidencePhoto(path: arrival, label: l10n.costArrivalPhotoLabel),
          ],
          if (_workers.isNotEmpty) ...[
            AppSectionTitle(l10n.costWorkersTitle),
            for (final w in _workers)
              Text(l10n.costWorkerLine(w.name, w.workDays)),
          ],
          const SizedBox(height: 24),
          if (isOwner && e.stage == ExpenseStage.waitingApproval)
            OutlinedButton(
              key: const Key('approve_other_share_button'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: _busy ? null : _approveWithOtherShare,
              child: Text(l10n.costApproveOtherShare),
            ),
          if (isOwner && e.stage == ExpenseStage.approved)
            OutlinedButton(
              key: const Key('cancel_expense_button'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                foregroundColor: AppTheme.errorColor,
              ),
              onPressed: _busy ? null : _cancel,
              child: Text(l10n.costCancelButton),
            ),
        ],
      ),
    );
  }
}
