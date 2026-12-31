import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/features/calendar/data/calendar_repository.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TaskDetailArgs {
  final CareActivity activity;
  final bool isOwner;
  final String actorAccountId;
  final String deviceCode;

  const TaskDetailArgs({
    required this.activity,
    required this.isOwner,
    required this.actorAccountId,
    required this.deviceCode,
  });
}

/// Detail screen for a plantation care activity (`UC-21-T4`, `K4`).
class TaskDetailScreen extends ConsumerStatefulWidget {
  final TaskDetailArgs args;
  final Future<void> Function(ActivityCompletionSubmission submission)?
  onCompleteOverride;

  const TaskDetailScreen({
    super.key,
    required this.args,
    this.onCompleteOverride,
  });

  @override
  ConsumerState<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class ActivityCompletionSubmission {
  final String? photoPath;
  final bool cannotPhotograph;
  final String? cannotPhotographReason;
  final double? usedQuantity;
  final String? unit;

  const ActivityCompletionSubmission({
    this.photoPath,
    required this.cannotPhotograph,
    this.cannotPhotographReason,
    this.usedQuantity,
    this.unit,
  });
}

class _TaskDetailScreenState extends ConsumerState<TaskDetailScreen> {
  String? _photoPath;
  bool _cannotPhotograph = false;
  final _noPhotoReasonCtrl = TextEditingController();
  final _fertilizerAmountCtrl = TextEditingController();
  final _fertilizerUnitCtrl = TextEditingController();
  final _postponeReasonCtrl = TextEditingController();
  final _postponeDateCtrl = TextEditingController();
  String? _errorText;
  String? _postponeErrorText;
  bool _submitting = false;
  bool _defaultsInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_defaultsInitialized) {
      _defaultsInitialized = true;
      if (_fertilizerUnitCtrl.text.isEmpty) {
        _fertilizerUnitCtrl.text =
            AppLocalizations.of(context)!.defaultUnitSack;
      }
    }
  }

  @override
  void dispose() {
    _noPhotoReasonCtrl.dispose();
    _fertilizerAmountCtrl.dispose();
    _fertilizerUnitCtrl.dispose();
    _postponeReasonCtrl.dispose();
    _postponeDateCtrl.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    final photo = await pickPhotoOrExplain(
      context,
      () => ref.read(evidencePhotoPickerProvider).pick(fromCamera: true),
    );
    if (photo == null || !mounted) return;
    setState(() {
      _photoPath = photo.localPath;
      _cannotPhotograph = false;
      _errorText = null;
    });
  }

  Future<void> _submitComplete() async {
    final l10n = AppLocalizations.of(context)!;
    final act = widget.args.activity;
    final parsedQty = act.isFertilizing
        ? double.tryParse(
            _fertilizerAmountCtrl.text.trim().replaceAll(',', '.'),
          )
        : null;

    final validation = validateActivityCompletion(
      taskName: act.taskName,
      photoPath: _photoPath,
      fromCamera: true,
      cannotPhotograph: _cannotPhotograph,
      cannotPhotographReason: _noPhotoReasonCtrl.text,
      usedQuantity: parsedQty,
    );

    if (!validation.isValid) {
      setState(() {
        _errorText = act.isFertilizing &&
                (_photoPath != null ||
                    (_cannotPhotograph &&
                        _noPhotoReasonCtrl.text.trim().isNotEmpty)) &&
                (parsedQty == null || parsedQty <= 0)
            ? l10n.calendarFertilizerAmountRequired
            : l10n.calendarPhotoOrReasonRequired;
      });
      return;
    }

    setState(() {
      _errorText = null;
      _submitting = true;
    });

    try {
      final submission = ActivityCompletionSubmission(
        photoPath: _photoPath,
        cannotPhotograph: _cannotPhotograph,
        cannotPhotographReason: _cannotPhotograph
            ? _noPhotoReasonCtrl.text.trim()
            : null,
        usedQuantity: parsedQty,
        unit: act.isFertilizing ? _fertilizerUnitCtrl.text.trim() : null,
      );

      if (widget.onCompleteOverride != null) {
        await widget.onCompleteOverride!(submission);
      } else {
        await ref.read(calendarRepositoryProvider).completeActivity(
          activityId: act.id,
          actorAccountId: widget.args.actorAccountId,
          deviceCode: widget.args.deviceCode,
          photoPath: submission.photoPath,
          fromCamera: true,
          cannotPhotograph: submission.cannotPhotograph,
          cannotPhotographReason: submission.cannotPhotographReason,
          usedQuantity: submission.usedQuantity,
          unit: submission.unit,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.calendarTaskSavedMessage)),
      );
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submitPostpone() async {
    final l10n = AppLocalizations.of(context)!;
    if (_postponeReasonCtrl.text.trim().isEmpty) {
      setState(() => _postponeErrorText = l10n.calendarPostponeReasonRequired);
      return;
    }
    if (!isValidYmd(_postponeDateCtrl.text.trim())) {
      setState(() => _postponeErrorText = l10n.dateFormatError);
      return;
    }
    await ref.read(calendarRepositoryProvider).postponeActivity(
      activityId: widget.args.activity.id,
      newPlannedDateYmd: _postponeDateCtrl.text.trim(),
      reason: _postponeReasonCtrl.text.trim(),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final act = widget.args.activity;

    return Scaffold(
      key: const Key('task_detail_screen'),
      appBar: AppBar(title: Text(l10n.calendarTaskDetailTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: Text(act.taskName),
              subtitle: Text(
                [
                  if (act.plotName != null) act.plotName!,
                  act.plannedDateYmd,
                ].join(' • '),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (act.isFertilizing) ...[
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(l10n.calendarFertilizerPhotoHint),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('fertilizer_amount_field'),
              controller: _fertilizerAmountCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.calendarFertilizerAmountLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('fertilizer_unit_field'),
              controller: _fertilizerUnitCtrl,
              decoration: InputDecoration(
                labelText: l10n.calendarFertilizerUnitLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (act.isRubberPestCheck) ...[
            Card(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(l10n.calendarRubberTappingPanelHint),
              ),
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            key: const Key('task_capture_photo_button'),
            onPressed: _submitting ? null : _takePhoto,
            icon: const Icon(Icons.camera_alt),
            label: Text(
              _photoPath != null
                  ? l10n.calendarPhotoCapturedBadge
                  : l10n.calendarPhotoCameraButton,
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('task_cannot_photograph_switch'),
            title: Text(l10n.calendarCannotPhotographToggle),
            value: _cannotPhotograph,
            onChanged: (v) => setState(() {
              _cannotPhotograph = v;
              if (v) _photoPath = null;
              _errorText = null;
            }),
          ),
          if (_cannotPhotograph) ...[
            TextField(
              key: const Key('task_cannot_photograph_reason_field'),
              controller: _noPhotoReasonCtrl,
              decoration: InputDecoration(
                labelText: l10n.calendarCannotPhotographReasonLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_errorText != null) ...[
            Text(
              _errorText!,
              key: const Key('task_completion_error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('task_complete_button'),
              onPressed: _submitting ? null : _submitComplete,
              child: Text(l10n.calendarCompleteButton),
            ),
          ),
          if (widget.args.isOwner) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('task_approve_button'),
                    onPressed: () async {
                      await ref
                          .read(calendarRepositoryProvider)
                          .approveActivityByOwner(
                            activityId: act.id,
                            actorAccountId: widget.args.actorAccountId,
                          );
                      if (context.mounted) Navigator.of(context).pop(true);
                    },
                    child: Text(l10n.calendarApproveButton),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('task_skip_button'),
                    onPressed: () async {
                      await ref.read(calendarRepositoryProvider).skipActivity(
                        activityId: act.id,
                        reason: l10n.calendarStatusSkipped,
                      );
                      if (context.mounted) Navigator.of(context).pop(true);
                    },
                    child: Text(l10n.calendarSkipButton),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('task_postpone_reason_field'),
              controller: _postponeReasonCtrl,
              decoration: InputDecoration(
                labelText: l10n.calendarPostponeReasonLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('task_postpone_date_field'),
              controller: _postponeDateCtrl,
              decoration: InputDecoration(
                labelText: l10n.calendarPostponeNewDateLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            if (_postponeErrorText != null) ...[
              Text(
                _postponeErrorText!,
                key: const Key('task_postpone_error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton(
              key: const Key('task_postpone_button'),
              onPressed: _submitPostpone,
              child: Text(l10n.calendarPostponeButton),
            ),
          ],
        ],
      ),
    );
  }
}
