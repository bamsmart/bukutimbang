import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_cards.dart';
import 'package:bukutimbang/app/widgets/app_motion.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/sync/sync_status_badge.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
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
import 'package:bukutimbang/features/points/data/points_repository.dart';
import 'package:bukutimbang/features/points/domain/points_calculator.dart';
import 'package:bukutimbang/features/points/ui/points_screen.dart';
import 'package:bukutimbang/features/points/ui/weekly_checkin_screen.dart';
import 'package:bukutimbang/features/remittances/data/owed_remittance_query.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:bukutimbang/features/remittances/ui/send_remittance_screen.dart';
import 'package:bukutimbang/features/settlement/ui/settlement_screen.dart';
import 'package:bukutimbang/features/plot_points/ui/plot_points_screen.dart';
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
    List<OwedRemittance> owed,
    int pendingWeeklyCount,
    bool isIncomplete,
  })
>((ref) async {
  final tenancies = await ref.watch(workerTenanciesProvider.future);
  final active = tenancies
      .where((t) => t.tenancy.status == TenancyStatus.active)
      .toList();
  final activeIds = active.map((t) => t.tenancy.id).toList();
  final session = ref.watch(sessionControllerProvider);

  // One unreadable section must not blank the others, but the screen has to
  // say so instead of claiming that nothing is left to do.
  var isIncomplete = false;
  Future<T> loadOr<T>(Future<T> Function() load, T fallback) async {
    try {
      return await load();
    } catch (_) {
      isIncomplete = true;
      return fallback;
    }
  }

  final tasks = active.isEmpty
      ? const <WorkerUpcomingTask>[]
      : await loadOr(
          () => ref
              .read(gardenRepositoryProvider)
              .listUpcomingTasks(active.map((t) => t.plot.id).toList()),
          const <WorkerUpcomingTask>[],
        );
  final share = active.isEmpty
      ? 0
      : await loadOr(
          () async => (await ref
                  .read(gardenRepositoryProvider)
                  .getWorkerShareSummary(activeIds))
              .totalWorkerShareRupiah,
          0,
        );
  // Includes stopped tenancies: money owed does not disappear when work ends.
  final owed = tenancies.isEmpty
      ? const <OwedRemittance>[]
      : await loadOr(
          () => ref.read(owedRemittanceLoaderProvider)(
            tenancies.map((t) => t.tenancy.id).toList(),
          ),
          const <OwedRemittance>[],
        );
  final weekly = active.isEmpty || session == null
      ? 0
      : await loadOr(() async {
          final now = ref.read(clockProvider).localToday();
          final items = await ref
              .read(pointsRepositoryProvider)
              .listPendingWeeklyCheckins(
                workerAccountId: session.accountId,
                weekMondayYmd: mondayOfWeekYmd(
                  now.subtract(const Duration(days: 7)),
                ),
              );
          return items.length;
        }, 0);
  return (
    tasks: tasks,
    totalWorkerShareRupiah: share,
    owed: owed,
    pendingWeeklyCount: weekly,
    isIncomplete: isIncomplete,
  );
});

enum _WorkerTab { home, money, plots }

/// Worker home screen (`workerHomeRoute`, `UC-15-T3` & `UC-17-T1`), laid out
/// after `docs/desain` screen 10 so a first-time user sees two things to do:
/// "Saya baru panen" and "Saya sudah jual".
///
/// Everything else lives in the "Yang harus dikerjakan" list or behind the
/// `Uang`, `Kebun`, and `Riwayat` items in the bottom bar.
class WorkerHomeScreen extends ConsumerStatefulWidget {
  const WorkerHomeScreen({super.key});

  @override
  ConsumerState<WorkerHomeScreen> createState() => _WorkerHomeScreenState();
}

class _WorkerHomeScreenState extends ConsumerState<WorkerHomeScreen> {
  _WorkerTab _tab = _WorkerTab.home;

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

  Future<void> _openRemittance(OwedRemittance owed) async {
    await context.push(
      sendRemittanceRoute,
      extra: SendRemittanceArgs(
        plotId: owed.plotId,
        tenancyId: owed.tenancyId,
        plotReceiptId: owed.plotReceiptId,
        remainingOwnerShareRupiah: owed.remainingRupiah,
        workerShareRupiah: owed.workerShareRupiah,
        saleDateYmd: owed.saleDateYmd,
        collectorPaidOn: owed.moneyReceivedOn,
      ),
    );
    ref.invalidate(workerDashboardExtrasProvider);
  }

  Future<void> _openAgreement(WorkerTenancyOverview item) async {
    await context.push(workerAgreementRoute, extra: item.tenancy.id);
    ref.invalidate(workerTenanciesProvider);
  }

  Future<void> _openWeeklyCheckin() async {
    await context.push(
      weeklyCheckinRoute,
      extra: const WeeklyCheckinScreenArgs(),
    );
    ref.invalidate(workerDashboardExtrasProvider);
  }

  /// One calendar for every plot, so no plot has to be picked first.
  Future<void> _openCalendar({String? plotId, String? plotName}) async {
    final session = ref.read(sessionControllerProvider);
    await context.push(
      calendarRoute,
      extra: CalendarScreenArgs(
        plotId: plotId,
        plotName: plotName,
        isOwner: false,
        actorAccountId: session?.accountId ?? '',
        deviceCode: session?.deviceCode ?? '',
      ),
    );
    ref.invalidate(workerDashboardExtrasProvider);
  }

  Future<void> _openPoints(List<WorkerTenancyOverview> active) async {
    final chosen = await _pickPlotIfMultiple(context, ref, active);
    if (chosen == null || !mounted) return;
    final now = ref.read(clockProvider).localToday();
    context.push(
      pointsRoute,
      extra: PointsScreenArgs(
        tenancyId: chosen.tenancy.id,
        monthYm:
            '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}',
        isOwner: false,
      ),
    );
  }

  Future<void> _openExpenses(List<WorkerTenancyOverview> active) async {
    final chosen = await _pickPlotIfMultiple(context, ref, active);
    if (chosen == null || !mounted) return;
    final session = ref.read(sessionControllerProvider);
    context.push(
      expensesRoute,
      extra: ExpensesScreenArgs(
        plotId: chosen.plot.id,
        tenancyId: chosen.tenancy.id,
        plotName: chosen.plot.name,
        plotShareOwnerBp: chosen.activeRule?.ownerShareBp ?? 5000,
        isOwner: false,
        actorAccountId: session?.accountId ?? '',
        deviceCode: session?.deviceCode ?? '',
      ),
    );
  }

  Future<void> _openPlotPoints(List<WorkerTenancyOverview> active) async {
    final chosen = await _pickPlotIfMultiple(context, ref, active);
    if (chosen == null || !mounted) return;
    final session = ref.read(sessionControllerProvider);
    context.push(
      plotPointsRoute,
      extra: PlotPointsArgs(
        plotId: chosen.plot.id,
        plotName: chosen.plot.name,
        tenancyId: chosen.tenancy.id,
        isOwner: false,
        actorAccountId: session?.accountId ?? '',
        deviceCode: session?.deviceCode ?? '',
      ),
    );
  }

  Future<void> _openKasbon(List<WorkerTenancyOverview> active) async {
    final chosen = await _pickPlotIfMultiple(context, ref, active);
    if (chosen == null || !mounted) return;
    context.push(
      plotKasbonRoute,
      extra: PlotKasbonScreenArgs(
        tenancyId: chosen.tenancy.id,
        isOwner: false,
      ),
    );
  }

  Future<void> _openSettlement(List<WorkerTenancyOverview> tenancies) async {
    final chosen = await _pickPlotIfMultiple(context, ref, tenancies);
    if (chosen == null || !mounted) return;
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
  }

  Future<void> _openHistory(List<WorkerTenancyOverview> tenancies) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkerHistoryScreen(tenancies: tenancies),
      ),
    );
    ref.invalidate(workerDashboardExtrasProvider);
  }

  DateTime get _today => ref.read(clockProvider).nowUtc().toLocal();

  /// "Kebun Hulu, terlambat 3 hari", "..., hari ini", "..., besok", or a date.
  String _dueText(AppLocalizations l10n, String plot, String dateYmd) {
    final days = calendarDaysUntil(dateYmd, _today);
    if (days == null) return plot;
    if (days < 0) return l10n.workerLateDays(plot, -days);
    if (days == 0) return l10n.workerDueToday(plot);
    if (days == 1) return l10n.workerDueTomorrow(plot);
    return l10n.workerDueOn(plot, formatDateForPeople(dateYmd));
  }

  /// Text for an empty list. Null while loading, so nothing is claimed early.
  String? _emptyText(AppLocalizations l10n, bool? isIncomplete, String allDone) {
    if (isIncomplete == null) return null;
    return isIncomplete ? l10n.workerListUnreadable : allDone;
  }

  Widget _owedRow(AppLocalizations l10n, OwedRemittance owed) {
    final deadline = evaluateRemittanceDeadline(
      hasValue: true,
      remainingOwnerShareRupiah: owed.remainingRupiah,
      saleDateYmd: owed.saleDateYmd,
      todayUtc: _today,
      maxRemitDays: owed.remitLimitDays,
      moneyReceivedByWorkerYmd: owed.moneyReceivedOn,
    );
    return _ActionRow(
      key: Key('worker_owed_${owed.plotReceiptId}'),
      icon: Icons.payments_outlined,
      tone: deadline.isLate ? _RowTone.late : _RowTone.attention,
      title: l10n.workerTodoSend(
        formatRupiah(owed.remainingRupiah),
        owed.ownerName ?? l10n.workerOwnerOfPlot(owed.plotName),
      ),
      subtitle: deadline.isLate
          ? l10n.workerLateDays(owed.plotName, deadline.daysLate)
          : l10n.workerSaleOn(
              owed.plotName,
              formatDateForPeople(owed.saleDateYmd),
            ),
      onTap: () => _openRemittance(owed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tenancies =
        ref.watch(workerTenanciesProvider).value ??
        const <WorkerTenancyOverview>[];
    final active = tenancies
        .where((t) => t.tenancy.status == TenancyStatus.active)
        .toList(growable: false);
    final name = ref.watch(sessionControllerProvider)?.name.trim() ?? '';

    return Scaffold(
      key: const Key('worker_home_screen'),
      appBar: AppBar(
        title: Text(switch (_tab) {
          _WorkerTab.home => name.isEmpty
              ? l10n.workerGreetingNoName
              : l10n.workerGreeting(name),
          _WorkerTab.money => l10n.workerNavMoney,
          _WorkerTab.plots => l10n.workerNavPlots,
        }),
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
        child: ListView(
          key: PageStorageKey(_tab),
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          children: switch (_tab) {
            _WorkerTab.home => _homeSections(l10n, tenancies, active),
            _WorkerTab.money => _moneySections(l10n, tenancies, active),
            _WorkerTab.plots => _plotSections(l10n, tenancies, active),
          },
        ),
      ),
      bottomNavigationBar: tenancies.isEmpty
          ? null
          : NavigationBar(
              key: const Key('worker_nav_bar'),
              selectedIndex: _tab.index,
              backgroundColor: AppTheme.surfaceColor,
              indicatorColor: AppTheme.lightGreenSurfaceColor,
              onDestinationSelected: (i) {
                if (i == _WorkerTab.values.length) {
                  _openHistory(tenancies);
                  return;
                }
                setState(() => _tab = _WorkerTab.values[i]);
              },
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(
                    Icons.home_outlined,
                    color: AppTheme.primaryColor,
                  ),
                  label: l10n.navHome,
                ),
                NavigationDestination(
                  key: const Key('worker_nav_money'),
                  icon: const Icon(Icons.payments_outlined),
                  selectedIcon: const Icon(
                    Icons.payments_outlined,
                    color: AppTheme.primaryColor,
                  ),
                  label: l10n.workerNavMoney,
                ),
                NavigationDestination(
                  key: const Key('worker_nav_plots'),
                  icon: const Icon(Icons.park_outlined),
                  selectedIcon: const Icon(
                    Icons.park_outlined,
                    color: AppTheme.primaryColor,
                  ),
                  label: l10n.workerNavPlots,
                ),
                NavigationDestination(
                  key: const Key('worker_history_button'),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: l10n.gardenHistoryButton,
                ),
              ],
            ),
    );
  }

  List<Widget> _homeSections(
    AppLocalizations l10n,
    List<WorkerTenancyOverview> tenancies,
    List<WorkerTenancyOverview> active,
  ) {
    final theme = Theme.of(context);
    if (tenancies.isEmpty) {
      return [
        const SyncStatusBadge(),
        const SizedBox(height: 48),
        Text(
          l10n.plotsEmptyWorkerHint,
          style: theme.textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
      ];
    }

    final extras = ref.watch(workerDashboardExtrasProvider).value;
    final sync = ref.watch(syncIndicatorProvider);
    final needsAttention = sync.rejectedCount > 0 || sync.isServerDegraded;
    final todo = <Widget>[
      for (final t in tenancies)
        if (t.tenancy.status == TenancyStatus.waiting || t.hasShareRuleToAnswer)
          _ActionRow(
            key: Key('worker_todo_agreement_${t.tenancy.id}'),
            icon: Icons.handshake_outlined,
            tone: _RowTone.attention,
            title: l10n.workerTodoAgreement(t.plot.name),
            subtitle: l10n.workerTodoAgreementHint,
            onTap: () => _openAgreement(t),
          ),
      if (extras != null) ...[
        for (final owed in extras.owed) _owedRow(l10n, owed),
        if (extras.pendingWeeklyCount > 0)
          _ActionRow(
            key: const Key('worker_todo_weekly'),
            icon: Icons.event_available_outlined,
            title: l10n.workerTodoWeekly,
            onTap: _openWeeklyCheckin,
          ),
        for (final task in extras.tasks)
          _ActionRow(
            key: Key('worker_todo_task_${task.id}'),
            icon: Icons.eco_outlined,
            tone: (calendarDaysUntil(task.nextDateYmd, _today) ?? 0) < 0
                ? _RowTone.late
                : _RowTone.normal,
            title: task.taskName,
            subtitle: _dueText(l10n, task.plotName, task.nextDateYmd),
            onTap: () => _openCalendar(
              plotId: task.plotId,
              plotName: task.plotName,
            ),
          ),
      ],
    ];

    return [
      if (needsAttention) ...[
        const SyncStatusBadge(),
        const SizedBox(height: AppTheme.cardGap),
      ],
      if (active.isNotEmpty) ...[
        _BigActionCard(
          key: const Key('worker_harvest_button'),
          title: l10n.workerHarvestCardTitle,
          hint: l10n.workerHarvestCardHint,
          icon: Icons.photo_camera_outlined,
          background: AppTheme.highlightAccentColor,
          foreground: AppTheme.textColor,
          hintColor: AppTheme.textColor,
          onTap: () => _openHarvestFlow(context, ref, active),
        ),
        const SizedBox(height: AppTheme.cardGap),
        _BigActionCard(
          key: const Key('worker_sell_button'),
          title: l10n.workerSaleCardTitle,
          hint: l10n.workerSaleCardHint,
          icon: Icons.receipt_long_outlined,
          background: AppTheme.darkGreenColor,
          foreground: AppTheme.onPrimaryColor,
          hintColor: AppTheme.onDarkGreenMutedColor,
          onTap: () => _openSaleFlow(context, ref, active),
        ),
        const SizedBox(height: AppTheme.cardGap),
      ],
      _RowsCard(
        title: l10n.workerTodoTitle,
        emptyText: _emptyText(l10n, extras?.isIncomplete, l10n.workerTodoEmpty),
        rows: todo,
      ),
      if (!needsAttention) ...[
        const SizedBox(height: AppTheme.cardGap),
        const SyncStatusBadge(),
      ],
    ];
  }

  List<Widget> _moneySections(
    AppLocalizations l10n,
    List<WorkerTenancyOverview> tenancies,
    List<WorkerTenancyOverview> active,
  ) {
    final extras = ref.watch(workerDashboardExtrasProvider).value;
    return [
      if (extras != null && extras.totalWorkerShareRupiah > 0) ...[
        AppDarkHeroCard(
          key: const Key('worker_share_summary_card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.workerMoneyShareTitle,
                style: const TextStyle(
                  color: AppTheme.onDarkGreenMutedColor,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatRupiah(extras.totalWorkerShareRupiah),
                  style: const TextStyle(
                    color: AppTheme.highlightAccentColor,
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.cardGap),
      ],
      _RowsCard(
        key: const Key('worker_owed_card'),
        title: l10n.workerMoneyOwedTitle,
        emptyText: _emptyText(
          l10n,
          extras?.isIncomplete,
          l10n.workerMoneyOwedEmpty,
        ),
        rows: [
          if (extras != null)
            for (final owed in extras.owed) _owedRow(l10n, owed),
        ],
      ),
      const SizedBox(height: AppTheme.cardGap),
      _RowsCard(
        title: l10n.workerMoneyMoreTitle,
        rows: [
          if (active.isNotEmpty) ...[
            _ActionRow(
              key: const Key('worker_kasbon_button'),
              icon: Icons.account_balance_wallet_outlined,
              title: l10n.kasbonTitle,
              onTap: () => _openKasbon(active),
            ),
            _ActionRow(
              key: const Key('worker_expenses_button'),
              icon: Icons.shopping_bag_outlined,
              title: l10n.expenseScreenTitle,
              onTap: () => _openExpenses(active),
            ),
          ],
          _ActionRow(
            key: const Key('worker_settlement_button'),
            icon: Icons.handshake_outlined,
            title: l10n.settlementScreenTitle,
            onTap: () => _openSettlement(tenancies),
          ),
        ],
      ),
    ];
  }

  List<Widget> _plotSections(
    AppLocalizations l10n,
    List<WorkerTenancyOverview> tenancies,
    List<WorkerTenancyOverview> active,
  ) {
    final theme = Theme.of(context);
    return [
      for (final item in tenancies) ...[
        Card(
          key: Key('worker_tenancy_${item.tenancy.id}'),
          margin: EdgeInsets.zero,
          child: ListTile(
            onTap: item.tenancy.status == TenancyStatus.waiting ||
                    item.hasShareRuleToAnswer
                ? () => _openAgreement(item)
                : null,
            title: Text(item.plot.name, style: theme.textTheme.titleMedium),
            subtitle: Text(
              [
                formatM2AsHectares(item.plot.areaM2),
                if (item.activeCode != null)
                  l10n.plotsCodeLabel(item.activeCode!.code)
                else if (item.tenancy.status == TenancyStatus.waiting)
                  l10n.plotsStatusWaitingWorker,
              ].join(' • '),
            ),
            trailing: item.activeCode != null
                ? IconButton(
                    key: Key('worker_tenancy_qr_${item.tenancy.id}'),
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
        const SizedBox(height: AppTheme.cardGap),
      ],
      if (active.isNotEmpty)
        _RowsCard(
          title: l10n.workerPlotsMoreTitle,
          rows: [
            _ActionRow(
              key: const Key('worker_calendar_button'),
              icon: Icons.calendar_month_outlined,
              title: l10n.calendarScreenTitle,
              onTap: _openCalendar,
            ),
            _ActionRow(
              key: const Key('worker_plot_points_button'),
              icon: Icons.location_on_outlined,
              title: l10n.pointsTitle,
              onTap: () => _openPlotPoints(active),
            ),
            _ActionRow(
              key: const Key('worker_weekly_checkin_button'),
              icon: Icons.event_available_outlined,
              title: l10n.pointsWeeklyCheckinTitle,
              onTap: _openWeeklyCheckin,
            ),
            _ActionRow(
              key: const Key('worker_points_button'),
              icon: Icons.star_outline,
              title: l10n.pointsWorkerTitle,
              onTap: () => _openPoints(active),
            ),
          ],
        ),
    ];
  }
}

/// One of the two main jobs on the worker home screen.
class _BigActionCard extends StatelessWidget {
  const _BigActionCard({
    super.key,
    required this.title,
    required this.hint,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.hintColor,
    required this.onTap,
  });

  final String title;
  final String hint;
  final IconData icon;
  final Color background;
  final Color foreground;
  final Color hintColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.numberCardRadius);
    return AppPressable(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 104),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: background, borderRadius: radius),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 24,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(hint, style: TextStyle(color: hintColor, fontSize: 16)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(icon, color: foreground, size: 36),
          ],
        ),
      ),
    );
  }
}

enum _RowTone { normal, attention, late }

/// Tappable list row: icon, what to do, and by when.
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tone = _RowTone.normal,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final _RowTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      _RowTone.normal => (
        AppTheme.lightGreenSurfaceColor,
        AppTheme.primaryColor,
      ),
      _RowTone.attention => (
        AppTheme.warningBackgroundColor,
        AppTheme.warningTextColor,
      ),
      _RowTone.late => (AppTheme.errorBackgroundColor, AppTheme.errorColor),
    };
    return ListTile(
      minTileHeight: 60,
      leading: AppTintedIcon(
        icon: icon,
        backgroundColor: background,
        iconColor: foreground,
      ),
      title: Text(
        title,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(
                color: tone == _RowTone.late
                    ? AppTheme.errorColor
                    : AppTheme.secondaryTextColor,
              ),
            ),
      trailing: const Icon(
        Icons.chevron_right,
        color: AppTheme.secondaryTextColor,
      ),
      onTap: onTap,
    );
  }
}

/// White card with a heading and [_ActionRow]s, or [emptyText] without rows.
class _RowsCard extends StatelessWidget {
  const _RowsCard({
    super.key,
    required this.title,
    required this.rows,
    this.emptyText,
  });

  final String title;
  final List<Widget> rows;
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppSurfaceCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          if (rows.isEmpty && emptyText != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: Text(emptyText!, style: theme.textTheme.bodyMedium),
            ),
          ...rows,
        ],
      ),
    );
  }
}
