import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart'
    show computePhotoSha256Hex;
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

String workUnitLabel(AppLocalizations l10n, WorkUnit unit) => switch (unit) {
  WorkUnit.area => l10n.costUnitHectare,
  WorkUnit.weight => l10n.costUnitKg,
  WorkUnit.personDay => l10n.costUnitPersonDay,
  WorkUnit.tree => l10n.costUnitTree,
};

/// "Rp350.000 per hektare".
String workRateText(AppLocalizations l10n, WorkRate rate) => l10n.costRatePer(
  formatRupiah(rate.unitPriceRupiah),
  workUnitLabel(l10n, rate.unit),
);

class _WorkerRow {
  final name = TextEditingController();
  final days = TextEditingController(text: '1');

  void dispose() {
    name.dispose();
    days.dispose();
  }
}

enum _WageStep { work, amount, bill }

/// Records piecework or daily wages against the agreed rate (`UC-22-T7`).
class RecordWageScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;

  const RecordWageScreen({super.key, required this.args});

  @override
  ConsumerState<RecordWageScreen> createState() => _RecordWageScreenState();
}

class _RecordWageScreenState extends ConsumerState<RecordWageScreen> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _price = TextEditingController();
  final _billed = TextEditingController();
  final _workDate = TextEditingController();
  final _workers = <_WorkerRow>[_WorkerRow()];
  List<WorkRate> _rates = const [];
  _WageStep _step = _WageStep.work;
  WorkUnit _unit = WorkUnit.personDay;
  TakenPhoto? _photo;
  String? _error;
  bool _saving = false;

  String get _today =>
      formatYmdUtc(ref.read(clockProvider).nowUtc().toLocal());

  @override
  void initState() {
    super.initState();
    _workDate.text = _today;
    _load();
  }

  Future<void> _load() async {
    final rates = await ref
        .read(expenseControlsRepositoryProvider)
        .listWorkRates(widget.args.plotId);
    if (mounted) setState(() => _rates = rates);
  }

  @override
  void dispose() {
    for (final c in [_name, _amount, _price, _billed, _workDate]) {
      c.dispose();
    }
    for (final w in _workers) {
      w.dispose();
    }
    super.dispose();
  }

  /// The rate in effect today for each kind of work.
  List<WorkRate> get _current {
    final seen = <String>{};
    return [
      for (final r in _rates)
        if (seen.add('${r.workName.toLowerCase()}|${r.unit.dbValue}'))
          ?effectiveWorkRate(
            rates: _rates,
            workName: r.workName,
            unit: r.unit,
            dateYmd: _today,
          ),
    ];
  }

  void _go(_WageStep step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      _error = null;
    });
  }

  void _useRate(WorkRate rate) {
    _name.text = rate.workName;
    _unit = rate.unit;
    _price.text = '${rate.unitPriceRupiah}';
    _go(_WageStep.amount);
  }

  List<DailyWorkerInput> get _namedWorkers => [
    for (final w in _workers)
      DailyWorkerInput(
        name: w.name.text.trim(),
        workDays: int.tryParse(w.days.text.trim()) ?? 0,
      ),
  ];

  /// Work in stored units: m², gram, person-days, or trees.
  int? get _workAmount {
    if (_unit == WorkUnit.personDay) {
      final workers = _namedWorkers;
      final total = workers.fold(0, (sum, w) => sum + w.workDays);
      return areDailyWorkersComplete(personDays: total, workers: workers)
          ? total
          : null;
    }
    final typed = parseTypedQuantity(_amount.text);
    if (typed == null) return null;
    final stored = (typed * _unit.divisor).round();
    return stored > 0 ? stored : null;
  }

  void _afterAmount() {
    final l10n = AppLocalizations.of(context)!;
    final amount = _workAmount;
    final price = parseTypedRupiah(_price.text) ?? 0;
    if (amount == null) {
      setState(
        () => _error = _unit == WorkUnit.personDay
            ? l10n.costWorkersMissing
            : l10n.costWorkAmountMissing,
      );
      return;
    }
    if (price <= 0) {
      setState(() => _error = l10n.costPriceMissing);
      return;
    }
    _billed.text =
        '${calculateWageR18(unit: _unit, workAmount: amount, unitPriceRupiah: price)}';
    _go(_WageStep.bill);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final billed = parseTypedRupiah(_billed.text) ?? 0;
    final photo = _photo;
    if (billed <= 0) {
      setState(() => _error = l10n.costAmountMissing);
      return;
    }
    if (_unit == WorkUnit.personDay && photo == null) {
      setState(() => _error = l10n.costWorkPhotoMissing);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(expenseControlsRepositoryProvider).recordWage(
        plotId: widget.args.plotId,
        tenancyId: widget.args.tenancyId,
        actorAccountId: widget.args.actorAccountId,
        deviceCode: widget.args.deviceCode,
        workName: _name.text,
        unit: _unit,
        workAmount: _workAmount!,
        unitPriceRupiah: parseTypedRupiah(_price.text)!,
        billedRupiah: billed,
        // Wages are borne by the owner and never taken from the share again.
        ownerPortionBp: 10000,
        paidBy: widget.args.isOwner ? ExpensePayer.owner : ExpensePayer.worker,
        payDateYmd: _today,
        workDateYmd: _workDate.text,
        workers: _unit == WorkUnit.personDay ? _namedWorkers : const [],
        photoPath: photo?.localPath,
        photoSha256: photo == null ? null : computePhotoSha256Hex(photo.bytes),
      );
      if (!mounted) return;
      showSavedMessage(context, l10n.costSavedMessage);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.costSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: const Key('record_wage_screen'),
    child: switch (_step) {
      _WageStep.work => _workStep(),
      _WageStep.amount => _amountStep(),
      _WageStep.bill => _billStep(),
    },
  );

  Widget _workStep() {
    final l10n = AppLocalizations.of(context)!;
    return AppStepForm(
      title: l10n.costCategoryWage,
      question: l10n.costWorkQuestion,
      buttonKey: const Key('wage_work_next'),
      buttonLabel: l10n.costNextButton,
      errorText: _error,
      onPressed: () {
        if (_name.text.trim().isEmpty) {
          setState(() => _error = l10n.costWorkNameMissing);
        } else {
          _go(_WageStep.amount);
        }
      },
      children: [
        for (final rate in _current)
          Card(
            child: ListTile(
              key: Key('wage_rate_${rate.id}'),
              minTileHeight: 60,
              title: Text(rate.workName),
              subtitle: Text(workRateText(l10n, rate)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _useRate(rate),
            ),
          ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('wage_name_field'),
          controller: _name,
          decoration: InputDecoration(labelText: l10n.costWorkNameLabel),
        ),
        const SizedBox(height: 12),
        Text(l10n.costPaidPer),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final unit in WorkUnit.values)
              ChoiceChip(
                key: Key('wage_unit_${unit.dbValue}'),
                label: Text(workUnitLabel(l10n, unit)),
                selected: _unit == unit,
                onSelected: (_) => setState(() => _unit = unit),
              ),
          ],
        ),
      ],
    );
  }

  Widget _amountStep() {
    final l10n = AppLocalizations.of(context)!;
    final isDaily = _unit == WorkUnit.personDay;
    return AppStepForm(
      title: _name.text.trim(),
      question: isDaily ? l10n.costWhoWorked : l10n.costHowMuchWork,
      onBack: () => _go(_WageStep.work),
      buttonKey: const Key('wage_amount_next'),
      buttonLabel: l10n.costNextButton,
      errorText: _error,
      onPressed: _afterAmount,
      children: [
        if (isDaily) ...[
          for (final (i, w) in _workers.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      key: Key('wage_worker_name_$i'),
                      controller: w.name,
                      decoration: InputDecoration(
                        labelText: l10n.costWorkerName,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: Key('wage_worker_days_$i'),
                      controller: w.days,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.costWorkerDays,
                      ),
                    ),
                  ),
                  if (_workers.length > 1)
                    IconButton(
                      tooltip: l10n.costRemoveWorker,
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        setState(() => _workers.remove(w));
                        WidgetsBinding.instance.addPostFrameCallback(
                          (_) => w.dispose(),
                        );
                      },
                    ),
                ],
              ),
            ),
          TextButton.icon(
            key: const Key('wage_add_worker'),
            onPressed: () => setState(() => _workers.add(_WorkerRow())),
            icon: const Icon(Icons.add),
            label: Text(l10n.costAddWorker),
          ),
          Text(l10n.costNoIdCard),
        ] else
          TextField(
            key: const Key('wage_work_amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.costWorkAmountLabel,
              suffixText: workUnitLabel(l10n, _unit),
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('wage_price'),
          controller: _price,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.costPriceLabel(workUnitLabel(l10n, _unit)),
            prefixText: 'Rp',
          ),
        ),
        const SizedBox(height: 12),
        AppDateField(controller: _workDate, label: l10n.costWorkDate),
      ],
    );
  }

  Widget _billStep() {
    final l10n = AppLocalizations.of(context)!;
    final calculated = calculateWageR18(
      unit: _unit,
      workAmount: _workAmount!,
      unitPriceRupiah: parseTypedRupiah(_price.text)!,
    );
    return AppStepForm(
      title: _name.text.trim(),
      question: l10n.costBilledQuestion,
      onBack: () => _go(_WageStep.amount),
      buttonKey: const Key('wage_save'),
      buttonLabel: l10n.costWageSave,
      errorText: _error,
      onPressed: _saving ? null : _save,
      children: [
        Text(
          l10n.costCalculated(formatRupiah(calculated)),
          key: const Key('wage_calculated'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('wage_billed'),
          controller: _billed,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.costBilledLabel,
            prefixText: 'Rp',
          ),
          onChanged: (_) => setState(() {}),
        ),
        if ((parseTypedRupiah(_billed.text) ?? 0) > calculated)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.costBilledAbove,
              key: const Key('wage_above_note'),
            ),
          ),
        const SizedBox(height: 12),
        AppPhotoField(
          buttonKey: const Key('wage_photo'),
          label: l10n.costWorkPhotoButton,
          photo: _photo,
          onTaken: (p) => setState(() => _photo = p),
        ),
      ],
    );
  }
}
