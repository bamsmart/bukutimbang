import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Form screen for adding a new plantation expense (`UC-22-T3`).
class AddExpenseScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;

  const AddExpenseScreen({super.key, required this.args});

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _categoryCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _payDateCtrl = TextEditingController();
  final _useDateCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _unitCtrl = TextEditingController();
  late ExpensePayer _paidBy;
  ExpenseGroup _group = ExpenseGroup.operational;
  ExpenseResponsibilityMode _respMode = ExpenseResponsibilityMode.ownerAll;
  String? _photoPath;
  bool _saving = false;
  bool _defaultsInitialized = false;

  @override
  void initState() {
    super.initState();
    _paidBy = widget.args.isOwner ? ExpensePayer.owner : ExpensePayer.worker;
    _payDateCtrl.text = formatYmdUtc(ref.read(clockProvider).localToday());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_defaultsInitialized) {
      _defaultsInitialized = true;
      final l10n = AppLocalizations.of(context)!;
      if (_categoryCtrl.text.isEmpty) {
        _categoryCtrl.text = l10n.defaultExpenseFertilizer;
      }
      if (_unitCtrl.text.isEmpty) {
        _unitCtrl.text = l10n.defaultUnitSack;
      }
    }
  }

  @override
  void dispose() {
    _categoryCtrl.dispose();
    _amountCtrl.dispose();
    _payDateCtrl.dispose();
    _useDateCtrl.dispose();
    _qtyCtrl.dispose();
    _unitCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = int.tryParse(
      _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    if (amount == null || amount <= 0 || _categoryCtrl.text.trim().isEmpty) {
      return;
    }
    setState(() => _saving = true);
    try {
      final split = calculateExpenseSplitR8(
        amountRupiah: amount,
        mode: _respMode,
        paidBy: _paidBy,
        agreedOwnerBp: widget.args.plotShareOwnerBp,
        plotShareOwnerBp: widget.args.plotShareOwnerBp,
      );
      final qty = double.tryParse(
        _qtyCtrl.text.trim().replaceAll(',', '.'),
      );
      await ref.read(expenseRepositoryProvider).recordExpense(
        plotId: widget.args.plotId,
        tenancyId: widget.args.tenancyId,
        actorAccountId: widget.args.actorAccountId,
        deviceCode: widget.args.deviceCode,
        category: _categoryCtrl.text.trim(),
        amountRupiah: amount,
        ownerPortionBp: split.ownerPortionBp,
        paidBy: _paidBy,
        payDateYmd: _payDateCtrl.text.trim(),
        useDateYmd: _useDateCtrl.text.trim().isEmpty
            ? null
            : _useDateCtrl.text.trim(),
        group: _group,
        photoPath: _photoPath,
        quantityBought: qty,
        unit: qty != null ? _unitCtrl.text.trim() : null,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.expenseSavedMessage)),
      );
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      key: const Key('add_expense_screen'),
      appBar: AppBar(title: Text(l10n.expenseAddScreenTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('expense_category_field'),
            controller: _categoryCtrl,
            decoration: InputDecoration(
              labelText: l10n.expenseCategoryLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('expense_amount_field'),
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l10n.expenseAmountLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('expense_pay_date_field'),
            controller: _payDateCtrl,
            decoration: InputDecoration(
              labelText: l10n.expensePayDateLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('expense_use_date_field'),
            controller: _useDateCtrl,
            decoration: InputDecoration(
              labelText: l10n.expenseUseDateLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<ExpensePayer>(
            segments: [
              ButtonSegment(
                value: ExpensePayer.owner,
                label: Text(l10n.expensePayerOwner),
              ),
              ButtonSegment(
                value: ExpensePayer.worker,
                label: Text(l10n.expensePayerWorker),
              ),
            ],
            selected: {_paidBy},
            onSelectionChanged: (s) => setState(() => _paidBy = s.first),
          ),
          const SizedBox(height: 12),
          SegmentedButton<ExpenseGroup>(
            segments: [
              ButtonSegment(
                value: ExpenseGroup.operational,
                label: Text(l10n.expenseGroupOperational),
              ),
              ButtonSegment(
                value: ExpenseGroup.investment,
                label: Text(l10n.expenseGroupInvestment),
              ),
            ],
            selected: {_group},
            onSelectionChanged: (s) => setState(() => _group = s.first),
          ),
          const SizedBox(height: 12),
          RadioGroup<ExpenseResponsibilityMode>(
            groupValue: _respMode,
            onChanged: (v) {
              if (v != null && widget.args.isOwner) {
                setState(() => _respMode = v);
              }
            },
            child: Column(
              children: [
                RadioListTile(
                  title: Text(l10n.expenseShareOwnerAll),
                  value: ExpenseResponsibilityMode.ownerAll,
                ),
                RadioListTile(
                  title: Text(l10n.expenseShareWorkerAll),
                  value: ExpenseResponsibilityMode.workerAll,
                ),
                RadioListTile(
                  title: Text(l10n.expenseShareSplit),
                  value: ExpenseResponsibilityMode.agreedSplit,
                ),
                RadioListTile(
                  title: Text(l10n.expenseShareBeforeSplit),
                  value: ExpenseResponsibilityMode.beforeSplit,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('expense_qty_bought_field'),
            controller: _qtyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.expenseQuantityBoughtLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('expense_unit_field'),
            controller: _unitCtrl,
            decoration: InputDecoration(
              labelText: l10n.expenseUnitLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => setState(() => _photoPath = 'kamera/nota_biaya.jpg'),
            icon: const Icon(Icons.receipt_long),
            label: Text(
              _photoPath != null
                  ? l10n.expensePhotoAttachedBadge
                  : l10n.expensePhotoButton,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('expense_save_button'),
              onPressed: _saving ? null : _save,
              child: Text(l10n.expenseSaveButton),
            ),
          ),
        ],
      ),
    );
  }
}
