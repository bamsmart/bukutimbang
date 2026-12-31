import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/features/calendar/data/calendar_repository.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/calendar/ui/schedule_settings_screen.dart';
import 'package:bukutimbang/features/calendar/ui/task_detail_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CalendarScreenArgs {
  final String? plotId;
  final String? plotName;
  final bool isOwner;
  final String actorAccountId;
  final String deviceCode;

  const CalendarScreenArgs({
    this.plotId,
    this.plotName,
    required this.isOwner,
    required this.actorAccountId,
    required this.deviceCode,
  });
}

/// Plantation care calendar screen (`UC-21-T4`).
///
/// - Workers with multiple plots see ONE date-sorted list with each row showing
///   its plot name, plus filter chips per plot (`UC-21`).
/// - Owners see schedule settings and approval actions; workers cannot edit
///   recurrence intervals (`UC-21-T4`).
class CalendarScreen extends ConsumerStatefulWidget {
  final CalendarScreenArgs args;
  final List<CareActivity>? preloadedActivities;
  final List<PlotSchedule>? preloadedSchedules;
  final Map<String, String>? preloadedPlotNames;
  final void Function(CareActivity activity)? onOpenActivity;
  final void Function(PlotSchedule schedule)? onOpenScheduleSettings;

  const CalendarScreen({
    super.key,
    required this.args,
    this.preloadedActivities,
    this.preloadedSchedules,
    this.preloadedPlotNames,
    this.onOpenActivity,
    this.onOpenScheduleSettings,
  });

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  List<CareActivity> _activities = const [];
  List<PlotSchedule> _schedules = const [];
  Map<String, String> _plotNames = const {};
  String? _selectedPlotFilter;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selectedPlotFilter = widget.args.plotId;
    if (widget.preloadedActivities != null ||
        widget.preloadedSchedules != null) {
      _activities = List<CareActivity>.from(widget.preloadedActivities ?? const [])
        ..sort((a, b) => a.plannedDateYmd.compareTo(b.plannedDateYmd));
      _schedules = widget.preloadedSchedules ?? const [];
      _plotNames = _derivePlotNames(
        widget.preloadedPlotNames,
        _activities,
      );
      _loading = false;
    } else {
      _load();
    }
  }

  Map<String, String> _derivePlotNames(
    Map<String, String>? provided,
    List<CareActivity> activities,
  ) {
    final map = <String, String>{...?provided};
    for (final a in activities) {
      if (a.plotName != null && a.plotName!.isNotEmpty) {
        map[a.plotId] = a.plotName!;
      }
    }
    return map;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(calendarRepositoryProvider);
    List<CareActivity> acts;
    List<PlotSchedule> scheds = const [];
    if (widget.args.plotId != null && widget.args.plotId!.isNotEmpty) {
      acts = await repo.listActivitiesForPlot(widget.args.plotId!);
      scheds = await repo.listSchedulesForPlot(widget.args.plotId!);
    } else {
      acts = await repo.listActivitiesForWorker(
        workerAccountId: widget.args.actorAccountId,
      );
    }
    if (!mounted) return;
    setState(() {
      _activities = acts;
      _schedules = scheds;
      _plotNames = _derivePlotNames(null, acts);
      _loading = false;
    });
  }

  List<CareActivity> get _filteredActivities {
    final filter = _selectedPlotFilter;
    final list = filter == null
        ? _activities
        : _activities.where((a) => a.plotId == filter).toList();
    list.sort((a, b) => a.plannedDateYmd.compareTo(b.plannedDateYmd));
    return list;
  }

  String _statusLabel(AppLocalizations l10n, CareActivityStatus status) {
    return switch (status) {
      CareActivityStatus.scheduled => l10n.calendarStatusScheduled,
      CareActivityStatus.approved => l10n.calendarStatusApproved,
      CareActivityStatus.unapproved => l10n.calendarStatusUnapproved,
      CareActivityStatus.postponed => l10n.calendarStatusPostponed,
      CareActivityStatus.skipped => l10n.calendarStatusSkipped,
      CareActivityStatus.done => l10n.calendarStatusDone,
      CareActivityStatus.overdue => l10n.calendarStatusOverdue,
    };
  }

  Color _statusColor(CareActivityStatus status, ColorScheme scheme) {
    return switch (status) {
      CareActivityStatus.done => Colors.green.shade700,
      CareActivityStatus.approved => scheme.primary,
      CareActivityStatus.overdue => scheme.error,
      CareActivityStatus.postponed => Colors.orange.shade800,
      CareActivityStatus.unapproved => Colors.amber.shade900,
      CareActivityStatus.skipped => scheme.outline,
      CareActivityStatus.scheduled => scheme.secondary,
    };
  }

  Future<void> _openAddAdHocDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final targetPlotId =
        _selectedPlotFilter ??
        widget.args.plotId ??
        (_plotNames.isNotEmpty ? _plotNames.keys.first : null);
    if (targetPlotId == null) return;

    final nameCtrl = TextEditingController();
    final dateCtrl = TextEditingController();
    bool? created;
    try {
      created = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.calendarAddAdHocButton),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('adhoc_task_name_field'),
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: l10n.calendarAdHocTaskNameLabel,
                ),
              ),
              const SizedBox(height: 12),
              AppDateField(
                key: const Key('adhoc_task_date_field'),
                controller: dateCtrl,
                label: l10n.calendarAdHocTaskDateLabel,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.plotsBackButton),
            ),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    dateCtrl.text.trim().isEmpty) {
                  return;
                }
                try {
                  await ref.read(calendarRepositoryProvider).createActivity(
                    plotId: targetPlotId,
                    taskName: nameCtrl.text.trim(),
                    plannedDateYmd: dateCtrl.text.trim(),
                    actorAccountId: widget.args.actorAccountId,
                    deviceCode: widget.args.deviceCode,
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                } on FormatException {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(l10n.datePickerMissingError)),
                    );
                  }
                } on ArgumentError {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(l10n.datePickerMissingError)),
                    );
                  }
                }
              },
              child: Text(l10n.calendarSaveScheduleButton),
            ),
          ],
        ),
      );
    } finally {
      nameCtrl.dispose();
      dateCtrl.dispose();
    }
    if (created == true && mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final filtered = _filteredActivities;

    return Scaffold(
      key: const Key('calendar_screen'),
      appBar: AppBar(
        title: Text(l10n.calendarScreenTitle),
        actions: [
          if (widget.args.isOwner && _schedules.isNotEmpty)
            IconButton(
              key: const Key('open_schedule_settings_button'),
              icon: const Icon(Icons.tune),
              tooltip: l10n.calendarSettingsTitle,
              onPressed: () async {
                final first = _schedules.first;
                if (widget.onOpenScheduleSettings != null) {
                  widget.onOpenScheduleSettings!(first);
                } else {
                  final changed = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => ScheduleSettingsScreen(
                        args: ScheduleSettingsArgs(
                          schedule: first,
                          isOwner: widget.args.isOwner,
                          actorAccountId: widget.args.actorAccountId,
                        ),
                      ),
                    ),
                  );
                  if (changed == true && mounted) await _load();
                }
              },
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_plotNames.length > 1) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        key: const Key('calendar_filter_all'),
                        label: Text(l10n.calendarFilterAllPlots),
                        selected: _selectedPlotFilter == null,
                        onSelected: (_) =>
                            setState(() => _selectedPlotFilter = null),
                      ),
                      for (final entry in _plotNames.entries)
                        ChoiceChip(
                          key: Key('calendar_filter_plot_${entry.key}'),
                          label: Text(entry.value),
                          selected: _selectedPlotFilter == entry.key,
                          onSelected: (_) =>
                              setState(() => _selectedPlotFilter = entry.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (widget.args.isOwner && _schedules.isNotEmpty) ...[
                  Text(
                    l10n.calendarSettingsTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final sched in _schedules)
                    Card(
                      key: Key('schedule_card_${sched.id}'),
                      child: ListTile(
                        title: Text(sched.taskName),
                        subtitle: Text(
                          sched.nextDateYmd == null
                              ? l10n.calendarFirstDatePendingLabel
                              : formatDateForPeople(sched.nextDateYmd!),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              l10n.calendarIntervalDaysShort(
                                sched.intervalDays,
                              ),
                            ),
                            if (sched.estimatedCostRupiah != null)
                              Text(
                                formatRupiah(sched.estimatedCostRupiah!),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                        onTap: () async {
                          if (widget.onOpenScheduleSettings != null) {
                            widget.onOpenScheduleSettings!(sched);
                          } else {
                            final changed = await Navigator.of(context).push<bool>(
                              MaterialPageRoute<bool>(
                                builder: (_) => ScheduleSettingsScreen(
                                  args: ScheduleSettingsArgs(
                                    schedule: sched,
                                    isOwner: widget.args.isOwner,
                                    actorAccountId: widget.args.actorAccountId,
                                  ),
                                ),
                              ),
                            );
                            if (changed == true && mounted) await _load();
                          }
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                ],
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: Text(l10n.calendarNoTasksEmpty)),
                  )
                else
                  for (final act in filtered)
                    Card(
                      key: Key('calendar_activity_${act.id}'),
                      child: ListTile(
                        title: Text(act.taskName),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (act.plotName != null &&
                                act.plotName!.isNotEmpty)
                              Text(act.plotName!),
                            Text(formatDateForPeople(act.plannedDateYmd)),
                          ],
                        ),
                        trailing: Chip(
                          label: Text(
                            _statusLabel(l10n, act.status),
                            style: TextStyle(
                              color: _statusColor(act.status, scheme),
                            ),
                          ),
                        ),
                        onTap: () async {
                          if (widget.onOpenActivity != null) {
                            widget.onOpenActivity!(act);
                          } else {
                            final changed = await Navigator.of(context).push<bool>(
                              MaterialPageRoute<bool>(
                                builder: (_) => TaskDetailScreen(
                                  args: TaskDetailArgs(
                                    activity: act,
                                    isOwner: widget.args.isOwner,
                                    actorAccountId: widget.args.actorAccountId,
                                    deviceCode: widget.args.deviceCode,
                                  ),
                                ),
                              ),
                            );
                            if (changed == true && mounted) await _load();
                          }
                        },
                      ),
                    ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 56,
                  child: OutlinedButton.icon(
                    key: const Key('calendar_add_adhoc_button'),
                    onPressed: _openAddAdHocDialog,
                    icon: const Icon(Icons.add_task),
                    label: Text(l10n.calendarAddAdHocButton),
                  ),
                ),
              ],
            ),
    );
  }
}
