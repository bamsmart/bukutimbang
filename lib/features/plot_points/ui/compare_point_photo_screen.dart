import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_screen_parts.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
import 'package:bukutimbang/app/widgets/ask_text_dialog.dart';
import 'package:bukutimbang/core/photo/evidence_photo.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/features/plot_points/data/plot_point_repository.dart';
import 'package:bukutimbang/features/plot_points/domain/plot_point_models.dart';
import 'package:bukutimbang/features/plot_points/ui/plot_points_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The new photo beside the previous one of the same point (`UC-36-T3`).
/// "Baik" is an opinion about the photo, never proof that work was done.
class ComparePointPhotoScreen extends ConsumerStatefulWidget {
  final PlotPointsArgs args;
  final PointCheck check;

  const ComparePointPhotoScreen({
    super.key,
    required this.args,
    required this.check,
  });

  @override
  ConsumerState<ComparePointPhotoScreen> createState() =>
      _ComparePointPhotoScreenState();
}

class _ComparePointPhotoScreenState
    extends ConsumerState<ComparePointPhotoScreen> {
  bool _saving = false;

  Future<void> _review(String? question) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _saving = true);
    try {
      await ref
          .read(plotPointRepositoryProvider)
          .review(
            checkId: widget.check.id,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
            question: question,
          );
      if (!mounted) return;
      showSavedMessage(context, l10n.pointReviewSaved);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showSavedMessage(context, l10n.costSaveFailed);
      }
    }
  }

  Future<void> _ask() async {
    final l10n = AppLocalizations.of(context)!;
    final question = await askForText(
      context,
      title: l10n.pointAskTitle,
      label: l10n.pointAskLabel,
      missing: l10n.pointAskMissing,
      button: l10n.pointAskSend,
      fieldKey: const Key('point_question_field'),
    );
    if (question != null && mounted) await _review(question);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final c = widget.check;
    final previous = c.previousPhotoPath;
    final newLabel = l10n.pointNewPhoto(formatMomentForPeople(c.takenAt!));
    return Scaffold(
      key: const Key('compare_point_photo_screen'),
      appBar: AppBar(title: Text(l10n.pointNumber(c.pointNumber))),
      bottomNavigationBar: c.isReviewed
          ? null
          : AppBottomButtons(
              primaryKey: const Key('point_good_button'),
              primaryLabel: l10n.pointGoodButton,
              onPrimary: _saving ? null : () => _review(null),
              secondaryKey: const Key('point_ask_button'),
              secondaryLabel: l10n.pointAskButton,
              onSecondary: _saving ? null : _ask,
            ),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.screenPadding),
        children: [
          if (c.isReviewed) Text(l10n.pointReviewed),
          if (c.problem == PointProblem.boardMissing)
            AppQuestionNote(l10n.pointNeedsBoard),
          AppSectionTitle(newLabel),
          EvidencePhoto(
            key: const Key('point_new_photo'),
            path: c.photoPath!,
            label: newLabel,
          ),
          if (previous == null) ...[
            const SizedBox(height: 16),
            Text(l10n.pointFirstPhoto, key: const Key('point_first_photo')),
          ] else ...[
            AppSectionTitle(
              c.previousTakenAt == null
                  ? l10n.pointOldPhoto
                  : l10n.pointOldPhotoOn(formatMomentForPeople(c.previousTakenAt!)),
            ),
            EvidencePhoto(
              key: const Key('point_old_photo'),
              path: previous,
              label: l10n.pointOldPhoto,
            ),
          ],
          const SizedBox(height: 16),
          Text(l10n.pointNotProof),
        ],
      ),
    );
  }
}
