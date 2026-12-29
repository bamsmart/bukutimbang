import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/notifications/data/notification_repository.dart';
import 'package:bukutimbang/features/notifications/domain/idle_schedule.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AnswerIdleArgs {
  final String plotId;
  final String tenancyId;
  final String plotName;
  final int idleDays;
  final Future<void> Function(
    IdleScheduleAnswer answer,
    String? heldUntilDateYmd,
    String? note,
  )?
  onSubmitAnswer;

  const AnswerIdleArgs({
    required this.plotId,
    required this.tenancyId,
    required this.plotName,
    required this.idleDays,
    this.onSubmitAnswer,
  });
}

/// Worker screen to answer an idle schedule prompt (`UC-20-T5`):
/// choices are `Belum panen`, `Panen ditahan` (with optional new target date),
/// or `Sudah dijual`. Answering stops the owner day-17 escalation.
class AnswerIdleScreen extends ConsumerStatefulWidget {
  final AnswerIdleArgs args;

  const AnswerIdleScreen({super.key, required this.args});

  @override
  ConsumerState<AnswerIdleScreen> createState() => _AnswerIdleScreenState();
}

class _AnswerIdleScreenState extends ConsumerState<AnswerIdleScreen> {
  IdleScheduleAnswer _selected = IdleScheduleAnswer.notHarvested;
  final _targetDateController = TextEditingController();
  final _noteController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _targetDateController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _submitting = true);
    final heldDate = _selected == IdleScheduleAnswer.held &&
            _targetDateController.text.trim().isNotEmpty
        ? _targetDateController.text.trim()
        : null;
    final note =
        _noteController.text.trim().isEmpty ? null : _noteController.text.trim();

    try {
      if (widget.args.onSubmitAnswer != null) {
        await widget.args.onSubmitAnswer!(_selected, heldDate, note);
      } else {
        final session = ref.read(sessionControllerProvider);
        await ref.read(notificationRepositoryProvider).answerIdleSchedule(
              plotId: widget.args.plotId,
              tenancyId: widget.args.tenancyId,
              actorAccountId: session?.accountId ?? 'worker-local',
              deviceCode: session?.deviceCode ?? 'local-hp',
              answer: _selected,
              heldUntilDateYmd: heldDate,
              note: note,
            );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.notifIdleSavedMessage)),
      );
      Navigator.of(context).maybePop(true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      key: const Key('answer_idle_screen'),
      appBar: AppBar(title: Text(l10n.notifAnswerIdleTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.notifAnswerIdlePrompt(
              widget.args.plotName,
              widget.args.idleDays,
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          RadioGroup<IdleScheduleAnswer>(
            groupValue: _selected,
            onChanged: (v) {
              if (v != null) setState(() => _selected = v);
            },
            child: Column(
              children: [
                RadioListTile<IdleScheduleAnswer>(
                  key: const Key('idle_opt_belum_panen'),
                  value: IdleScheduleAnswer.notHarvested,
                  title: Text(l10n.notifIdleOptionNotHarvested),
                ),
                RadioListTile<IdleScheduleAnswer>(
                  key: const Key('idle_opt_ditahan'),
                  value: IdleScheduleAnswer.held,
                  title: Text(l10n.notifIdleOptionHeld),
                ),
                RadioListTile<IdleScheduleAnswer>(
                  key: const Key('idle_opt_sudah_dijual'),
                  value: IdleScheduleAnswer.alreadySold,
                  title: Text(l10n.notifIdleOptionAlreadySold),
                ),
              ],
            ),
          ),
          if (_selected == IdleScheduleAnswer.held) ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('idle_target_date_field'),
              controller: _targetDateController,
              decoration: InputDecoration(
                labelText: l10n.notifIdleNewTargetDateLabel,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const Key('idle_note_field'),
            controller: _noteController,
            decoration: InputDecoration(
              labelText: l10n.notifIdleNoteLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 58,
            child: FilledButton(
              key: const Key('idle_submit_button'),
              onPressed: _submitting ? null : _submit,
              child: Text(l10n.notifIdleSubmitButton),
            ),
          ),
        ],
      ),
    );
  }
}
