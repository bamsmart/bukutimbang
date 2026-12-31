import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/app/widgets/app_screen_parts.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
import 'package:bukutimbang/app/widgets/ask_text_dialog.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/features/expenses/ui/record_wage_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Agreed work prices and the spending limit (`UC-22-T7`, `T8`). The owner
/// fills them in, the worker sees and agrees to them.
class WorkRatesScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;

  const WorkRatesScreen({super.key, required this.args});

  @override
  ConsumerState<WorkRatesScreen> createState() => _WorkRatesScreenState();
}

class _WorkRatesScreenState extends ConsumerState<WorkRatesScreen> {
  List<WorkRate>? _rates;
  int? _limit;

  ExpenseControlsRepository get _repo =>
      ref.read(expenseControlsRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rates = await _repo.listWorkRates(widget.args.plotId);
    final tenancyId = widget.args.tenancyId;
    final limit = tenancyId == null
        ? null
        : await _repo.getSpendingLimit(tenancyId);
    if (!mounted) return;
    setState(() {
      _rates = rates;
      _limit = limit;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      await _load();
    } catch (_) {
      if (mounted) {
        showSavedMessage(context, AppLocalizations.of(context)!.costSaveFailed);
      }
    }
  }

  Future<void> _changeLimit() async {
    final l10n = AppLocalizations.of(context)!;
    final typed = await askForText(
      context,
      title: l10n.costLimitQuestion,
      label: l10n.costAmountLabel,
      missing: l10n.costAmountMissing,
      button: l10n.costLimitSave,
      fieldKey: const Key('spending_limit_field'),
      digitsOnly: true,
    );
    if (typed == null || !mounted) return;
    await _saveLimit(int.tryParse(typed));
  }

  Future<void> _saveLimit(int? limit) => _run(
    () => _repo.setSpendingLimit(
      tenancyId: widget.args.tenancyId!,
      actorAccountId: widget.args.actorAccountId,
      limitRupiah: limit,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isOwner = widget.args.isOwner;
    final rates = _rates;
    return Scaffold(
      key: const Key('work_rates_screen'),
      appBar: AppBar(title: Text(l10n.costRatesTitle)),
      bottomNavigationBar: isOwner
          ? AppBottomButtons(
              primaryKey: const Key('add_work_rate_button'),
              primaryLabel: l10n.costRateAdd,
              onPrimary: () async {
                await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => AddWorkRateScreen(args: widget.args),
                  ),
                );
                if (mounted) await _load();
              },
            )
          : null,
      body: rates == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              children: [
                if (widget.args.tenancyId != null) ..._limitCard(l10n, isOwner),
                AppSectionTitle(l10n.costRatesListTitle),
                if (rates.isEmpty)
                  Text(
                    isOwner ? l10n.costRatesEmptyOwner : l10n.costRatesEmpty,
                  ),
                for (final r in rates.reversed)
                  AppListCard(
                    key: Key('work_rate_${r.id}'),
                    children: [
                      Text(
                        r.workName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(workRateText(l10n, r)),
                      Text(
                        l10n.costRateFrom(
                          formatDateForPeople(r.effectiveFromYmd),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (r.isWorkerApproved)
                        Text(l10n.costRateAgreed)
                      else if (isOwner)
                        Text(l10n.costRateNotAgreed)
                      else
                        FilledButton.tonal(
                          key: Key('agree_work_rate_${r.id}'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(56),
                          ),
                          onPressed: () => _run(
                            () => _repo.approveWorkRateAsWorker(
                              rateId: r.id,
                              actorAccountId: widget.args.actorAccountId,
                            ),
                          ),
                          child: Text(l10n.costRateAgreeButton),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }

  List<Widget> _limitCard(AppLocalizations l10n, bool isOwner) => [
    AppSectionTitle(l10n.costLimitTitle),
    AppListCard(
      children: [
        Text(
          _limit == null
              ? l10n.costLimitNone
              : l10n.costLimitForWorker(formatRupiah(_limit!)),
          key: const Key('spending_limit_text'),
        ),
        if (isOwner) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('change_spending_limit_button'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: _changeLimit,
            child: Text(l10n.costLimitChange),
          ),
          if (_limit != null)
            TextButton(
              key: const Key('remove_spending_limit_button'),
              onPressed: () => _saveLimit(null),
              child: Text(l10n.costLimitRemove),
            ),
        ],
      ],
    ),
  ];
}

class AddWorkRateScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;

  const AddWorkRateScreen({super.key, required this.args});

  @override
  ConsumerState<AddWorkRateScreen> createState() => _AddWorkRateScreenState();
}

class _AddWorkRateScreenState extends ConsumerState<AddWorkRateScreen> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _from = TextEditingController();
  WorkUnit _unit = WorkUnit.area;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _from.text = formatYmdUtc(ref.read(clockProvider).nowUtc().toLocal());
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _from.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final price = parseTypedRupiah(_price.text) ?? 0;
    final missing = _name.text.trim().isEmpty
        ? l10n.costWorkNameMissing
        : price <= 0
        ? l10n.costPriceMissing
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
          .read(expenseControlsRepositoryProvider)
          .saveWorkRate(
            plotId: widget.args.plotId,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
            workName: _name.text,
            unit: _unit,
            unitPriceRupiah: price,
            effectiveFromYmd: _from.text,
          );
      if (!mounted) return;
      showSavedMessage(context, l10n.costRateSaved);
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
      key: const Key('add_work_rate_screen'),
      title: l10n.costRateAdd,
      question: l10n.costRateQuestion,
      buttonKey: const Key('save_work_rate_button'),
      buttonLabel: l10n.costRateSave,
      errorText: _error,
      onPressed: _saving ? null : _save,
      children: [
        TextField(
          key: const Key('work_rate_name_field'),
          controller: _name,
          decoration: InputDecoration(labelText: l10n.costWorkNameLabel),
        ),
        const SizedBox(height: 16),
        Text(l10n.costPaidPer),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final unit in WorkUnit.values)
              ChoiceChip(
                key: Key('work_rate_unit_${unit.dbValue}'),
                label: Text(workUnitLabel(l10n, unit)),
                selected: _unit == unit,
                onSelected: (_) => setState(() => _unit = unit),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('work_rate_price_field'),
          controller: _price,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.costPriceLabel(workUnitLabel(l10n, _unit)),
            prefixText: 'Rp',
          ),
        ),
        const SizedBox(height: 16),
        AppDateField(controller: _from, label: l10n.costRateFromLabel),
      ],
    );
  }
}
