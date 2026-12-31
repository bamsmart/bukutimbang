import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/settlement/data/settlement_repository.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PlotStatusScreenArgs {
  final String plotId;
  final String plotName;
  final PlotStatus currentStatus;
  final int defaultOwnerShareBp;
  final String actorAccountId;
  final String deviceCode;

  const PlotStatusScreenArgs({
    required this.plotId,
    required this.plotName,
    required this.currentStatus,
    required this.defaultOwnerShareBp,
    required this.actorAccountId,
    required this.deviceCode,
  });
}

/// Owner screen for changing plot lifecycle status (`istirahat`, `berhenti`,
/// `pindah_pemilik`) and adding a temporary replacement worker (`penggarap
/// pengganti`) (`UC-24-T5`, `T6`).
class PlotStatusScreen extends ConsumerStatefulWidget {
  final PlotStatusScreenArgs args;

  const PlotStatusScreen({super.key, required this.args});

  @override
  ConsumerState<PlotStatusScreen> createState() => _PlotStatusScreenState();
}

class _PlotStatusScreenState extends ConsumerState<PlotStatusScreen> {
  late PlotStatus _selectedStatus;
  final _restingUntilCtrl = TextEditingController();
  final _tempNameCtrl = TextEditingController();
  final _tempEndDateCtrl = TextEditingController();
  bool _transferCarryHistory = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.args.currentStatus;
  }

  @override
  void dispose() {
    _restingUntilCtrl.dispose();
    _tempNameCtrl.dispose();
    _tempEndDateCtrl.dispose();
    super.dispose();
  }

  void _askForDate() {
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.datePickerMissingError)),
    );
  }

  Future<void> _saveStatus() async {
    if (_selectedStatus == PlotStatus.resting &&
        _restingUntilCtrl.text.trim().isEmpty) {
      _askForDate();
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(settlementRepositoryProvider);
      final today = formatYmdUtc(ref.read(clockProvider).localToday());
      if (_selectedStatus == PlotStatus.resting) {
        await repo.setPlotResting(
          plotId: widget.args.plotId,
          restingUntilYmd: _restingUntilCtrl.text.trim(),
          actorAccountId: widget.args.actorAccountId,
        );
      } else if (_selectedStatus == PlotStatus.closed) {
        await repo.closePlot(
          plotId: widget.args.plotId,
          stopDateYmd: today,
          actorAccountId: widget.args.actorAccountId,
          deviceCode: widget.args.deviceCode,
        );
      } else if (_selectedStatus == PlotStatus.transferred) {
        await repo.transferPlotOwnership(
          plotId: widget.args.plotId,
          carryHistoryToNewOwner: _transferCarryHistory,
          actorAccountId: widget.args.actorAccountId,
          deviceCode: widget.args.deviceCode,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveTempReplacement() async {
    if (_tempNameCtrl.text.trim().isEmpty) return;
    if (_tempEndDateCtrl.text.trim().isEmpty) {
      _askForDate();
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(settlementRepositoryProvider).createTemporaryReplacement(
        plotId: widget.args.plotId,
        replacementWorkerName: _tempNameCtrl.text.trim(),
        ownerShareBp: widget.args.defaultOwnerShareBp,
        startDateYmd: formatYmdUtc(ref.read(clockProvider).localToday()),
        endDateYmd: _tempEndDateCtrl.text.trim(),
        actorAccountId: widget.args.actorAccountId,
        deviceCode: widget.args.deviceCode,
      );
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      key: const Key('plot_status_screen'),
      appBar: AppBar(title: Text(l10n.settlementPlotStatusTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.args.plotName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          RadioGroup<PlotStatus>(
            groupValue: _selectedStatus,
            onChanged: (v) {
              if (v != null) setState(() => _selectedStatus = v);
            },
            child: Column(
              children: [
                RadioListTile(
                  title: Text(l10n.plotLifecycleActive),
                  value: PlotStatus.active,
                ),
                RadioListTile(
                  title: Text(l10n.plotLifecycleResting),
                  value: PlotStatus.resting,
                ),
                RadioListTile(
                  title: Text(l10n.plotLifecycleClosed),
                  value: PlotStatus.closed,
                ),
                RadioListTile(
                  title: Text(l10n.plotLifecycleTransferred),
                  value: PlotStatus.transferred,
                ),
              ],
            ),
          ),
          if (_selectedStatus == PlotStatus.resting) ...[
            AppDateField(
              key: const Key('plot_resting_until_field'),
              controller: _restingUntilCtrl,
              label: l10n.plotRestingUntilLabel,
            ),
            const SizedBox(height: 12),
          ],
          if (_selectedStatus == PlotStatus.transferred) ...[
            SwitchListTile(
              key: const Key('plot_transfer_consent_switch'),
              title: Text(l10n.plotTransferConsentLabel),
              value: _transferCarryHistory,
              onChanged: (v) => setState(() => _transferCarryHistory = v),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('plot_save_status_button'),
              onPressed: _saving ? null : _saveStatus,
              child: Text(l10n.plotSaveStatusButton),
            ),
          ),
          const Divider(height: 32),
          Text(
            l10n.plotTempReplacementTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('temp_replacement_name_field'),
            controller: _tempNameCtrl,
            decoration: InputDecoration(
              labelText: l10n.plotTempReplacementNameLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          AppDateField(
            key: const Key('temp_replacement_end_date_field'),
            controller: _tempEndDateCtrl,
            label: l10n.plotTempReplacementEndDateLabel,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 56,
            child: OutlinedButton(
              key: const Key('temp_replacement_save_button'),
              onPressed: _saving ? null : _saveTempReplacement,
              child: Text(l10n.plotTempReplacementSaveButton),
            ),
          ),
        ],
      ),
    );
  }
}
