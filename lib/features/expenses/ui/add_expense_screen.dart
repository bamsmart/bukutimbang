import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:bukutimbang/features/expenses/ui/record_wage_screen.dart';
import 'package:bukutimbang/features/expenses/ui/request_spending_screen.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart'
    show computePhotoSha256Hex;
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class AddExpenseArgs {
  final String plotId;
  final String? tenancyId;
  final int plotShareOwnerBp;
  final bool isOwner;
  final String actorAccountId;
  final String deviceCode;

  const AddExpenseArgs({
    required this.plotId,
    this.tenancyId,
    required this.plotShareOwnerBp,
    required this.isOwner,
    required this.actorAccountId,
    required this.deviceCode,
  });
}

/// A plot that can carry part of the same receipt.
class _PlotOption {
  final String plotId;
  final String? tenancyId;
  final String name;
  final int areaM2;
  final int? ownerShareBp;
  final amount = TextEditingController();
  bool selected;

  _PlotOption({
    required this.plotId,
    required this.tenancyId,
    required this.name,
    required this.areaM2,
    required this.ownerShareBp,
    required this.selected,
  });
}

enum _Step { what, amount, proof }

/// Records an expense in three steps (`UC-22-T3`): bought what, how much, and
/// the receipt photo. Everything rarely used waits behind one button.
class AddExpenseScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;

  const AddExpenseScreen({super.key, required this.args});

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _otherCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _payDateCtrl = TextEditingController();
  final _useDateCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _unitCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  _Step _step = _Step.what;
  String? _category;
  late ExpensePayer _paidBy;
  ExpenseGroup _group = ExpenseGroup.operational;
  ExpenseResponsibilityMode _mode = ExpenseResponsibilityMode.ownerAll;
  TakenPhoto? _photo;
  int? _limit;
  bool _needsReason = false;
  bool _showMore = false;
  List<_PlotOption>? _plots;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _paidBy = widget.args.isOwner ? ExpensePayer.owner : ExpensePayer.worker;
    _payDateCtrl.text = formatYmdUtc(
      ref.read(clockProvider).nowUtc().toLocal(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_unitCtrl.text.isEmpty) {
      _unitCtrl.text = AppLocalizations.of(context)!.defaultUnitSack;
    }
  }

  @override
  void dispose() {
    for (final c in [
      _otherCtrl,
      _amountCtrl,
      _payDateCtrl,
      _useDateCtrl,
      _qtyCtrl,
      _unitCtrl,
      _reasonCtrl,
      ...?_plots?.map((p) => p.amount),
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _go(_Step step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      _error = null;
    });
  }

  Future<void> _openWage() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => RecordWageScreen(args: widget.args)),
    );
    if (saved == true && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _afterAmount() async {
    final l10n = AppLocalizations.of(context)!;
    final amount = parseTypedRupiah(_amountCtrl.text) ?? 0;
    if (amount <= 0) {
      setState(() => _error = l10n.costAmountMissing);
      return;
    }
    final tenancyId = widget.args.tenancyId;
    if (!widget.args.isOwner && tenancyId != null) {
      final limit = await ref
          .read(expenseControlsRepositoryProvider)
          .getSpendingLimit(tenancyId);
      if (!mounted) return;
      _limit = limit;
      _needsReason = needsSpendingPermission(
        amountRupiah: amount,
        limitRupiah: limit,
      );
    }
    _splitByArea();
    _go(_Step.proof);
  }

  Future<void> _askPermission() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RequestSpendingScreen(
          args: widget.args,
          initialCategory: _category,
          initialAmountRupiah: parseTypedRupiah(_amountCtrl.text),
        ),
      ),
    );
    if (sent == true && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _loadPlots() async {
    final args = widget.args;
    final repo = ref.read(plotRepositoryProvider);
    final options = <_PlotOption>[];
    if (args.isOwner) {
      for (final d in await repo.listOwnerPlots(args.actorAccountId)) {
        final active = d.tenancies
            .where((t) => t.tenancy.status == TenancyStatus.active)
            .firstOrNull;
        final isThis = d.plot.id == args.plotId;
        options.add(
          _PlotOption(
            plotId: d.plot.id,
            tenancyId: isThis ? args.tenancyId : active?.tenancy.id,
            name: d.plot.name,
            areaM2: d.plot.areaM2,
            ownerShareBp: active?.activeRule?.ownerShareBp,
            selected: isThis,
          ),
        );
      }
    } else {
      for (final t in await repo.listWorkerTenancies(args.actorAccountId)) {
        if (t.tenancy.status != TenancyStatus.active) continue;
        options.add(
          _PlotOption(
            plotId: t.plot.id,
            tenancyId: t.tenancy.id,
            name: t.plot.name,
            areaM2: t.plot.areaM2,
            ownerShareBp: t.activeRule?.ownerShareBp,
            selected: t.plot.id == args.plotId,
          ),
        );
      }
    }
    if (!mounted) return;
    setState(() => _plots = options);
    _splitByArea();
  }

  List<_PlotOption> get _selectedPlots =>
      _plots?.where((p) => p.selected).toList() ?? const [];

  bool get _isSplit => _selectedPlots.length > 1;

  void _splitByArea() {
    final total = parseTypedRupiah(_amountCtrl.text) ?? 0;
    final chosen = _selectedPlots;
    if (total <= 0 || chosen.isEmpty) return;
    final parts = splitExpenseByPlotArea(
      totalAmountRupiah: total,
      plots: [
        for (final p in chosen)
          PlotAreaShareInput(plotId: p.plotId, areaM2: p.areaM2),
      ],
    );
    for (final p in chosen) {
      p.amount.text = '${parts[p.plotId]}';
    }
  }

  int _ownerBp(int agreedBp) => switch (_mode) {
    ExpenseResponsibilityMode.ownerAll => 10000,
    ExpenseResponsibilityMode.workerAll => 0,
    ExpenseResponsibilityMode.agreedSplit ||
    ExpenseResponsibilityMode.beforeSplit => agreedBp,
  };

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final amount = parseTypedRupiah(_amountCtrl.text) ?? 0;
    final reason = _reasonCtrl.text.trim();
    void fail(String message) => setState(() => _error = message);

    final shares = _isSplit
        ? [
            for (final p in _selectedPlots)
              ExpensePlotShare(
                plotId: p.plotId,
                tenancyId: p.tenancyId,
                amountRupiah: parseTypedRupiah(p.amount.text) ?? 0,
                ownerPortionBp: _ownerBp(
                  p.ownerShareBp ?? widget.args.plotShareOwnerBp,
                ),
              ),
          ]
        : const <ExpensePlotShare>[];
    if (_isSplit) {
      if (!validateManualPlotExpenseSplit(
        totalAmountRupiah: amount,
        amountByPlotId: {for (final s in shares) s.plotId: s.amountRupiah},
      )) {
        return fail(l10n.costSplitMismatch(formatRupiah(amount)));
      }
      if (!widget.args.isOwner && reason.isEmpty) {
        final controls = ref.read(expenseControlsRepositoryProvider);
        for (final s in shares) {
          final limit = await controls.getSpendingLimit(s.tenancyId!);
          if (!mounted) return;
          if (needsSpendingPermission(
            amountRupiah: s.amountRupiah,
            limitRupiah: limit,
          )) {
            _needsReason = true;
            return fail(l10n.costUrgentReasonMissing);
          }
        }
      }
    } else if (_needsReason && reason.isEmpty) {
      return fail(l10n.costUrgentReasonMissing);
    }
    final rawQty = _qtyCtrl.text.trim();
    final qty = parseTypedQuantity(rawQty);
    if (rawQty.isNotEmpty && (qty == null || qty == 0)) {
      return fail(l10n.costQuantityInvalid);
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(expenseRepositoryProvider);
    final photo = _photo;
    final sha = photo == null ? null : computePhotoSha256Hex(photo.bytes);
    final useDate = _useDateCtrl.text.trim();
    try {
      if (_isSplit) {
        await repo.recordSplitExpense(
          shares: shares,
          actorAccountId: widget.args.actorAccountId,
          deviceCode: widget.args.deviceCode,
          category: _category!,
          paidBy: _paidBy,
          payDateYmd: _payDateCtrl.text,
          useDateYmd: useDate.isEmpty ? null : useDate,
          group: _group,
          photoPath: photo?.localPath,
          photoSha256: sha,
          quantityBought: qty,
          unit: qty == null ? null : _unitCtrl.text.trim(),
          urgentReason: reason,
        );
      } else {
        await repo.recordExpense(
          plotId: widget.args.plotId,
          tenancyId: widget.args.tenancyId,
          actorAccountId: widget.args.actorAccountId,
          deviceCode: widget.args.deviceCode,
          category: _category!,
          amountRupiah: amount,
          ownerPortionBp: _ownerBp(widget.args.plotShareOwnerBp),
          paidBy: _paidBy,
          payDateYmd: _payDateCtrl.text,
          useDateYmd: useDate.isEmpty ? null : useDate,
          group: _group,
          photoPath: photo?.localPath,
          photoSha256: sha,
          quantityBought: qty,
          unit: qty == null ? null : _unitCtrl.text.trim(),
          urgentReason: reason,
        );
      }
      if (!mounted) return;
      showSavedMessage(context, l10n.costSavedMessage);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) fail(l10n.costSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: const Key('add_expense_screen'),
    child: switch (_step) {
      _Step.what => _whatStep(),
      _Step.amount => _amountStep(),
      _Step.proof => _proofStep(),
    },
  );

  Widget _whatStep() {
    final l10n = AppLocalizations.of(context)!;
    final choices = [
      (l10n.expenseCategoryFertilizer, Icons.grass, 'pupuk'),
      (l10n.costCategoryChemical, Icons.science_outlined, 'obat'),
      (l10n.costCategoryTransport, Icons.local_shipping_outlined, 'ongkos'),
      (l10n.costCategoryTool, Icons.handyman_outlined, 'alat'),
    ];
    final isOther =
        _category != null && !choices.any((c) => c.$1 == _category);
    void choose(String name) {
      _category = name;
      _go(_Step.amount);
    }

    return AppStepForm(
      title: l10n.expenseAddScreenTitle,
      question: l10n.costWhatQuestion,
      buttonKey: const Key('expense_other_button'),
      buttonLabel: l10n.costOtherButton,
      errorText: _error,
      onPressed: () {
        final typed = _otherCtrl.text.trim();
        if (typed.isEmpty) {
          setState(() => _error = l10n.costOtherMissing);
        } else {
          choose(typed);
        }
      },
      children: [
        for (final (name, icon, id) in choices)
          _ChoiceTile(
            key: Key('expense_category_$id'),
            icon: icon,
            label: name,
            selected: _category == name,
            onTap: () => choose(name),
          ),
        _ChoiceTile(
          key: const Key('expense_category_upah'),
          icon: Icons.groups_outlined,
          label: l10n.costCategoryWage,
          selected: false,
          onTap: _openWage,
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('expense_category_field'),
          controller: _otherCtrl,
          decoration: InputDecoration(
            labelText: l10n.costOtherLabel,
            helperText: isOther ? _category : null,
          ),
        ),
      ],
    );
  }

  Widget _amountStep() {
    final l10n = AppLocalizations.of(context)!;
    return AppStepForm(
      title: _category!,
      question: l10n.costAmountQuestion,
      onBack: () => _go(_Step.what),
      buttonKey: const Key('expense_next_button'),
      buttonLabel: l10n.costNextButton,
      errorText: _error,
      onPressed: _afterAmount,
      children: [
        TextField(
          key: const Key('expense_amount_field'),
          controller: _amountCtrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: Theme.of(context).textTheme.headlineMedium,
          decoration: InputDecoration(
            labelText: l10n.costAmountLabel,
            prefixText: 'Rp',
          ),
          onSubmitted: (_) => _afterAmount(),
        ),
      ],
    );
  }

  Widget _proofStep() {
    final l10n = AppLocalizations.of(context)!;
    final amount = parseTypedRupiah(_amountCtrl.text) ?? 0;
    final isOwner = widget.args.isOwner;
    return AppStepForm(
      title: '${_category!} ${formatRupiah(amount)}',
      question: l10n.costProofQuestion,
      onBack: () => _go(_Step.amount),
      buttonKey: const Key('expense_save_button'),
      buttonLabel: l10n.expenseSaveButton,
      errorText: _error,
      onPressed: _saving ? null : _save,
      children: [
        if (_needsReason) ...[
          _Notice(
            key: const Key('expense_limit_notice'),
            text: _limit == null
                ? l10n.costUrgentReasonMissing
                : l10n.costLimitNotice(formatRupiah(_limit!)),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('expense_ask_permission_button'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: _askPermission,
            child: Text(l10n.costAskPermissionButton),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('expense_urgent_reason_field'),
            controller: _reasonCtrl,
            decoration: InputDecoration(labelText: l10n.costUrgentReasonLabel),
          ),
          const SizedBox(height: 16),
        ],
        AppPhotoField(
          buttonKey: const Key('expense_photo_button'),
          label: l10n.costReceiptPhotoButton,
          photo: _photo,
          onTaken: (p) => setState(() => _photo = p),
        ),
        if (_photo == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l10n.costNoPhotoNote),
          ),
        const SizedBox(height: 16),
        if (isOwner) ...[
          for (final (payer, label) in [
            (ExpensePayer.owner, l10n.costPayerStoreDirect),
            (ExpensePayer.worker, l10n.expensePayerWorker),
          ])
            _ChoiceTile(
              key: Key('expense_payer_${payer.name}'),
              icon: _paidBy == payer
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              label: label,
              selected: _paidBy == payer,
              onTap: () => setState(() => _paidBy = payer),
            ),
          const SizedBox(height: 8),
        ],
        if (!_isSplit)
          Text(
            expenseShareSentence(
              l10n,
              amountRupiah: amount,
              ownerPortionBp: _ownerBp(widget.args.plotShareOwnerBp),
              isOwner: isOwner,
            ),
            key: const Key('expense_share_sentence'),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        if (!isOwner) Text(l10n.costOwnerMayChange),
        const SizedBox(height: 12),
        if (!_showMore)
          TextButton(
            key: const Key('expense_more_button'),
            onPressed: () => setState(() => _showMore = true),
            child: Text(l10n.costMoreButton),
          )
        else
          ..._moreFields(l10n),
      ],
    );
  }

  List<Widget> _moreFields(AppLocalizations l10n) => [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            key: const Key('expense_qty_bought_field'),
            controller: _qtyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.costQuantityLabel),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            key: const Key('expense_unit_field'),
            controller: _unitCtrl,
            decoration: InputDecoration(labelText: l10n.costUnitLabel),
          ),
        ),
      ],
    ),
    const SizedBox(height: 12),
    AppDateField(
      key: const Key('expense_pay_date_field'),
      controller: _payDateCtrl,
      label: l10n.costPayDateLabel,
    ),
    const SizedBox(height: 12),
    AppDateField(
      key: const Key('expense_use_date_field'),
      controller: _useDateCtrl,
      label: l10n.costUseDateLabel,
      helperText: l10n.costUseDateHelper,
      canClear: true,
    ),
    if (!widget.args.isOwner)
      SwitchListTile(
        key: const Key('expense_paid_by_owner_switch'),
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.expensePayerOwner),
        value: _paidBy == ExpensePayer.owner,
        onChanged: (v) => setState(
          () => _paidBy = v ? ExpensePayer.owner : ExpensePayer.worker,
        ),
      ),
    if (widget.args.isOwner) ...[
      const SizedBox(height: 12),
      Text(l10n.costWhoBears, style: Theme.of(context).textTheme.titleMedium),
      RadioGroup<ExpenseResponsibilityMode>(
        groupValue: _mode,
        onChanged: (v) => setState(() => _mode = v ?? _mode),
        child: Column(
          children: [
            for (final (mode, label) in [
              (ExpenseResponsibilityMode.ownerAll, l10n.costBearOwner),
              (ExpenseResponsibilityMode.workerAll, l10n.costBearWorker),
              (ExpenseResponsibilityMode.agreedSplit, l10n.costBearSplit),
            ])
              RadioListTile(
                key: Key('expense_bear_${mode.name}'),
                contentPadding: EdgeInsets.zero,
                title: Text(label),
                value: mode,
              ),
          ],
        ),
      ),
    ],
    SwitchListTile(
      key: const Key('expense_investment_switch'),
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.costInvestmentSwitch),
      value: _group == ExpenseGroup.investment,
      onChanged: (v) => setState(
        () => _group = v ? ExpenseGroup.investment : ExpenseGroup.operational,
      ),
    ),
    if (_plots == null)
      TextButton(
        key: const Key('expense_split_button'),
        onPressed: _loadPlots,
        child: Text(l10n.costSplitButton),
      )
    else if (_plots!.length < 2)
      Text(l10n.costSplitOnlyOne)
    else ...[
      const SizedBox(height: 12),
      Text(l10n.costSplitTitle, style: Theme.of(context).textTheme.titleMedium),
      for (final p in _plots!)
        CheckboxListTile(
          key: Key('expense_split_plot_${p.plotId}'),
          contentPadding: EdgeInsets.zero,
          title: Text(p.name),
          subtitle: _isSplit && p.selected
              ? TextField(
                  key: Key('expense_split_amount_${p.plotId}'),
                  controller: p.amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(prefixText: 'Rp'),
                )
              : null,
          value: p.selected,
          onChanged: p.plotId == widget.args.plotId
              ? null
              : (v) {
                  setState(() => p.selected = v ?? false);
                  _splitByArea();
                },
        ),
    ],
  ];
}

/// "Anda menanggung Rp..., penggarap Rp..." so nobody approves blindly.
String expenseShareSentence(
  AppLocalizations l10n, {
  required int amountRupiah,
  required int ownerPortionBp,
  required bool isOwner,
}) {
  final owner = ownerPortionRupiahR8(
    amountRupiah: amountRupiah,
    ownerPortionBp: ownerPortionBp,
  );
  final worker = amountRupiah - owner;
  return isOwner
      ? l10n.costShareForOwner(formatRupiah(owner), formatRupiah(worker))
      : l10n.costShareForWorker(formatRupiah(owner), formatRupiah(worker));
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: selected ? AppTheme.lightGreenSurfaceColor : AppTheme.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
        side: BorderSide(
          color: selected ? AppTheme.primaryColor : AppTheme.borderColor,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        minTileHeight: 60,
        selected: selected,
        leading: Icon(icon, color: AppTheme.primaryColor),
        title: Text(label, style: Theme.of(context).textTheme.titleMedium),
        onTap: onTap,
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppTheme.warningBackgroundColor,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: const TextStyle(color: AppTheme.warningTextColor, fontSize: 16),
    ),
  );
}
