import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_screen_parts.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/evidence_photo.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

String toolConditionText(AppLocalizations l10n, ToolCondition c) => switch (c) {
  ToolCondition.present => l10n.toolPresent,
  ToolCondition.broken => l10n.toolBroken,
  ToolCondition.lost => l10n.toolLost,
};

/// The owner's tools kept by the worker (`UC-22-T9`).
class ToolsScreen extends ConsumerStatefulWidget {
  /// `tenancyId` must be filled.
  final AddExpenseArgs args;

  const ToolsScreen({super.key, required this.args});

  @override
  ConsumerState<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends ConsumerState<ToolsScreen> {
  List<PlotTool>? _tools;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final tools = await ref
        .read(expenseControlsRepositoryProvider)
        .listTools(widget.args.tenancyId!);
    if (mounted) setState(() => _tools = tools);
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isOwner = widget.args.isOwner;
    final now = ref.watch(clockProvider).nowUtc();
    final tools = _tools;
    final replaced = {for (final t in tools ?? <PlotTool>[]) ?t.replacesId};
    final nameById = {for (final t in tools ?? <PlotTool>[]) t.id: t.name};
    final due = tools?.where((t) => t.isCheckDue(now)).length ?? 0;
    return Scaffold(
      key: const Key('tools_screen'),
      appBar: AppBar(title: Text(l10n.toolsTitle)),
      bottomNavigationBar: isOwner
          ? AppBottomButtons(
              primaryKey: const Key('add_tool_button'),
              primaryLabel: l10n.toolAdd,
              onPrimary: () => _open(AddToolScreen(args: widget.args)),
            )
          : null,
      body: tools == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              children: [
                if (tools.isEmpty)
                  Text(isOwner ? l10n.toolsEmptyOwner : l10n.toolsEmptyWorker),
                if (due > 0) ...[
                  AppQuestionNote(
                    l10n.toolsDue(due),
                    key: const Key('tools_due_note'),
                  ),
                  const SizedBox(height: 12),
                ],
                for (final t in tools)
                  AppListCard(
                    key: Key('tool_${t.id}'),
                    children: [
                      Text(
                        t.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        t.returnedAt != null
                            ? l10n.toolReturned
                            : toolConditionText(l10n, t.condition),
                        key: Key('tool_condition_${t.id}'),
                      ),
                      Text(
                        t.lastCheckedAt == null
                            ? l10n.toolNeverChecked
                            : l10n.toolLastChecked(
                                formatMomentForPeople(t.lastCheckedAt!),
                              ),
                      ),
                      if (t.replacesId != null)
                        Text(
                          l10n.toolReplaces(nameById[t.replacesId] ?? t.name),
                          key: Key('tool_replaces_${t.id}'),
                        ),
                      if (t.photoPath != null) ...[
                        const SizedBox(height: 8),
                        EvidencePhoto(path: t.photoPath!, label: t.name),
                      ],
                      const SizedBox(height: 8),
                      if (t.returnedAt == null &&
                          t.condition == ToolCondition.present)
                        OutlinedButton(
                          key: Key('check_tool_${t.id}'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(56),
                          ),
                          onPressed: () => _open(
                            CheckToolScreen(args: widget.args, tool: t),
                          ),
                          child: Text(l10n.toolCheckButton),
                        )
                      else if (isOwner &&
                          t.returnedAt == null &&
                          !replaced.contains(t.id))
                        OutlinedButton(
                          key: Key('replace_tool_${t.id}'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(56),
                          ),
                          onPressed: () => _open(
                            AddToolScreen(args: widget.args, replaces: t),
                          ),
                          child: Text(l10n.toolReplaceButton),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}

/// Six-monthly check, or a report that a tool broke or disappeared.
class CheckToolScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;
  final PlotTool tool;

  const CheckToolScreen({super.key, required this.args, required this.tool});

  @override
  ConsumerState<CheckToolScreen> createState() => _CheckToolScreenState();
}

class _CheckToolScreenState extends ConsumerState<CheckToolScreen> {
  ToolCondition _condition = ToolCondition.present;
  TakenPhoto? _photo;
  String? _error;
  bool _saving = false;

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    if (_photo == null && _condition != ToolCondition.lost) {
      setState(() => _error = l10n.toolPhotoMissing);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(expenseControlsRepositoryProvider)
          .checkTool(
            toolId: widget.tool.id,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
            condition: _condition,
            photoPath: _condition == ToolCondition.lost
                ? null
                : _photo?.localPath,
          );
      if (!mounted) return;
      showSavedMessage(context, l10n.toolSaved);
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
      key: const Key('check_tool_screen'),
      title: widget.tool.name,
      question: l10n.toolCheckQuestion,
      buttonKey: const Key('save_tool_check_button'),
      buttonLabel: l10n.toolCheckSave,
      errorText: _error,
      onPressed: _saving ? null : _save,
      children: [
        RadioGroup<ToolCondition>(
          groupValue: _condition,
          onChanged: (v) => setState(() => _condition = v ?? _condition),
          child: Column(
            children: [
              for (final c in ToolCondition.values)
                RadioListTile(
                  key: Key('tool_condition_choice_${c.dbValue}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(toolConditionText(l10n, c)),
                  value: c,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_condition != ToolCondition.lost)
          AppPhotoField(
            buttonKey: const Key('tool_check_photo'),
            label: l10n.toolPhotoButton,
            photo: _photo,
            onTaken: (p) => setState(() => _photo = p),
          ),
      ],
    );
  }
}

class AddToolScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;

  /// The broken or lost tool that the new one replaces.
  final PlotTool? replaces;

  const AddToolScreen({super.key, required this.args, this.replaces});

  @override
  ConsumerState<AddToolScreen> createState() => _AddToolScreenState();
}

class _AddToolScreenState extends ConsumerState<AddToolScreen> {
  late final _name = TextEditingController(text: widget.replaces?.name);
  List<PlotExpense> _purchases = const [];
  String? _expenseId;
  TakenPhoto? _photo;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.replaces != null) _loadPurchases();
  }

  /// Purchases that may have paid for the replacement.
  Future<void> _loadPurchases() async {
    final all = await ref
        .read(expenseRepositoryProvider)
        .listExpensesForPlot(widget.args.plotId);
    if (!mounted) return;
    setState(
      () => _purchases = [
        for (final e in all)
          if (e.isPaid &&
              !e.isCancelled &&
              !e.isRejected &&
              e.category.toLowerCase().contains('alat'))
            e,
      ],
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    if (_name.text.trim().isEmpty) {
      setState(() => _error = l10n.toolNameMissing);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(expenseControlsRepositoryProvider)
          .addTool(
            plotId: widget.args.plotId,
            tenancyId: widget.args.tenancyId!,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
            name: _name.text,
            photoPath: _photo?.localPath,
            replacesId: widget.replaces?.id,
            expenseId: _expenseId,
          );
      if (!mounted) return;
      showSavedMessage(context, l10n.toolSaved);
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
    final old = widget.replaces;
    return AppStepForm(
      key: const Key('add_tool_screen'),
      title: l10n.toolAdd,
      question: old == null
          ? l10n.toolAddQuestion
          : l10n.toolReplaceQuestion(old.name),
      buttonKey: const Key('save_tool_button'),
      buttonLabel: l10n.toolSave,
      errorText: _error,
      onPressed: _saving ? null : _save,
      children: [
        TextField(
          key: const Key('tool_name_field'),
          controller: _name,
          decoration: InputDecoration(labelText: l10n.toolNameLabel),
        ),
        const SizedBox(height: 12),
        AppPhotoField(
          buttonKey: const Key('tool_photo'),
          label: l10n.toolPhotoButton,
          photo: _photo,
          onTaken: (p) => setState(() => _photo = p),
        ),
        if (_purchases.isNotEmpty) ...[
          AppSectionTitle(l10n.toolPurchaseTitle),
          for (final e in _purchases)
            CheckboxListTile(
              key: Key('tool_purchase_${e.id}'),
              contentPadding: EdgeInsets.zero,
              title: Text('${e.category} ${formatRupiah(e.amountRupiah)}'),
              subtitle: Text(formatDateForPeople(e.dateForList)),
              value: _expenseId == e.id,
              onChanged: (v) =>
                  setState(() => _expenseId = v == true ? e.id : null),
            ),
        ],
      ],
    );
  }
}
