import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/features/garden/ui/record_harvest_screen.dart'
    show OneShotLocationReading, oneShotLocationProvider;
import 'package:bukutimbang/features/plot_points/data/plot_point_repository.dart';
import 'package:bukutimbang/features/plot_points/domain/plot_point_models.dart';
import 'package:bukutimbang/features/plot_points/ui/plot_points_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Photographs one requested point (`UC-36-T2`). Camera only, works offline.
class PointPhotoScreen extends ConsumerStatefulWidget {
  final PlotPointsArgs args;
  final PointCheck check;

  const PointPhotoScreen({super.key, required this.args, required this.check});

  @override
  ConsumerState<PointPhotoScreen> createState() => _PointPhotoScreenState();
}

class _PointPhotoScreenState extends ConsumerState<PointPhotoScreen> {
  TakenPhoto? _photo;
  OneShotLocationReading? _location;
  bool _boardMissing = false;
  String? _error;
  bool _saving = false;

  Future<void> _onTaken(TakenPhoto photo) async {
    setState(() => _photo = photo);
    final reading = await ref.read(oneShotLocationProvider).readOnce();
    if (mounted) setState(() => _location = reading);
  }

  Future<void> _submit(Future<void> Function() send) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await send();
      if (!mounted) return;
      showSavedMessage(context, l10n.pointAnswerSaved);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.costSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context)!;
    final photo = _photo;
    if (photo == null) {
      setState(
        () => _error = _boardMissing
            ? l10n.pointTreePhotoMissing
            : l10n.pointPhotoMissing,
      );
      return;
    }
    final at = _location;
    final known = at?.isAvailable ?? false;
    await _submit(
      () => ref
          .read(plotPointRepositoryProvider)
          .answerWithPhoto(
            checkId: widget.check.id,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
            photoPath: photo.localPath,
            boardMissing: _boardMissing,
            lat: known ? at!.lat : null,
            lng: known ? at!.lng : null,
            accuracyMeters: known ? at!.accuracyMeters : null,
            isMockLocation: known && at!.isMockLocation,
          ),
    );
  }

  Future<void> _cannotReach() async {
    final l10n = AppLocalizations.of(context)!;
    final problem = await showDialog<PointProblem>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.pointCannotReachQuestion),
        children: [
          for (final p in [PointProblem.flooded, PointProblem.dangerous])
            SimpleDialogOption(
              key: Key('point_problem_${p.dbValue}'),
              padding: const EdgeInsets.all(20),
              onPressed: () => Navigator.of(ctx).pop(p),
              child: Text(pointProblemText(l10n, p)),
            ),
          SimpleDialogOption(
            padding: const EdgeInsets.all(20),
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.actionCancel),
          ),
        ],
      ),
    );
    if (problem == null || !mounted) return;
    await _submit(
      () => ref
          .read(plotPointRepositoryProvider)
          .answerUnreachable(
            checkId: widget.check.id,
            actorAccountId: widget.args.actorAccountId,
            problem: problem,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AppStepForm(
      key: const Key('point_photo_screen'),
      title: l10n.pointPhotoTitle,
      question: l10n.pointPhotoQuestion,
      buttonKey: const Key('send_point_photo_button'),
      buttonLabel: l10n.pointPhotoSave,
      errorText: _error,
      onPressed: _saving ? null : _send,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: AppTheme.darkGreenColor,
            borderRadius: BorderRadius.circular(AppTheme.numberCardRadius),
          ),
          child: Text(
            '${widget.check.pointNumber}',
            key: const Key('point_big_number'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.onPrimaryColor,
              fontSize: 96,
              height: 1.1,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(_boardMissing ? l10n.pointTreeHint : l10n.pointPhotoHint),
        const SizedBox(height: 12),
        AppPhotoField(
          buttonKey: const Key('point_photo_button'),
          label: l10n.pointPhotoButton,
          photo: _photo,
          onTaken: _onTaken,
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          key: const Key('point_board_missing_switch'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.pointBoardMissing),
          value: _boardMissing,
          onChanged: (v) => setState(() => _boardMissing = v),
        ),
        TextButton(
          key: const Key('point_cannot_reach_button'),
          onPressed: _saving ? null : _cannotReach,
          child: Text(l10n.pointCannotReachButton),
        ),
      ],
    );
  }
}
