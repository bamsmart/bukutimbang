import 'package:bukutimbang/features/calendar/data/calendar_repository.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ScheduleSettingsArgs {
  final PlotSchedule schedule;
  final bool isOwner;
  final String actorAccountId;

  const ScheduleSettingsArgs({
    required this.schedule,
    required this.isOwner,
    required this.actorAccountId,
  });
}

/// Owner-only schedule settings screen (`UC-21-T4`).
/// Workers cannot edit recurrence intervals or save schedule changes.
class ScheduleSettingsScreen extends ConsumerStatefulWidget {
  final ScheduleSettingsArgs args;

  const ScheduleSettingsScreen({super.key, required this.args});

  @override
  ConsumerState<ScheduleSettingsScreen> createState() =>
      _ScheduleSettingsScreenState();
}

class _ScheduleSettingsScreenState
    extends ConsumerState<ScheduleSettingsScreen> {
  late final TextEditingController _intervalCtrl;
  late final TextEditingController _nextDateCtrl;
  late final TextEditingController _costCtrl;
  late bool _active;

  @override
  void initState() {
    super.initState();
    final s = widget.args.schedule;
    _intervalCtrl = TextEditingController(text: s.intervalDays.toString());
    _nextDateCtrl = TextEditingController(text: s.nextDateYmd ?? '');
    _costCtrl = TextEditingController(
      text: s.estimatedCostRupiah?.toString() ?? '',
    );
    _active = s.active;
  }

  @override
  void dispose() {
    _intervalCtrl.dispose();
    _nextDateCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!widget.args.isOwner) return;
    final interval = int.tryParse(_intervalCtrl.text.trim());
    if (interval == null || interval <= 0) return;
    final nextDate = _nextDateCtrl.text.trim();
    final cost = int.tryParse(_costCtrl.text.trim());

    await ref.read(calendarRepositoryProvider).updateScheduleByOwner(
      scheduleId: widget.args.schedule.id,
      actorAccountId: widget.args.actorAccountId,
      intervalDays: interval,
      nextDateYmd: nextDate.isEmpty ? null : nextDate,
      clearNextDate: nextDate.isEmpty,
      estimatedCostRupiah: cost,
      clearEstimatedCost: cost == null,
      active: _active,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final canEdit = widget.args.isOwner;

    return Scaffold(
      key: const Key('schedule_settings_screen'),
      appBar: AppBar(title: Text(l10n.calendarSettingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.args.schedule.taskName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (!canEdit) ...[
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  l10n.calendarOwnerOnlyIntervalNote,
                  key: const Key('owner_only_interval_notice'),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            key: const Key('schedule_interval_field'),
            controller: _intervalCtrl,
            enabled: canEdit,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l10n.calendarIntervalDaysLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('schedule_next_date_field'),
            controller: _nextDateCtrl,
            enabled: canEdit,
            decoration: InputDecoration(
              labelText: l10n.calendarNextDateLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('schedule_cost_field'),
            controller: _costCtrl,
            enabled: canEdit,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l10n.calendarEstimatedCostLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            key: const Key('schedule_active_switch'),
            title: Text(l10n.calendarActiveToggle),
            value: _active,
            onChanged: canEdit ? (v) => setState(() => _active = v) : null,
          ),
          const SizedBox(height: 20),
          if (canEdit)
            SizedBox(
              height: 56,
              child: FilledButton(
                key: const Key('schedule_save_button'),
                onPressed: _save,
                child: Text(l10n.calendarSaveScheduleButton),
              ),
            ),
        ],
      ),
    );
  }
}
