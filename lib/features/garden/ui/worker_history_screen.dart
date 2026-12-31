import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/ask_text_dialog.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Worker history screen with per-plot filter chips, remaining unsold harvest
/// kg (K3), >7-day prompt, and unsynced status badges (`UC-17-T6`).
class WorkerHistoryScreen extends ConsumerStatefulWidget {
  final List<WorkerTenancyOverview> tenancies;

  const WorkerHistoryScreen({
    super.key,
    required this.tenancies,
  });

  @override
  ConsumerState<WorkerHistoryScreen> createState() =>
      _WorkerHistoryScreenState();
}

class _WorkerHistoryScreenState extends ConsumerState<WorkerHistoryScreen> {
  String? _selectedPlotId;
  WorkerHistoryData _data = const WorkerHistoryData(harvests: [], sales: []);
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final tenancyIds =
        widget.tenancies.map((t) => t.tenancy.id).toList(growable: false);
    final data = await ref.read(gardenRepositoryProvider).loadWorkerHistory(
      tenancyIds: tenancyIds,
      plotIdFilter: _selectedPlotId,
    );
    if (!mounted) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  Future<void> _cancelWrongPlot(String plotReceiptId) async {
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.gardenWrongPlotCancelTitle),
        content: TextField(
          key: const Key('wrong_plot_cancel_reason_field'),
          controller: controller,
          decoration: InputDecoration(labelText: l10n.gardenWrongPlotReasonLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(l10n.gardenWrongPlotCancelButton),
          ),
        ],
      ),
    );
    if (reason == null || reason.isEmpty) return;

    await ref.read(gardenRepositoryProvider).cancelWrongPlotSale(
      plotReceiptId: plotReceiptId,
      reason: reason,
      actorAccountId: session.accountId,
      deviceCode: session.deviceCode,
    );
    await _load();
  }

  Future<void> _changeState(HarvestRecord harvest, HarvestState state) async {
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;
    final l10n = AppLocalizations.of(context)!;

    String? note;
    String? photoPath;
    if (state != HarvestState.diKebun) {
      final isLost = state == HarvestState.hilang;
      note = await askForText(
        context,
        title: isLost
            ? l10n.gardenHarvestLostTitle
            : l10n.gardenHarvestHoldButton,
        label: isLost
            ? l10n.gardenHarvestLostNoteLabel
            : l10n.gardenHarvestHoldNoteLabel,
        missing: l10n.gardenHarvestStateNoteMissing,
        button: l10n.gardenHarvestStateSaveButton,
        fieldKey: const Key('harvest_state_note_field'),
      );
      if (note == null || !mounted) return;
      if (isLost && harvest.photoPath == null) {
        photoPath = await _askLossPhoto();
        if (!mounted) return;
      }
    }

    await ref
        .read(gardenRepositoryProvider)
        .updateHarvestState(
          harvestId: harvest.id,
          newState: state,
          note: note,
          photoPath: photoPath,
          actorAccountId: session.accountId,
          deviceCode: session.deviceCode,
        );
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.gardenHarvestStateSaved)));
  }

  Future<String?> _askLossPhoto() async {
    final l10n = AppLocalizations.of(context)!;
    final take = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.gardenAddLossPhotoTitle),
        content: Text(l10n.gardenAddLossPhotoBody),
        actions: [
          TextButton(
            key: const Key('harvest_loss_no_photo'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.gardenAddLossPhotoSkip),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.gardenCapturePhotoButton),
          ),
        ],
      ),
    );
    if (take != true || !mounted) return null;
    final photo = await pickPhotoOrExplain(
      context,
      () => ref.read(evidencePhotoPickerProvider).pick(fromCamera: true),
    );
    return photo?.localPath;
  }

  Future<void> _approveOwnerSale(String externalReceiptId) async {
    final l10n = AppLocalizations.of(context)!;
    await ref
        .read(gardenRepositoryProvider)
        .approveOwnerRecordedSale(externalReceiptId);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.gardenOwnerRecordedApproved)));
  }

  /// What the worker can still say about a harvest that is not sold yet.
  Widget _harvestStateActions(HarvestRemainingSummary h) {
    final l10n = AppLocalizations.of(context)!;
    final isHeld = h.harvest.state == HarvestState.ditahan;
    return Wrap(
      spacing: 8,
      children: [
        TextButton(
          key: Key('harvest_hold_${h.harvest.id}'),
          onPressed: () => _changeState(
            h.harvest,
            isHeld ? HarvestState.diKebun : HarvestState.ditahan,
          ),
          child: Text(
            isHeld
                ? l10n.gardenHarvestReleaseButton
                : l10n.gardenHarvestHoldButton,
          ),
        ),
        TextButton(
          key: Key('harvest_lost_${h.harvest.id}'),
          onPressed: () => _changeState(h.harvest, HarvestState.hilang),
          child: Text(l10n.gardenHarvestMarkLostButton),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final nowUtc = ref.read(clockProvider).nowUtc();

    return Scaffold(
      key: const Key('worker_history_screen'),
      appBar: AppBar(title: Text(l10n.gardenHistoryTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      key: const Key('history_filter_all'),
                      label: Text(l10n.gardenFilterAllPlots),
                      selected: _selectedPlotId == null,
                      onSelected: (_) {
                        setState(() {
                          _selectedPlotId = null;
                          _loading = true;
                        });
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                    for (final t in widget.tenancies) ...[
                      FilterChip(
                        key: Key('history_filter_${t.plot.id}'),
                        label: Text(t.plot.name),
                        selected: _selectedPlotId == t.plot.id,
                        onSelected: (_) {
                          setState(() {
                            _selectedPlotId = t.plot.id;
                            _loading = true;
                          });
                          _load();
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.cardGap),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : (_data.harvests.isEmpty && _data.sales.isEmpty)
                        ? Center(child: Text(l10n.gardenNoHistoryEmpty))
                        : ListView(
                            children: [
                              for (final h in _data.harvests) ...[
                                Card(
                                  key: Key('history_harvest_${h.harvest.id}'),
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              '${l10n.gardenHarvestButton} • ${h.harvest.timeIso.substring(0, 10)}',
                                              style:
                                                  theme.textTheme.titleMedium,
                                            ),
                                            if (h.harvest.isUnsynced)
                                              Chip(
                                                key: Key(
                                                  'history_unsynced_${h.harvest.id}',
                                                ),
                                                label: Text(
                                                  l10n.gardenUnsyncedBadge,
                                                ),
                                              ),
                                          ],
                                        ),
                                        if (h.remainingGram > 0)
                                          Text(
                                            l10n.gardenRemainingKgLabel(
                                              formatKg(h.remainingGram),
                                            ),
                                            style: theme.textTheme.bodyLarge
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        Wrap(
                                          spacing: 6,
                                          children: [
                                            if (h.harvest.state ==
                                                HarvestState.ditahan)
                                              Chip(
                                                label: Text(
                                                  l10n.gardenHarvestStateHeldLabel,
                                                ),
                                              ),
                                            if (h.harvest.state ==
                                                HarvestState.hilang)
                                              Chip(
                                                label: Text(
                                                  l10n.gardenHarvestStateLostLabel,
                                                ),
                                              ),
                                            if (h.harvest.isWithoutPhoto)
                                              Chip(
                                                label: Text(
                                                  l10n.gardenNoPhotoBadge,
                                                ),
                                              ),
                                            if (h.harvest.isRecordedLate)
                                              Chip(
                                                label: Text(
                                                  l10n.gardenRecordedLateBadge,
                                                ),
                                              ),
                                          ],
                                        ),
                                        if (h.needsSevenDayPrompt(nowUtc))
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 6,
                                            ),
                                            child: Text(
                                              l10n.gardenSevenDayPrompt,
                                              style: const TextStyle(
                                                color: AppTheme.warningTextColor,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        if (h.hasUnsoldBalance)
                                          _harvestStateActions(h),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              for (final s in _data.sales) ...[
                                Card(
                                  key: Key('history_sale_${s.plotReceiptId}'),
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${s.plotName} • ${s.collectorName}',
                                                style:
                                                    theme.textTheme.titleMedium,
                                              ),
                                            ),
                                            if (s.isUnsynced)
                                              Chip(
                                                key: Key(
                                                  'history_unsynced_${s.plotReceiptId}',
                                                ),
                                                label: Text(
                                                  l10n.gardenUnsyncedBadge,
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${s.dateYmd} • ${formatKg(s.nettoGram)} • ${s.valueRupiah != null ? formatRupiah(s.valueRupiah!) : l10n.gardenPricePendingLabel}',
                                        ),
                                        Wrap(
                                          spacing: 6,
                                          children: [
                                            if (s.isEstimatedKg)
                                              Chip(
                                                label: Text(
                                                  l10n.gardenEstimatedKgBadge,
                                                ),
                                              ),
                                            if (s.isBrondolan)
                                              Chip(
                                                label: Text(
                                                  l10n.gardenBrondolanBadge,
                                                ),
                                              ),
                                            if (s.isCalculationMismatch)
                                              Chip(
                                                label: Text(
                                                  l10n.gardenCalculationMismatchBadge,
                                                ),
                                              ),
                                          ],
                                        ),
                                        if (s.needsWorkerApproval &&
                                            s.externalReceiptId != null &&
                                            !s.isCancelled) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            l10n.gardenOwnerRecordedSaleNote,
                                            style: const TextStyle(
                                              color: AppTheme.warningTextColor,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          FilledButton(
                                            key: Key(
                                              'approve_owner_sale_${s.plotReceiptId}',
                                            ),
                                            onPressed: () => _approveOwnerSale(
                                              s.externalReceiptId!,
                                            ),
                                            child: Text(
                                              l10n.gardenOwnerRecordedApproveButton,
                                            ),
                                          ),
                                        ],
                                        // A receipt made by a collector is
                                        // rejected with a reason (UC-16); only
                                        // the worker's own record is cancelled.
                                        if (s.sourceLabel == 'dari_pengepul' &&
                                            !s.isCancelled &&
                                            !s.isRejectedByWorker)
                                          Align(
                                            alignment: Alignment.centerRight,
                                            child: TextButton(
                                              key: Key(
                                                'reject_receipt_${s.plotReceiptId}',
                                              ),
                                              onPressed: () async {
                                                await context.push(
                                                  rejectPlotReceiptRoute,
                                                  extra: s.plotReceiptId,
                                                );
                                                if (mounted) await _load();
                                              },
                                              child: Text(
                                                l10n.plotRejectReceiptTitle,
                                              ),
                                            ),
                                          )
                                        else if (!s.isCancelled &&
                                            s.sourceLabel != 'dari_pengepul')
                                          Align(
                                            alignment: Alignment.centerRight,
                                            child: TextButton(
                                              onPressed: () => _cancelWrongPlot(
                                                s.plotReceiptId,
                                              ),
                                              child: Text(
                                                l10n.gardenWrongPlotCancelButton,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
