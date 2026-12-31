import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/sync/sync_status_badge.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/monitoring/data/monitoring_repository.dart';
import 'package:bukutimbang/features/monitoring/domain/yield_monitoring.dart';
import 'package:bukutimbang/features/monitoring/ui/plot_detail_screen.dart';
import 'package:bukutimbang/features/owner_reports/ui/owner_net_report_screen.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/ui/plot_settings_screen.dart';
import 'package:bukutimbang/features/remittances/ui/check_remittance_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final ownerPlotsProvider = FutureProvider<List<PlotDetail>>((ref) async {
  final session = ref.watch(sessionControllerProvider);
  if (session == null) return const [];
  try {
    return await ref
        .watch(plotRepositoryProvider)
        .listOwnerPlots(session.accountId);
  } catch (_) {
    return const [];
  }
});

final ownerHomeMonitoringProvider =
    FutureProvider<OwnerHomeMonitoringSummary?>((ref) async {
  final session = ref.watch(sessionControllerProvider);
  if (session == null) return null;
  try {
    return await ref
        .watch(monitoringRepositoryProvider)
        .loadOwnerHomeSummary(ownerAccountId: session.accountId);
  } catch (_) {
    return null;
  }
});

/// Owner home screen (`ownerHomeRoute`, `UC-15-T3` + `UC-19-T3`):
/// - Displays 1 total Rupiah across all plots, SEPARATE kg totals for rubber
///   and oil palm (K4).
/// - Sorts plots lowest achievement % FIRST, with resting/not-producing below.
/// - When owner has exactly 1 plot, renders inline monitoring detail directly.
/// - Preserves `Key('owner_home_screen')`, `Key('open_profile_button')`,
///   `Key('owner_add_plot_button')`, `Key('owner_plot_<id>')`.
class OwnerPlotsScreen extends ConsumerWidget {
  final OwnerHomeMonitoringSummary? preloadedSummary;

  const OwnerPlotsScreen({super.key, this.preloadedSummary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final summary =
        preloadedSummary ?? ref.watch(ownerHomeMonitoringProvider).value;
    final fallbackPlots = ref.watch(ownerPlotsProvider).value ?? const <PlotDetail>[];

    final cards = summary?.plots ??
        fallbackPlots
            .map(
              (d) => PlotMonitoringCard(
                plotDetail: d,
                monthYm: '',
                actualGram: 0,
                unverifiedGram: 0,
                ownerShareRupiah: 0,
                unsoldGram: 0,
                unsoldHarvestCount: 0,
              ),
            )
            .toList(growable: false);

    return Scaffold(
      key: const Key('owner_home_screen'),
      appBar: AppBar(
        title: Text(l10n.plotsOwnerHomeTitle),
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
              const RemittancesToCheckCard(),
              if (summary != null && cards.isNotEmpty) ...[
                const SizedBox(height: AppTheme.cardGap),
                _OwnerTotalsHeader(summary: summary, l10n: l10n),
              ],
              const SizedBox(height: AppTheme.cardGap),
              Expanded(
                child: cards.isEmpty
                    ? Center(
                        child: Text(
                          l10n.plotsEmptyOwnerHint,
                          style: theme.textTheme.bodyLarge,
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.separated(
                        itemCount: cards.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppTheme.cardGap),
                        itemBuilder: (context, index) {
                          final card = cards[index];
                          return _PlotSummaryCard(
                            card: card,
                            showInlineDetail: cards.length == 1,
                            l10n: l10n,
                            onTap: () => context.push(
                              plotDetailRoute,
                              extra: PlotDetailArgs(card: card),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: AppTheme.cardGap),
              OutlinedButton.icon(
                key: const Key('owner_net_report_button'),
                onPressed: () {
                  final session = ref.read(sessionControllerProvider);
                  final year = ref.read(clockProvider).localToday().year;
                  context.push(
                    ownerNetReportRoute,
                    extra: OwnerNetReportArgs(
                      ownerAccountId: session?.accountId ?? '',
                      year: year,
                    ),
                  );
                },
                icon: const Icon(Icons.bar_chart_outlined),
                label: Text(l10n.ownerReportScreenTitle),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 58,
                child: FilledButton.icon(
                  key: const Key('owner_add_plot_button'),
                  onPressed: () async {
                    final result = await context.push<PlotRegistrationResult>(
                      registerPlotRoute,
                    );
                    ref.invalidate(ownerPlotsProvider);
                    ref.invalidate(ownerHomeMonitoringProvider);
                    final inviteUrl = result?.inviteUrl;
                    if (result == null || inviteUrl == null) return;
                    await shareWorkerInvite(
                      ref,
                      l10n,
                      workerName: result.tenancy.workerName,
                      plotName: result.plot.name,
                      inviteUrl: inviteUrl,
                    );
                  },
                  icon: const Icon(Icons.add),
                  label: Text(l10n.plotsAddButton),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OwnerTotalsHeader extends StatelessWidget {
  final OwnerHomeMonitoringSummary summary;
  final AppLocalizations l10n;

  const _OwnerTotalsHeader({required this.summary, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: const Key('owner_totals_header'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.monitorTotalRupiahLabel,
              style: theme.textTheme.bodySmall,
            ),
            Text(
              formatRupiah(summary.totalOwnerShareRupiah),
              key: const Key('owner_total_rupiah_text'),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                if (summary.hasRubberPlots)
                  Text(
                    '${l10n.monitorTotalRubberKgLabel}: ${formatKg(summary.totalRubberGram)}',
                    key: const Key('owner_total_rubber_kg_text'),
                    style: theme.textTheme.bodyMedium,
                  ),
                if (summary.hasOilPalmPlots)
                  Text(
                    '${l10n.monitorTotalPalmKgLabel}: ${formatKg(summary.totalOilPalmGram)}',
                    key: const Key('owner_total_palm_kg_text'),
                    style: theme.textTheme.bodyMedium,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PlotSummaryCard extends StatelessWidget {
  final PlotMonitoringCard card;
  final bool showInlineDetail;
  final AppLocalizations l10n;
  final VoidCallback onTap;

  const _PlotSummaryCard({
    required this.card,
    required this.showInlineDetail,
    required this.l10n,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detail = card.plotDetail;
    final plot = detail.plot;
    final ach = card.achievement;

    return Card(
      key: Key('owner_plot_${plot.id}'),
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      plot.name,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (card.isResting)
                    Chip(
                      avatar: const Icon(Icons.pause_circle_outline, size: 18),
                      label: Text(
                        l10n.monitorRestingUntilLabel(
                          plot.restingUntilYmd ?? '-',
                        ),
                      ),
                    )
                  else if (card.isNotProducing)
                    Chip(
                      avatar: const Icon(Icons.eco_outlined, size: 18),
                      label: Text(l10n.monitorNotProducingLabel),
                    )
                  else if (ach != null)
                    Chip(
                      avatar: Icon(
                        achievementStatusDisplay(l10n, ach.status).$1,
                        size: 18,
                      ),
                      label: Text('${ach.achievementPercent}%'),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${plot.commodity == PlotCommodity.rubber ? l10n.commodityRubber : l10n.commodityOilPalm} • ${formatM2AsHectares(plot.areaM2)}',
                style: theme.textTheme.bodyMedium,
              ),
              if (!card.isResting && !card.isNotProducing && ach != null) ...[
                const SizedBox(height: 6),
                Text(
                  achievementStatusDisplay(l10n, ach.status).$2,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (card.unsoldGram > 0)
                  Text(
                    l10n.monitorUnsoldKgNote(formatKg(card.unsoldGram)),
                    style: theme.textTheme.bodySmall,
                  )
                else if (card.unsoldHarvestCount > 0)
                  Text(
                    l10n.monitorUnsoldCountNote(card.unsoldHarvestCount),
                    style: theme.textTheme.bodySmall,
                  ),
                if (card.unverifiedGram > 0)
                  Text(
                    l10n.monitorUnverifiedKgNote(formatKg(card.unverifiedGram)),
                    style: theme.textTheme.bodySmall,
                  ),
                if (card.crossPlotShiftSuspected)
                  Text(
                    l10n.monitorCrossPlotShiftNote,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
              if (showInlineDetail && card.fairYield != null) ...[
                const Divider(height: 20),
                Text(
                  l10n.monitorActualYieldLabel(formatKg(card.actualGram)),
                  key: const Key('single_plot_inline_detail'),
                ),
                Text(
                  l10n.monitorFairYieldLabel(
                    formatKg(card.fairYield!.proratedGram),
                  ),
                ),
                Text(
                  l10n.monitorBenchmarkPerHaLabel(
                    formatKg(card.fairYield!.benchmarkPerHaGram),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              for (final td in detail.tenancies) ...[
                Text(
                  '${td.tenancy.workerName} • ${td.tenancy.status == TenancyStatus.active ? l10n.plotsStatusActive : l10n.plotsStatusWaitingWorker}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (td.activeRule?.workerAgreementMethod ==
                    AgreementMethod.paper)
                  Text(
                    l10n.plotsPaperAgreementBadge,
                    style: theme.textTheme.bodySmall,
                  ),
                if (td.tenancy.wageMode == WageMode.wage)
                  Text(
                    l10n.plotsWageBadge,
                    style: theme.textTheme.bodySmall,
                  ),
                const SizedBox(height: 2),
                Text(
                  td.activeCode != null
                      ? l10n.plotsCodeLabel(td.activeCode!.code)
                      : l10n.plotsCodePendingLabel,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
