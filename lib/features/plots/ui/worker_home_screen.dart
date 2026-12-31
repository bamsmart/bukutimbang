import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/sync/sync_status_badge.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/calendar/ui/calendar_screen.dart';
import 'package:bukutimbang/features/expenses/ui/expenses_screen.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/garden/ui/record_harvest_screen.dart';
import 'package:bukutimbang/features/garden/ui/record_sale_screen.dart';
import 'package:bukutimbang/features/garden/ui/select_plot_screen.dart';
import 'package:bukutimbang/features/garden/ui/worker_history_screen.dart';
import 'package:bukutimbang/features/kasbon/ui/plot_kasbon_screen.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/ui/plot_qr_screen.dart';
import 'package:bukutimbang/features/points/ui/points_screen.dart';
import 'package:bukutimbang/features/points/ui/weekly_checkin_screen.dart';
import 'package:bukutimbang/features/remittances/ui/send_remittance_screen.dart';
import 'package:bukutimbang/features/settlement/ui/settlement_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final workerTenanciesProvider =
    FutureProvider<List<WorkerTenancyOverview>>((ref) async {
      final session = ref.watch(sessionControllerProvider);
      if (session == null) return const [];
      try {
        return await ref
            .watch(plotRepositoryProvider)
            .listWorkerTenancies(session.accountId);
      } catch (_) {
        return const [];
      }
    });

final workerDashboardExtrasProvider = FutureProvider<
  ({
    List<WorkerUpcomingTask> tasks,
    int totalWorkerShareRupiah,
    int pendingOwnerShareRupiah,
  })
>((ref) async {
  final tenancies = await ref.watch(workerTenanciesProvider.future);
  final active = tenancies
      .where((t) => t.tenancy.status == TenancyStatus.active)
      .toList();
  if (active.isEmpty) {
    return (
      tasks: const <WorkerUpcomingTask>[],
      totalWorkerShareRupiah: 0,
      pendingOwnerShareRupiah: 0,
    );
  }
  try {
    final repo = ref.watch(gardenRepositoryProvider);
    final tasks = await repo.listUpcomingTasks(
      active.map((t) => t.plot.id).toList(),
    );
    final share = await repo.getWorkerShareSummary(
      active.map((t) => t.tenancy.id).toList(),
    );
    return (
      tasks: tasks,
      totalWorkerShareRupiah: share.totalWorkerShareRupiah,
      pendingOwnerShareRupiah: share.pendingOwnerShareRupiah,
    );
  } catch (_) {
    return (
      tasks: const <WorkerUpcomingTask>[],
      totalWorkerShareRupiah: 0,
      pendingOwnerShareRupiah: 0,
    );
  }
});

/// Worker home screen (`workerHomeRoute`, `UC-15-T3` & `UC-17-T1`).
///
/// Layout order per `UC-17-T1`:
/// 1. Primary `Panen` button immediately visible at top without scrolling (>= 58 dp),
///    plus `Jual` and `Riwayat`.
/// 2. Upcoming tasks (`jadwal_kebun`) and share summary across plots.
/// 3. List of worker's plots (with QR code & waiting-agreement tap).
///
/// Preserves `Key('worker_home_screen')`, `Key('open_profile_button')`,
/// and `Key('worker_tenancy_<id>')`.
class WorkerHomeScreen extends ConsumerWidget {
  const WorkerHomeScreen({super.key});

  Future<WorkerTenancyOverview?> _pickPlotIfMultiple(
    BuildContext context,
    WidgetRef ref,
    List<WorkerTenancyOverview> active,
  ) async {
    if (active.isEmpty) return null;
    if (active.length == 1) return active.first;

    OneShotLocationReading? loc;
    try {
      loc = await ref.read(oneShotLocationProvider).readOnce();
    } catch (_) {}
    if (!context.mounted) return null;

    return Navigator.of(context).push<WorkerTenancyOverview>(
      MaterialPageRoute(
        builder: (_) => SelectPlotScreen(
          activeTenancies: active,
          currentLat: loc?.isAvailable == true ? loc!.lat : null,
          currentLng: loc?.isAvailable == true ? loc!.lng : null,
        ),
      ),
    );
  }

  Future<void> _openHarvestFlow(
    BuildContext context,
    WidgetRef ref,
    List<WorkerTenancyOverview> active,
  ) async {
    final chosen = await _pickPlotIfMultiple(context, ref, active);
    if (chosen == null || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RecordHarvestScreen(
          args: RecordHarvestArgs(tenancy: chosen),
        ),
      ),
    );
    ref.invalidate(workerDashboardExtrasProvider);
  }

  Future<void> _openSaleFlow(
    BuildContext context,
    WidgetRef ref,
    List<WorkerTenancyOverview> active,
  ) async {
    final chosen = await _pickPlotIfMultiple(context, ref, active);
    if (chosen == null || !context.mounted) return;
    var unsold = const <HarvestRemainingSummary>[];
    try {
      unsold = await ref
          .read(gardenRepositoryProvider)
          .listHarvestsWithRemaining(
            tenancyIds: active.map((t) => t.tenancy.id).toList(),
          );
    } catch (_) {}
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RecordSaleScreen(
          args: RecordSaleArgs(
            primaryTenancy: chosen,
            allActiveTenancies: active,
            unsoldHarvests:
                unsold.where((h) => h.hasUnsoldBalance).toList(growable: false),
          ),
        ),
      ),
    );
    ref.invalidate(workerDashboardExtrasProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final listAsync = ref.watch(workerTenanciesProvider);
    final tenancies = listAsync.value ?? const <WorkerTenancyOverview>[];
    final activeTenancies = tenancies
        .where((t) => t.tenancy.status == TenancyStatus.active)
        .toList(growable: false);
    final extras = ref.watch(workerDashboardExtrasProvider).value;

    return Scaffold(
      key: const Key('worker_home_screen'),
      appBar: AppBar(
        title: Text(l10n.plotsWorkerHomeTitle),
        actions: [
          IconButton(
            key: const Key('open_notifications_button'),
            tooltip: l10n.notifScreenTitle,
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push(notificationsRoute),
          ),
          IconButton(
            key: const Key('open_profile_button'),
            tooltip: l10n.profileTitle,
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.push(profileRoute),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SyncStatusBadge(),
              const SizedBox(height: AppTheme.cardGap),

              // Primary `Panen` button immediately visible without scrolling (`UC-17-T1`).
              if (activeTenancies.isNotEmpty) ...[
                FilledButton.icon(
                  key: const Key('worker_harvest_button'),
                  onPressed: () =>
                      _openHarvestFlow(context, ref, activeTenancies),
                  icon: const Icon(Icons.agriculture_outlined),
                  label: Text(l10n.gardenHarvestButton),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('worker_sell_button'),
                        onPressed: () =>
                            _openSaleFlow(context, ref, activeTenancies),
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: Text(l10n.gardenSellButton),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('worker_history_button'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                WorkerHistoryScreen(tenancies: tenancies),
                          ),
                        ),
                        icon: const Icon(Icons.history),
                        label: Text(l10n.gardenHistoryButton),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('worker_weekly_checkin_button'),
                        onPressed: () => context.push(
                          weeklyCheckinRoute,
                          extra: const WeeklyCheckinScreenArgs(),
                        ),
                        icon: const Icon(Icons.event_available_outlined),
                        label: Text(l10n.pointsWeeklyCheckinTitle),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('worker_points_button'),
                        onPressed: () async {
                          final chosen = await _pickPlotIfMultiple(
                            context,
                            ref,
                            activeTenancies,
                          );
                          if (chosen == null || !context.mounted) return;
                          final now = ref.read(clockProvider).localToday();
                          final ym =
                              '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
                          context.push(
                            pointsRoute,
                            extra: PointsScreenArgs(
                              tenancyId: chosen.tenancy.id,
                              monthYm: ym,
                              isOwner: false,
                            ),
                          );
                        },
                        icon: const Icon(Icons.star_outline),
                        label: Text(l10n.pointsWorkerTitle),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('worker_calendar_button'),
                        onPressed: () async {
                          final chosen = await _pickPlotIfMultiple(
                            context,
                            ref,
                            activeTenancies,
                          );
                          if (chosen == null || !context.mounted) return;
                          final session = ref.read(sessionControllerProvider);
                          context.push(
                            calendarRoute,
                            extra: CalendarScreenArgs(
                              plotId: chosen.plot.id,
                              plotName: chosen.plot.name,
                              isOwner: false,
                              actorAccountId: session?.accountId ?? '',
                              deviceCode: session?.deviceCode ?? '',
                            ),
                          );
                        },
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(l10n.calendarScreenTitle),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('worker_expenses_button'),
                        onPressed: () async {
                          final chosen = await _pickPlotIfMultiple(
                            context,
                            ref,
                            activeTenancies,
                          );
                          if (chosen == null || !context.mounted) return;
                          final session = ref.read(sessionControllerProvider);
                          context.push(
                            expensesRoute,
                            extra: ExpensesScreenArgs(
                              plotId: chosen.plot.id,
                              tenancyId: chosen.tenancy.id,
                              plotName: chosen.plot.name,
                              plotShareOwnerBp:
                                  chosen.activeRule?.ownerShareBp ?? 5000,
                              isOwner: false,
                              actorAccountId: session?.accountId ?? '',
                              deviceCode: session?.deviceCode ?? '',
                            ),
                          );
                        },
                        icon: const Icon(Icons.payments_outlined),
                        label: Text(l10n.expenseScreenTitle),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('worker_remittance_button'),
                        onPressed: () async {
                          final chosen = await _pickPlotIfMultiple(
                            context,
                            ref,
                            activeTenancies,
                          );
                          if (chosen == null || !context.mounted) return;
                          try {
                            final db = ref.read(databaseProvider);
                            final row = await db.getOptional(
                              '''
                              SELECT id, bagian_pemilik, bagian_penggarap
                              FROM nota_lahan
                              WHERE garapan_id = ?
                                AND dibatalkan_pada IS NULL
                                AND ditolak_penggarap_pada IS NULL
                                AND ganda_dari_id IS NULL
                                AND COALESCE(bagian_pemilik, 0) > 0
                              ORDER BY tanggal DESC, dibuat_pada DESC
                              LIMIT 1
                              ''',
                              [chosen.tenancy.id],
                            );
                            if (!context.mounted) return;
                            if (row == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(l10n.workerNoPendingRemittance),
                                ),
                              );
                              return;
                            }
                            context.push(
                              sendRemittanceRoute,
                              extra: SendRemittanceArgs(
                                plotId: chosen.plot.id,
                                tenancyId: chosen.tenancy.id,
                                plotReceiptId: row['id'] as String,
                                remainingOwnerShareRupiah:
                                    (row['bagian_pemilik'] as int?) ?? 0,
                                workerShareRupiah:
                                    row['bagian_penggarap'] as int?,
                              ),
                            );
                          } catch (_) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(l10n.workerNoPendingRemittance),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.send_outlined),
                        label: Text(l10n.remitScreenTitle),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('worker_settlement_button'),
                        onPressed: () async {
                          final chosen = await _pickPlotIfMultiple(
                            context,
                            ref,
                            tenancies,
                          );
                          if (chosen == null || !context.mounted) return;
                          final session = ref.read(sessionControllerProvider);
                          context.push(
                            settlementRoute,
                            extra: SettlementScreenArgs(
                              tenancyId: chosen.tenancy.id,
                              isOwner: false,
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
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('worker_kasbon_button'),
                  onPressed: () async {
                    final chosen = await _pickPlotIfMultiple(
                      context,
                      ref,
                      activeTenancies,
                    );
                    if (chosen == null || !context.mounted) return;
                    context.push(
                      plotKasbonRoute,
                      extra: PlotKasbonScreenArgs(
                        tenancyId: chosen.tenancy.id,
                        isOwner: false,
                      ),
                    );
                  },
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: Text(l10n.kasbonTitle),
                ),
                const SizedBox(height: AppTheme.cardGap),
              ],

              Expanded(
                child: tenancies.isEmpty
                    ? Center(
                        child: Text(
                          l10n.plotsEmptyWorkerHint,
                          style: theme.textTheme.bodyLarge,
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView(
                        children: [
                          if (extras != null && extras.tasks.isNotEmpty) ...[
                            Text(
                              l10n.gardenNextTasksTitle,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            for (final task in extras.tasks)
                              Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  leading: const Icon(Icons.event_note_outlined),
                                  title: Text(task.taskName),
                                  subtitle: Text(
                                    '${task.plotName} • ${task.nextDateYmd}',
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                          ],
                          if (extras != null &&
                              (extras.totalWorkerShareRupiah > 0 ||
                                  extras.pendingOwnerShareRupiah > 0)) ...[
                            Card(
                              key: const Key('worker_share_summary_card'),
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.gardenShareSummaryTitle,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      formatRupiah(
                                        extras.totalWorkerShareRupiah,
                                      ),
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.primaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          for (final item in tenancies) ...[
                            Card(
                              key: Key('worker_tenancy_${item.tenancy.id}'),
                              margin: const EdgeInsets.only(
                                bottom: AppTheme.cardGap,
                              ),
                              child: ListTile(
                                onTap: item.tenancy.status ==
                                        TenancyStatus.waiting
                                    ? () async {
                                        await context.push(
                                          workerAgreementRoute,
                                          extra: item.tenancy.id,
                                        );
                                        ref.invalidate(workerTenanciesProvider);
                                      }
                                    : null,
                                title: Text(
                                  item.plot.name,
                                  style: theme.textTheme.titleMedium,
                                ),
                                subtitle: Text(
                                  '${formatM2AsHectares(item.plot.areaM2)} • ${item.activeCode != null ? l10n.plotsCodeLabel(item.activeCode!.code) : l10n.plotsStatusWaitingWorker}',
                                ),
                                trailing: item.activeCode != null
                                    ? IconButton(
                                        key: Key(
                                          'worker_tenancy_qr_${item.tenancy.id}',
                                        ),
                                        tooltip: l10n.plotQrScreenTitle,
                                        icon: const Icon(Icons.qr_code_2),
                                        onPressed: () => context.push(
                                          plotQrRoute,
                                          extra: PlotQrScreenArgs(
                                            plotName: item.plot.name,
                                            plotCode: item.activeCode!.code,
                                          ),
                                        ),
                                      )
                                    : null,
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
