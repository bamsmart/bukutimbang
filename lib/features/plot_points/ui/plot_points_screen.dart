import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_screen_parts.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/features/garden/ui/record_harvest_screen.dart'
    show OneShotLocationReading, oneShotLocationProvider;
import 'package:bukutimbang/features/plot_points/data/plot_point_repository.dart';
import 'package:bukutimbang/features/plot_points/domain/plot_point_models.dart';
import 'package:bukutimbang/features/plot_points/ui/compare_point_photo_screen.dart';
import 'package:bukutimbang/features/plot_points/ui/point_photo_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PlotPointsArgs {
  final String plotId;
  final String plotName;
  final String? tenancyId;
  final bool isOwner;
  final String actorAccountId;
  final String deviceCode;

  const PlotPointsArgs({
    required this.plotId,
    required this.plotName,
    this.tenancyId,
    required this.isOwner,
    required this.actorAccountId,
    required this.deviceCode,
  });
}

String pointProblemText(AppLocalizations l10n, PointProblem p) => switch (p) {
  PointProblem.flooded => l10n.pointFlooded,
  PointProblem.dangerous => l10n.pointDangerous,
  PointProblem.boardMissing => l10n.pointBoardMissing,
};

/// Numbered boards, open photo requests, and photos to look at (`UC-36`).
class PlotPointsScreen extends ConsumerStatefulWidget {
  final PlotPointsArgs args;

  const PlotPointsScreen({super.key, required this.args});

  @override
  ConsumerState<PlotPointsScreen> createState() => _PlotPointsScreenState();
}

class _PlotPointsScreenState extends ConsumerState<PlotPointsScreen> {
  List<PlotPoint>? _points;
  List<PointCheck> _checks = const [];

  PlotPointRepository get _repo => ref.read(plotPointRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final points = await _repo.listPoints(widget.args.plotId);
    final tenancyId = widget.args.tenancyId;
    final checks = tenancyId == null
        ? const <PointCheck>[]
        : await _repo.listChecks(tenancyId);
    if (!mounted) return;
    setState(() {
      _points = points;
      _checks = checks;
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _load();
  }

  Future<void> _remove(PlotPoint p) async {
    final l10n = AppLocalizations.of(context)!;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.pointRemoveQuestion(p.number)),
        content: Text(l10n.pointRemoveBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('confirm_remove_point'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.pointRemoveButton),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    try {
      await _repo.deactivatePoint(
        pointId: p.id,
        actorAccountId: widget.args.actorAccountId,
      );
      await _load();
    } catch (_) {
      if (mounted) showSavedMessage(context, l10n.costSaveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final args = widget.args;
    final now = ref.watch(clockProvider).nowUtc();
    final points = _points;
    final open = _checks
        .where((c) => !c.isAnswered && !c.isMissed(now))
        .toList();
    final missed = _checks.where((c) => c.isMissed(now)).toList();
    final photos = _checks.where((c) => c.photoPath != null).toList();
    final unreachable = _checks
        .where((c) => c.photoPath == null && c.problem != null)
        .toList();
    photos.sort((a, b) => (a.isReviewed ? 1 : 0) - (b.isReviewed ? 1 : 0));
    return Scaffold(
      key: const Key('plot_points_screen'),
      appBar: AppBar(title: Text(l10n.pointsTitle)),
      bottomNavigationBar: args.isOwner && points != null
          ? AppBottomButtons(
              primaryKey: const Key('add_point_button'),
              primaryLabel: l10n.pointAdd,
              onPrimary: () => _open(
                AddPointScreen(
                  args: args,
                  suggestedNumber:
                      points.fold(0, (m, p) => p.number > m ? p.number : m) + 1,
                ),
              ),
            )
          : null,
      body: points == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              children: [
                Text(
                  args.plotName,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (open.isNotEmpty) ...[
                  AppSectionTitle(
                    args.isOwner ? l10n.pointsWaiting : l10n.pointsToPhotograph,
                  ),
                  for (final c in open)
                    AppLinkRow(
                      key: Key('open_check_${c.id}'),
                      icon: Icons.photo_camera_outlined,
                      title: l10n.pointNumber(c.pointNumber),
                      subtitle: l10n.pointDeadline(formatMomentForPeople(c.deadlineAt)),
                      onTap: () => _open(PointPhotoScreen(args: args, check: c)),
                    ),
                ] else if (!args.isOwner) ...[
                  const SizedBox(height: 16),
                  Text(l10n.pointsNothingToDo),
                ],
                if (args.isOwner && photos.isNotEmpty) ...[
                  AppSectionTitle(l10n.pointsPhotos),
                  for (final c in photos)
                    AppLinkRow(
                      key: Key('compare_check_${c.id}'),
                      icon: c.isReviewed
                          ? Icons.check_circle_outline
                          : Icons.compare_outlined,
                      title: l10n.pointNumber(c.pointNumber),
                      subtitle: [
                        formatMomentForPeople(c.takenAt!),
                        c.isReviewed
                            ? l10n.pointReviewed
                            : l10n.pointNotReviewed,
                      ].join(' • '),
                      onTap: () => _open(
                        ComparePointPhotoScreen(args: args, check: c),
                      ),
                    ),
                ],
                if (missed.isNotEmpty) ...[
                  AppSectionTitle(l10n.pointsMissed),
                  for (final c in missed)
                    AppQuestionNote(
                      l10n.pointMissedLine(c.pointNumber, formatMomentForPeople(c.deadlineAt)),
                      key: Key('missed_check_${c.id}'),
                    ),
                ],
                if (unreachable.isNotEmpty) ...[
                  AppSectionTitle(l10n.pointsUnreachable),
                  for (final c in unreachable)
                    Text(
                      '${l10n.pointNumber(c.pointNumber)}: '
                      '${pointProblemText(l10n, c.problem!)}',
                      key: Key('unreachable_check_${c.id}'),
                    ),
                ],
                if (args.isOwner) ...[
                  AppSectionTitle(l10n.pointsBoards(points.length)),
                  if (points.length < kSuggestedPointCount)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        l10n.pointsSuggestion(kSuggestedPointCount),
                        key: const Key('points_suggestion'),
                      ),
                    ),
                  for (final p in points)
                    AppListCard(
                      key: Key('point_${p.id}'),
                      children: [
                        Text(
                          l10n.pointNumber(p.number),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (p.lat == null) Text(l10n.pointNoLocation),
                        if (p.needsNewBoard)
                          AppQuestionNote(
                            l10n.pointNeedsBoard,
                            key: Key('point_needs_board_${p.id}'),
                          ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            key: Key('remove_point_${p.id}'),
                            onPressed: () => _remove(p),
                            child: Text(l10n.pointRemoveButton),
                          ),
                        ),
                      ],
                    ),
                ],
              ],
            ),
    );
  }
}

/// Adds one numbered board, with the location when the phone knows it.
class AddPointScreen extends ConsumerStatefulWidget {
  final PlotPointsArgs args;
  final int suggestedNumber;

  const AddPointScreen({
    super.key,
    required this.args,
    required this.suggestedNumber,
  });

  @override
  ConsumerState<AddPointScreen> createState() => _AddPointScreenState();
}

class _AddPointScreenState extends ConsumerState<AddPointScreen> {
  late final _number = TextEditingController(text: '${widget.suggestedNumber}');
  OneShotLocationReading? _location;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _readLocation();
  }

  Future<void> _readLocation() async {
    final reading = await ref.read(oneShotLocationProvider).readOnce();
    if (mounted) setState(() => _location = reading);
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final number = int.tryParse(_number.text.trim()) ?? 0;
    if (number <= 0) {
      setState(() => _error = l10n.pointNumberMissing);
      return;
    }
    final at = _location;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(plotPointRepositoryProvider);
      final used = await repo.listPoints(widget.args.plotId);
      if (used.any((p) => p.number == number)) {
        if (mounted) setState(() => _error = l10n.pointNumberUsed(number));
        return;
      }
      await repo.addPoint(
        plotId: widget.args.plotId,
        actorAccountId: widget.args.actorAccountId,
        deviceCode: widget.args.deviceCode,
        number: number,
        lat: at?.isAvailable ?? false ? at!.lat : null,
        lng: at?.isAvailable ?? false ? at!.lng : null,
      );
      if (!mounted) return;
      showSavedMessage(context, l10n.pointSaved(number));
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
    final at = _location;
    return AppStepForm(
      key: const Key('add_point_screen'),
      title: l10n.pointAdd,
      question: l10n.pointAddQuestion,
      buttonKey: const Key('save_point_button'),
      buttonLabel: l10n.pointSave,
      errorText: _error,
      onPressed: _saving ? null : _save,
      children: [
        TextField(
          key: const Key('point_number_field'),
          controller: _number,
          keyboardType: TextInputType.number,
          style: Theme.of(context).textTheme.displaySmall,
          decoration: InputDecoration(labelText: l10n.pointNumberLabel),
        ),
        const SizedBox(height: 12),
        Text(l10n.pointAddHint),
        const SizedBox(height: 12),
        if (at != null)
          Text(
            at.isAvailable ? l10n.pointLocationFound : l10n.pointLocationNone,
            key: const Key('point_location_note'),
          ),
      ],
    );
  }
}
