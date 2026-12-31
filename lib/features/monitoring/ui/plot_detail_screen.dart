import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/calendar/ui/calendar_screen.dart';
import 'package:bukutimbang/features/expenses/ui/expenses_screen.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/data/report_inspection_loader.dart';
import 'package:bukutimbang/features/garden/ui/record_sale_screen.dart';
import 'package:bukutimbang/features/kasbon/ui/plot_kasbon_screen.dart';
import 'package:bukutimbang/features/monitoring/data/monitoring_repository.dart';
import 'package:bukutimbang/features/monitoring/domain/yield_monitoring.dart';
import 'package:bukutimbang/features/oversight/ui/oversight_summary_screen.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/points/ui/points_screen.dart';
import 'package:bukutimbang/features/remittances/ui/check_remittance_screen.dart';
import 'package:bukutimbang/features/settlement/ui/plot_status_screen.dart';
import 'package:bukutimbang/features/settlement/ui/settlement_screen.dart';
import 'package:bukutimbang/features/settlement/ui/stop_tenancy_screen.dart';
import 'package:bukutimbang/features/verification/ui/external_verification_screen.dart';
import 'package:bukutimbang/features/plot_points/ui/plot_points_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

class PlotDetailArgs {
  final PlotMonitoringCard card;
  final List<MonthlyYieldPoint>? preloadedSeries;
  final bool isOwner;
  final Future<String?> Function()? onCaptureCameraPhoto;
  final Future<bool> Function(Uri uri)? onLaunchExternalUri;

  const PlotDetailArgs({
    required this.card,
    this.preloadedSeries,
    this.isOwner = true,
    this.onCaptureCameraPhoto,
    this.onLaunchExternalUri,
  });
}

/// Helper returning both icon and localized label for an [AchievementStatus]
/// (status is NEVER conveyed by color alone).
(IconData, String) achievementStatusDisplay(
  AppLocalizations l10n,
  AchievementStatus status,
) {
  return switch (status) {
    AchievementStatus.tooHigh => (Icons.trending_up, l10n.monitorStatusTooHigh),
    AchievementStatus.onTrack => (Icons.check_circle, l10n.monitorStatusOnTrack),
    AchievementStatus.needsAsking => (
        Icons.help_outline,
        l10n.monitorStatusNeedsAsking,
      ),
    AchievementStatus.farBelow => (
        Icons.warning_amber_rounded,
        l10n.monitorStatusFarBelow,
      ),
    AchievementStatus.waitingSale => (
        Icons.inventory_2_outlined,
        l10n.monitorStatusWaitingSale,
      ),
  };
}

/// Plot monitoring detail screen (`UC-19-T4`, `UC-19-T5`):
/// - Fair vs actual bar chart with fertilizing & worker-change markers
/// - Plot average alongside per-hectare benchmark
/// - Edit fair yield (`diisi_pemilik`)
/// - `"Tanya penggarap"` polite WhatsApp launcher (NEVER uses "curang"/"dicuri")
/// - Low-yield reason form enforcing app-camera photo for `sakit`/`hama`/`rusak`
/// - Owner accept / reject reason buttons
/// - Per-tenancy achievement breakdown
class PlotDetailScreen extends ConsumerStatefulWidget {
  final PlotDetailArgs args;

  const PlotDetailScreen({super.key, required this.args});

  @override
  ConsumerState<PlotDetailScreen> createState() => _PlotDetailScreenState();
}

class _PlotDetailScreenState extends ConsumerState<PlotDetailScreen> {
  final _fairYieldKgController = TextEditingController();
  List<MonthlyYieldPoint> _series = const [];
  bool _loadingSeries = true;
  LowYieldReason _selectedReason = LowYieldReason.rain;
  String? _cameraPhotoPath;
  String? _reasonError;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final fair = widget.args.card.fairYield;
    if (fair != null) {
      _fairYieldKgController.text = (fair.fullMonthGram ~/ 1000).toString();
    }
    if (widget.args.preloadedSeries != null) {
      _series = widget.args.preloadedSeries!;
      _loadingSeries = false;
    } else {
      _loadSeries();
    }
  }

  Future<void> _loadSeries() async {
    try {
      final list = await ref.read(monitoringRepositoryProvider).loadMonthlySeries(
            plotDetail: widget.args.card.plotDetail,
            endMonthYm: widget.args.card.monthYm,
          );
      if (!mounted) return;
      setState(() {
        _series = list;
        _loadingSeries = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingSeries = false);
    }
  }

  @override
  void dispose() {
    _fairYieldKgController.dispose();
    super.dispose();
  }

  Future<void> _saveFairYield() async {
    final kg = int.tryParse(
          _fairYieldKgController.text.replaceAll(RegExp(r'[^0-9]'), ''),
        ) ??
        0;
    if (kg <= 0) return;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(monitoringRepositoryProvider).saveOwnerFairYieldOverride(
            plotId: widget.args.card.plotDetail.plot.id,
            monthYm: widget.args.card.monthYm,
            fairGram: kg * 1000,
            actorAccountId: session?.accountId ?? 'owner-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (!mounted) return;
      setState(() => _busy = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
    }
  }

  Future<void> _askWorkerViaWhatsApp() async {
    final l10n = AppLocalizations.of(context)!;
    final plot = widget.args.card.plotDetail.plot;
    final workerName = widget.args.card.plotDetail.tenancies.isNotEmpty
        ? widget.args.card.plotDetail.tenancies.first.tenancy.workerName
        : '';
    final message = l10n.monitorAskWorkerWaMessage(workerName, plot.name);
    final uri = Uri.parse(
      'https://wa.me/?text=${Uri.encodeComponent(message)}',
    );
    if (widget.args.onLaunchExternalUri != null) {
      await widget.args.onLaunchExternalUri!(uri);
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _captureReasonPhoto() async {
    if (widget.args.onCaptureCameraPhoto != null) {
      final path = await widget.args.onCaptureCameraPhoto!();
      if (!mounted) return;
      setState(() {
        _cameraPhotoPath = path;
        _reasonError = null;
      });
      return;
    }
    final captured = await ref.read(photoCaptureServiceProvider).captureAndQueue(
      table: 'patokan_hasil',
      rowId: widget.args.card.plotDetail.plot.id,
      fromCamera: true,
    );
    if (!mounted || captured == null) return;
    setState(() {
      _cameraPhotoPath = captured;
      _reasonError = null;
    });
  }

  Future<void> _submitReason() async {
    final l10n = AppLocalizations.of(context)!;
    if (_selectedReason.requiresCameraPhoto &&
        (_cameraPhotoPath == null || _cameraPhotoPath!.isEmpty)) {
      setState(() => _reasonError = l10n.monitorReasonCameraRequired);
      return;
    }
    final session = ref.read(sessionControllerProvider);
    setState(() {
      _busy = true;
      _reasonError = null;
    });
    try {
      await ref.read(monitoringRepositoryProvider).submitLowYieldReason(
            plotId: widget.args.card.plotDetail.plot.id,
            monthYm: widget.args.card.monthYm,
            currentFairGram:
                widget.args.card.fairYield?.fullMonthGram ?? 330000,
            reason: _selectedReason,
            actorAccountId: session?.accountId ?? 'worker-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
            cameraPhotoPath: _cameraPhotoPath,
            isFromAppCamera: _cameraPhotoPath != null,
          );
      if (!mounted) return;
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _reasonError = e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _respondReason(bool accepted) async {
    setState(() => _busy = true);
    try {
      await ref.read(monitoringRepositoryProvider).respondToLowYieldReason(
            plotId: widget.args.card.plotDetail.plot.id,
            monthYm: widget.args.card.monthYm,
            accepted: accepted,
          );
      if (!mounted) return;
      setState(() => _busy = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
    }
  }

  Future<TenancyDetail?> _pickTenancyIfMultiple(
    BuildContext context,
    List<TenancyDetail> tenancies,
  ) async {
    if (tenancies.isEmpty) return null;
    if (tenancies.length == 1) return tenancies.first;
    final l10n = AppLocalizations.of(context)!;
    return showModalBottomSheet<TenancyDetail>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                l10n.gardenPickTenancyTitle,
                style: Theme.of(sheetCtx).textTheme.titleMedium,
              ),
            ),
            for (final td in tenancies)
              ListTile(
                key: Key('pick_tenancy_${td.tenancy.id}'),
                title: Text(td.tenancy.workerName),
                subtitle: Text(td.tenancy.status.dbValue),
                onTap: () => Navigator.of(sheetCtx).pop(td),
              ),
          ],
        ),
      ),
    );
  }

  /// The owner records a sale on behalf of the worker (`UC-17`).
  Future<void> _recordSaleAsOwner(BuildContext context) async {
    final detail = widget.args.card.plotDetail;
    final chosen = await _pickTenancyIfMultiple(context, detail.tenancies);
    if (chosen == null || !context.mounted) return;
    final harvests = await ref
        .read(gardenRepositoryProvider)
        .listHarvestsWithRemaining(tenancyIds: [chosen.tenancy.id]);
    if (!context.mounted) return;
    final tenancy = WorkerTenancyOverview(
      plot: detail.plot,
      tenancy: chosen.tenancy,
      activeRule: chosen.activeRule,
      activeCode: chosen.activeCode,
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecordSaleScreen(
          args: RecordSaleArgs(
            primaryTenancy: tenancy,
            allActiveTenancies: [tenancy],
            unsoldHarvests: harvests
                .where((h) => h.hasUnsoldBalance)
                .toList(growable: false),
            recordedByOwner: true,
          ),
        ),
      ),
    );
  }

  Future<void> _openInspectLatestReport(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final plot = widget.args.card.plotDetail.plot;
    try {
      final db = ref.read(databaseProvider);
      final row = await db.getOptional(
        '''
        SELECT id
        FROM nota_lahan
        WHERE lahan_id = ? AND dibatalkan_pada IS NULL
        ORDER BY tanggal DESC, dibuat_pada DESC
        LIMIT 1
        ''',
        [plot.id],
      );
      if (!context.mounted) return;
      if (row == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.plotNoReportToInspect)),
        );
        return;
      }
      final args = await loadInspectReportArgs(
        db,
        plotReceiptId: row['id'] as String,
        accountId: ref.read(sessionControllerProvider)?.accountId ?? '',
        nowUtc: ref.read(clockProvider).nowUtc(),
      );
      if (args == null || !context.mounted) return;
      await context.push(inspectReportRoute, extra: args);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.plotNoReportToInspect)),
      );
    }
  }

  String _reasonLabel(AppLocalizations l10n, LowYieldReason r) {
    return switch (r) {
      LowYieldReason.rain => l10n.monitorReasonRain,
      LowYieldReason.leafFall => l10n.monitorReasonLeafFall,
      LowYieldReason.disease => l10n.monitorReasonDisease,
      LowYieldReason.pest => l10n.monitorReasonPest,
      LowYieldReason.damage => l10n.monitorReasonDamage,
      LowYieldReason.fertilizing => l10n.monitorReasonFertilizing,
      LowYieldReason.replanting => l10n.monitorReasonReplanting,
      LowYieldReason.other => l10n.monitorReasonOther,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final card = widget.args.card;
    final plot = card.plotDetail.plot;
    final fair = card.fairYield;
    final ach = card.achievement;

    return Scaffold(
      key: const Key('plot_detail_screen'),
      appBar: AppBar(title: Text(plot.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.args.isOwner) ...[
            RemittancesToCheckCard(plotId: plot.id),
            const SizedBox(height: 16),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (ach != null) ...[
                    Row(
                      children: [
                        Icon(achievementStatusDisplay(l10n, ach.status).$1),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${ach.achievementPercent}% • ${achievementStatusDisplay(l10n, ach.status).$2}',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(l10n.monitorActualYieldLabel(formatKg(card.actualGram))),
                  if (fair != null) ...[
                    Text(
                      l10n.monitorFairYieldLabel(formatKg(fair.proratedGram)),
                    ),
                    Text(
                      l10n.monitorBenchmarkPerHaLabel(
                        formatKg(fair.benchmarkPerHaGram),
                      ),
                    ),
                  ],
                  if (card.plotAverageGram != null)
                    Text(
                      l10n.monitorPlotAverageLabel(
                        formatKg(card.plotAverageGram!),
                      ),
                    ),
                  if (card.unverifiedGram > 0)
                    Text(
                      l10n.monitorUnverifiedKgNote(
                        formatKg(card.unverifiedGram),
                      ),
                    ),
                  if (card.unsoldGram > 0)
                    Text(
                      l10n.monitorUnsoldKgNote(formatKg(card.unsoldGram)),
                    )
                  else if (card.unsoldHarvestCount > 0)
                    Text(
                      l10n.monitorUnsoldCountNote(card.unsoldHarvestCount),
                    ),
                  if (card.crossPlotShiftSuspected) ...[
                    const SizedBox(height: 6),
                    Text(
                      l10n.monitorCrossPlotShiftNote,
                      key: const Key('cross_plot_shift_note'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            key: const Key('monthly_yield_chart_card'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.monitorMonthlyChartTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  if (_loadingSeries)
                    const LinearProgressIndicator()
                  else
                    for (final pt in _series)
                      _MonthlyBarRow(point: pt, l10n: l10n),
                ],
              ),
            ),
          ),
          if (card.perTenancy.length > 1) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.monitorPerTenancyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final t in card.perTenancy)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.workerName),
                        subtitle: Text(
                          t.achievement != null
                              ? '${formatKg(t.actualGram)} (${t.achievement!.achievementPercent}%)'
                              : formatKg(t.actualGram),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (widget.args.isOwner) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 58,
              child: FilledButton.icon(
                key: const Key('ask_worker_wa_button'),
                onPressed: _askWorkerViaWhatsApp,
                icon: const Icon(Icons.chat_outlined),
                label: Text(l10n.monitorAskWorkerButton),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                key: const Key('open_oversight_button'),
                onPressed: () => context.push(
                  oversightSummaryRoute,
                  extra: OversightSummaryArgs(
                    plotId: plot.id,
                    plotName: plot.name,
                  ),
                ),
                icon: const Icon(Icons.fact_check_outlined),
                label: Text(l10n.monitorOpenOversightButton),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                key: const Key('open_external_verification_button'),
                onPressed: () => context.push(
                  externalVerificationRoute,
                  extra: ExternalVerificationScreenArgs(
                    plotId: plot.id,
                    isPlotOwner: widget.args.isOwner,
                  ),
                ),
                icon: const Icon(Icons.verified_user_outlined),
                label: Text(l10n.verifyExtOpenButton),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                key: const Key('open_plot_calendar_button'),
                onPressed: () {
                  final session = ref.read(sessionControllerProvider);
                  context.push(
                    calendarRoute,
                    extra: CalendarScreenArgs(
                      plotId: plot.id,
                      plotName: plot.name,
                      isOwner: true,
                      actorAccountId: session?.accountId ?? '',
                      deviceCode: session?.deviceCode ?? '',
                    ),
                  );
                },
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text(l10n.calendarScreenTitle),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                key: const Key('open_plot_expenses_button'),
                onPressed: () async {
                  final chosen = await _pickTenancyIfMultiple(
                    context,
                    card.plotDetail.tenancies,
                  );
                  if (!context.mounted) return;
                  final session = ref.read(sessionControllerProvider);
                  context.push(
                    expensesRoute,
                    extra: ExpensesScreenArgs(
                      plotId: plot.id,
                      tenancyId: chosen?.tenancy.id,
                      plotName: plot.name,
                      plotShareOwnerBp:
                          chosen?.activeRule?.ownerShareBp ?? 5000,
                      isOwner: true,
                      actorAccountId: session?.accountId ?? '',
                      deviceCode: session?.deviceCode ?? '',
                    ),
                  );
                },
                icon: const Icon(Icons.payments_outlined),
                label: Text(l10n.expenseScreenTitle),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                key: const Key('open_plot_points_button'),
                onPressed: () async {
                  final chosen = await _pickTenancyIfMultiple(
                    context,
                    card.plotDetail.tenancies,
                  );
                  if (!context.mounted) return;
                  final session = ref.read(sessionControllerProvider);
                  context.push(
                    plotPointsRoute,
                    extra: PlotPointsArgs(
                      plotId: plot.id,
                      plotName: plot.name,
                      tenancyId: chosen?.tenancy.id,
                      isOwner: true,
                      actorAccountId: session?.accountId ?? '',
                      deviceCode: session?.deviceCode ?? '',
                    ),
                  );
                },
                icon: const Icon(Icons.location_on_outlined),
                label: Text(l10n.pointsTitle),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                key: const Key('open_inspect_report_button'),
                onPressed: () => _openInspectLatestReport(context),
                icon: const Icon(Icons.assignment_turned_in_outlined),
                label: Text(l10n.inspectScreenTitle),
              ),
            ),
            if (card.plotDetail.tenancies.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton.icon(
                  key: const Key('owner_record_sale_button'),
                  onPressed: () => _recordSaleAsOwner(context),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: Text(l10n.ownerRecordSaleButton),
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                key: const Key('open_plot_settings_button'),
                onPressed: () =>
                    context.push(plotSettingsRoute, extra: plot.id),
                icon: const Icon(Icons.tune_outlined),
                label: Text(l10n.plotSettingsOpenButton),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                key: const Key('open_plot_status_button'),
                onPressed: () {
                  final session = ref.read(sessionControllerProvider);
                  final defaultBp = card.plotDetail.tenancies.isNotEmpty
                      ? (card.plotDetail.tenancies.first.activeRule
                                ?.ownerShareBp ??
                            5000)
                      : 5000;
                  context.push(
                    plotStatusRoute,
                    extra: PlotStatusScreenArgs(
                      plotId: plot.id,
                      plotName: plot.name,
                      currentStatus: plot.status,
                      defaultOwnerShareBp: defaultBp,
                      actorAccountId: session?.accountId ?? '',
                      deviceCode: session?.deviceCode ?? '',
                    ),
                  );
                },
                icon: const Icon(Icons.settings_outlined),
                label: Text(l10n.settlementPlotStatusTitle),
              ),
            ),
            if (card.plotDetail.tenancies.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton.icon(
                  key: const Key('open_owner_points_button'),
                  onPressed: () async {
                    final chosen = await _pickTenancyIfMultiple(
                      context,
                      card.plotDetail.tenancies,
                    );
                    if (chosen == null || !context.mounted) return;
                    context.push(
                      pointsRoute,
                      extra: PointsScreenArgs(
                        tenancyId: chosen.tenancy.id,
                        monthYm: card.monthYm,
                        isOwner: true,
                      ),
                    );
                  },
                  icon: const Icon(Icons.star_outline),
                  label: Text(l10n.pointsOwnerTitle),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton.icon(
                  key: const Key('open_owner_kasbon_button'),
                  onPressed: () async {
                    final chosen = await _pickTenancyIfMultiple(
                      context,
                      card.plotDetail.tenancies,
                    );
                    if (chosen == null || !context.mounted) return;
                    context.push(
                      plotKasbonRoute,
                      extra: PlotKasbonScreenArgs(
                        tenancyId: chosen.tenancy.id,
                        isOwner: true,
                      ),
                    );
                  },
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: Text(l10n.kasbonPlotTitle),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton.icon(
                  key: const Key('open_stop_tenancy_button'),
                  onPressed: () async {
                    final chosen = await _pickTenancyIfMultiple(
                      context,
                      card.plotDetail.tenancies,
                    );
                    if (chosen == null || !context.mounted) return;
                    final session = ref.read(sessionControllerProvider);
                    context.push(
                      stopTenancyRoute,
                      extra: StopTenancyArgs(
                        plotId: plot.id,
                        tenancyId: chosen.tenancy.id,
                        plotName: plot.name,
                        workerName: chosen.tenancy.workerName,
                        isOwner: true,
                        stopRequestedAtIso: chosen.tenancy.stopRequestedAt,
                        actorAccountId: session?.accountId ?? '',
                        deviceCode: session?.deviceCode ?? '',
                      ),
                    );
                  },
                  icon: const Icon(Icons.person_off_outlined),
                  label: Text(l10n.settlementStopScreenTitle),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton.icon(
                  key: const Key('open_settlement_button'),
                  onPressed: () async {
                    final chosen = await _pickTenancyIfMultiple(
                      context,
                      card.plotDetail.tenancies,
                    );
                    if (chosen == null || !context.mounted) return;
                    final session = ref.read(sessionControllerProvider);
                    context.push(
                      settlementRoute,
                      extra: SettlementScreenArgs(
                        tenancyId: chosen.tenancy.id,
                        isOwner: true,
                        actorAccountId: session?.accountId ?? '',
                        deviceCode: session?.deviceCode ?? '',
                      ),
                    );
                  },
                  icon: const Icon(Icons.handshake_outlined),
                  label: Text(l10n.settlementScreenTitle),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.monitorEditFairYieldButton,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('edit_fair_yield_field'),
                      controller: _fairYieldKgController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.monitorEditFairYieldLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 56,
                      child: OutlinedButton(
                        key: const Key('save_fair_yield_button'),
                        onPressed: _busy ? null : _saveFairYield,
                        child: Text(l10n.monitorSaveFairYieldButton),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.monitorLowYieldReasonTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final r in LowYieldReason.values)
                        ChoiceChip(
                          key: Key('reason_chip_${r.dbValue}'),
                          label: Text(_reasonLabel(l10n, r)),
                          selected: _selectedReason == r,
                          onSelected: (_) => setState(() {
                            _selectedReason = r;
                            _reasonError = null;
                          }),
                        ),
                    ],
                  ),
                  if (_selectedReason.requiresCameraPhoto) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      key: const Key('take_reason_photo_button'),
                      onPressed: _captureReasonPhoto,
                      icon: const Icon(Icons.camera_alt),
                      label: Text(l10n.monitorTakeReasonPhotoButton),
                    ),
                  ],
                  if (_reasonError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _reasonError!,
                      key: const Key('reason_error_text'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      key: const Key('submit_reason_button'),
                      onPressed: _busy ? null : _submitReason,
                      child: Text(l10n.monitorSubmitReasonButton),
                    ),
                  ),
                  if (widget.args.isOwner) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('accept_reason_button'),
                            onPressed: _busy ? null : () => _respondReason(true),
                            child: Text(l10n.monitorAcceptReasonButton),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('reject_reason_button'),
                            onPressed:
                                _busy ? null : () => _respondReason(false),
                            child: Text(l10n.monitorRejectReasonButton),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlyBarRow extends StatelessWidget {
  final MonthlyYieldPoint point;
  final AppLocalizations l10n;

  const _MonthlyBarRow({required this.point, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final maxVal = [
      point.actualGram,
      point.fairGram ?? 0,
      1,
    ].reduce((a, b) => a > b ? a : b);
    final actualFraction = (point.actualGram / maxVal).clamp(0.0, 1.0);
    final fairFraction = ((point.fairGram ?? 0) / maxVal).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                point.monthYm,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(width: 8),
              if (point.hasFertilizingMarker)
                Chip(
                  key: Key('marker_fert_${point.monthYm}'),
                  visualDensity: VisualDensity.compact,
                  label: Text(l10n.monitorMarkerFertilizer),
                ),
              if (point.hasWorkerChangeMarker) ...[
                const SizedBox(width: 4),
                Chip(
                  key: Key('marker_worker_${point.monthYm}'),
                  visualDensity: VisualDensity.compact,
                  label: Text(l10n.monitorMarkerWorkerChange),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: actualFraction),
          if (point.fairGram != null) ...[
            const SizedBox(height: 2),
            LinearProgressIndicator(
              value: fairFraction,
              color: Theme.of(context).colorScheme.secondary,
            ),
          ],
          const SizedBox(height: 2),
          Text(
            '${formatKg(point.actualGram)}${point.fairGram != null ? ' / ${formatKg(point.fairGram!)}' : ''}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
