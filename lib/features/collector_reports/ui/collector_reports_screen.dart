import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/collector_reports/data/collector_report_repository.dart';
import 'package:bukutimbang/features/collector_reports/domain/report_models.dart';
import 'package:bukutimbang/features/collector_reports/ui/collector_charts_widget.dart';
import 'package:bukutimbang/features/export/domain/report_export_models.dart';
import 'package:bukutimbang/features/export/ui/export_format_sheet.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Arguments for navigating to [CollectorReportsScreen].
class CollectorReportsArgs {
  final String businessId;
  final int initialTabIndex;

  const CollectorReportsArgs({
    required this.businessId,
    this.initialTabIndex = 0,
  });
}

/// Collector Reports screen (`UC-14-T2`, `T3`) with 3 tabs:
/// 0: Rekap (per sesi / bulan / rentang)
/// 1: Belum dibayar (urut terlama)
/// 2: Grafik (kg & harga rata-rata per bulan)
class CollectorReportsScreen extends ConsumerStatefulWidget {
  final String businessId;
  final int initialTabIndex;

  const CollectorReportsScreen({
    super.key,
    required this.businessId,
    this.initialTabIndex = 0,
  });

  @override
  ConsumerState<CollectorReportsScreen> createState() =>
      _CollectorReportsScreenState();
}

class _CollectorReportsScreenState extends ConsumerState<CollectorReportsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  ReportPeriodType _periodType = ReportPeriodType.month;
  List<CollectorSessionOption> _sessions = const [];
  String? _selectedSessionId;
  late String _selectedYearMonth;
  late String _rangeStartYmd;
  late String _rangeEndYmd;
  bool _showCancelled = false;

  CollectorRecapSummary _recap = const CollectorRecapSummary();
  List<UnpaidReceiptItem> _unpaid = const [];
  List<MonthlyChartPoint> _chartPoints = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    final now = ref.read(clockProvider).localToday();
    _selectedYearMonth =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
    _rangeStartYmd = '$_selectedYearMonth-01';
    _rangeEndYmd =
        '$_selectedYearMonth-${now.day.toString().padLeft(2, '0')}';
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final repo = ref.read(collectorReportRepositoryProvider);
    final now = ref.read(clockProvider).localToday();
    final sessions = await repo.listSessions(widget.businessId);
    final sessionId = _selectedSessionId ??
        (sessions.isNotEmpty ? sessions.first.id : null);

    final recap = await repo.loadRecap(
      businessId: widget.businessId,
      sessionId: _periodType == ReportPeriodType.session ? sessionId : null,
      yearMonth:
          _periodType == ReportPeriodType.month ? _selectedYearMonth : null,
      startYmd: _periodType == ReportPeriodType.range ? _rangeStartYmd : null,
      endYmd: _periodType == ReportPeriodType.range ? _rangeEndYmd : null,
      includeCancelled: _showCancelled,
    );
    final unpaid = await repo.listUnpaidReceipts(widget.businessId);
    final months = recentYearMonths(endUtc: now, count: 6);
    final chartPoints = await repo.loadMonthlySeries(
      businessId: widget.businessId,
      yearMonths: months,
    );

    if (!mounted) return;
    setState(() {
      _sessions = sessions;
      _selectedSessionId = sessionId;
      _recap = recap;
      _unpaid = unpaid;
      _chartPoints = chartPoints;
      _loading = false;
    });
  }

  Future<void> _openReceipt(String receiptId) async {
    await context.push(receiptReviewRoute, extra: receiptId);
    await _loadAll();
  }

  Future<void> _shareReport() async {
    final l10n = AppLocalizations.of(context)!;
    final now = ref.read(clockProvider).localToday();
    final todayYmd =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final periodLabel = switch (_periodType) {
      ReportPeriodType.session => _selectedSessionId ?? todayYmd,
      ReportPeriodType.month => _selectedYearMonth,
      ReportPeriodType.range => '$_rangeStartYmd s/d $_rangeEndYmd',
    };
    final doc = buildCollectorRecapExport(
      recap: _recap,
      periodLabel: periodLabel,
      generatedDateYmd: todayYmd,
    );
    final exported = await showReportExportSheet(context, document: doc);
    if (!mounted || exported == null) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.exportSuccessMessage)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      key: const Key('collector_reports_screen'),
      appBar: AppBar(
        title: Text(l10n.reportsScreenTitle),
        actions: [
          IconButton(
            key: const Key('open_duplicate_payments_button'),
            tooltip: AppLocalizations.of(context)!.paymentDuplicateScreenTitle,
            icon: const Icon(Icons.content_copy_outlined),
            onPressed: () async {
              await context.push(
                duplicatePaymentsRoute,
                extra: widget.businessId,
              );
              if (mounted) await _loadAll();
            },
          ),
          if (!_loading)
            TextButton.icon(
              key: const Key('collector_report_share_button'),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
              ),
              onPressed: _shareReport,
              icon: const Icon(Icons.share_outlined),
              label: Text(l10n.exportShareButton),
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).colorScheme.onPrimary,
          unselectedLabelColor: Theme.of(
            context,
          ).colorScheme.onPrimary.withValues(alpha: 0.75),
          indicatorColor: Theme.of(context).colorScheme.onPrimary,
          tabs: [
            Tab(
              key: const Key('reports_tab_summary'),
              text: l10n.reportsTabSummary,
            ),
            Tab(
              key: const Key('reports_tab_unpaid'),
              text: l10n.reportsTabUnpaid,
            ),
            Tab(
              key: const Key('reports_tab_charts'),
              text: l10n.reportsTabCharts,
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildSummaryTab(context, l10n),
                  _buildUnpaidTab(context, l10n),
                  _buildChartsTab(context),
                ],
              ),
      ),
    );
  }

  Widget _buildSummaryTab(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppTheme.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<ReportPeriodType>(
            key: const Key('reports_period_selector'),
            segments: [
              ButtonSegment(
                value: ReportPeriodType.session,
                label: Text(l10n.reportsPeriodSession),
              ),
              ButtonSegment(
                value: ReportPeriodType.month,
                label: Text(l10n.reportsPeriodMonth),
              ),
              ButtonSegment(
                value: ReportPeriodType.range,
                label: Text(l10n.reportsPeriodRange),
              ),
            ],
            selected: {_periodType},
            onSelectionChanged: (sel) {
              setState(() {
                _periodType = sel.first;
                _loading = true;
              });
              _loadAll();
            },
          ),
          if (_periodType == ReportPeriodType.session &&
              _sessions.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('reports_session_dropdown'),
              initialValue: _selectedSessionId,
              items: [
                for (final s in _sessions)
                  DropdownMenuItem(
                    value: s.id,
                    child: Text('${formatDateForPeople(s.dateYmd)} • ${s.locationName}'),
                  ),
              ],
              onChanged: (val) {
                setState(() {
                  _selectedSessionId = val;
                  _loading = true;
                });
                _loadAll();
              },
            ),
          ],
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('reports_show_cancelled_toggle'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.reportsShowCancelledToggle),
            value: _showCancelled,
            onChanged: (val) {
              setState(() {
                _showCancelled = val;
                _loading = true;
              });
              _loadAll();
            },
          ),
          const SizedBox(height: 8),
          if (_recap.isEmpty)
            Card(
              key: const Key('reports_empty_state'),
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.reportsEmptyTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.reportsEmptyDescription,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      key: const Key('reports_start_weighing_button'),
                      onPressed: () => context.push(
                        sessionsListRoute,
                        extra: widget.businessId,
                      ),
                      child: Text(l10n.reportsStartWeighingButton),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Card(
              key: const Key('reports_totals_card'),
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_recap.isUpdated) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          key: const Key('reports_updated_badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.warningBackgroundColor,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            l10n.reportsMonthUpdatedBadge,
                            style: const TextStyle(
                              color: AppTheme.warningTextColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    _SummaryRow(
                      label: l10n.reportsTotalKgLabel,
                      value: formatKg(_recap.totalNettoGram),
                      valueKey: const Key('reports_total_kg'),
                    ),
                    const SizedBox(height: 6),
                    _SummaryRow(
                      label: l10n.reportsTotalValueLabel,
                      value: formatRupiah(_recap.totalValueRupiah),
                      valueKey: const Key('reports_total_value'),
                    ),
                    const SizedBox(height: 6),
                    _SummaryRow(
                      label: l10n.reportsTotalPaidLabel,
                      value: formatRupiah(_recap.totalPaidRupiah),
                      valueKey: const Key('reports_total_paid'),
                    ),
                    const SizedBox(height: 6),
                    _SummaryRow(
                      label: l10n.reportsTotalUnpaidLabel,
                      value: formatRupiah(_recap.totalUnpaidRupiah),
                      valueKey: const Key('reports_total_unpaid'),
                    ),
                    if (_recap.averagePricePerKg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        l10n.reportsAveragePriceLabel(
                          formatRupiah(_recap.averagePricePerKg!),
                        ),
                        key: const Key('reports_avg_price'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    if (_recap.pendingPriceCount > 0) ...[
                      const SizedBox(height: 10),
                      InkWell(
                        key: const Key('reports_pending_price_callout'),
                        onTap: () => context.push(
                          pricePendingListRoute,
                          extra: widget.businessId,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.warningBackgroundColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            l10n.pricePendingSummaryCallout(
                              _recap.pendingPriceCount,
                              formatKg(_recap.pendingPriceNettoGram),
                            ),
                            style: const TextStyle(
                              color: AppTheme.warningTextColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTheme.cardGap),
            Text(
              l10n.reportsPerMemberTitle,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final member in _recap.members) ...[
              Card(
                key: Key('reports_member_${member.memberId}'),
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            member.memberName,
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            formatRupiah(member.totalValueRupiah),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${formatKg(member.totalNettoGram)} • ${l10n.reportsTotalUnpaidLabel}: ${formatRupiah(member.totalUnpaidRupiah)}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const Divider(height: 16),
                      for (final item in member.receipts)
                        InkWell(
                          key: Key('recap_receipt_${item.receiptId}'),
                          onTap: () => _openReceipt(item.receiptId),
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${item.number} (${item.sessionDateYmd})',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${formatKg(item.nettoGram)} • ${formatRupiah(item.totalValueRupiah ?? 0)}',
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (_showCancelled)
              for (final item in _recap.receipts)
                if (item.status == ReceiptStatus.cancelled)
                  Card(
                    key: Key('cancelled_receipt_${item.receiptId}'),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => _openReceipt(item.receiptId),
                      title: Text('${item.memberName} • ${item.number}'),
                      subtitle: Text(
                        '${item.sessionDateYmd} • ${formatKg(item.nettoGram)}',
                      ),
                      trailing: Text(
                        l10n.correctionStatusCancelled,
                        style: const TextStyle(
                          color: AppTheme.errorColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
          ],
        ],
      ),
    );
  }

  Widget _buildUnpaidTab(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    if (_unpaid.isEmpty) {
      return Center(
        key: const Key('reports_unpaid_empty'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.reportsUnpaidEmpty,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppTheme.screenPadding),
      itemCount: _unpaid.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Text(
            l10n.reportsUnpaidOldestHint,
            style: theme.textTheme.bodySmall,
          );
        }
        final item = _unpaid[index - 1];
        return Card(
          key: Key('unpaid_receipt_${item.receiptId}'),
          margin: EdgeInsets.zero,
          child: ListTile(
            onTap: () => _openReceipt(item.receiptId),
            title: Text(
              '${item.memberName} • ${item.number}',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              '${item.sessionDateYmd} • ${formatKg(item.nettoGram)}',
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatRupiah(item.unpaidRupiah),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppTheme.errorColor,
                  ),
                ),
                if (item.paidRupiah > 0)
                  Text(
                    '${l10n.reportsTotalPaidLabel}: ${formatRupiah(item.paidRupiah)}',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChartsTab(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppTheme.screenPadding),
      child: CollectorChartsSection(points: _chartPoints),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: theme.textTheme.bodyMedium),
        Text(
          value,
          key: valueKey,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
