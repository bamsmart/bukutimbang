import 'dart:math' as math;

import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/export/domain/report_export_models.dart';
import 'package:bukutimbang/features/export/ui/export_format_sheet.dart';
import 'package:bukutimbang/features/owner_reports/data/owner_report_repository.dart';
import 'package:bukutimbang/features/owner_reports/domain/net_income.dart';
import 'package:bukutimbang/features/owner_reports/ui/month_drilldown_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

class OwnerNetReportArgs {
  final String ownerAccountId;
  final int year;
  final String? initialPlotId;

  const OwnerNetReportArgs({
    required this.ownerAccountId,
    required this.year,
    this.initialPlotId,
  });
}

/// Annual owner net income summary, 12-month bar chart (with negative bars
/// rendered below the zero axis), cash vs spread toggle, and plot comparison
/// sorted by net income per hectare (`UC-23-T3`, `T4`, `T5`).
class OwnerNetReportScreen extends ConsumerStatefulWidget {
  final OwnerNetReportArgs args;
  final OwnerAnnualReport? preloadedReport;
  final void Function(MonthlyNetSummary month)? onTapMonth;

  const OwnerNetReportScreen({
    super.key,
    required this.args,
    this.preloadedReport,
    this.onTapMonth,
  });

  @override
  ConsumerState<OwnerNetReportScreen> createState() =>
      _OwnerNetReportScreenState();
}

class _OwnerNetReportScreenState extends ConsumerState<OwnerNetReportScreen> {
  OwnerAnnualReport? _report;
  late int _year;
  String? _selectedPlotId;
  ExpenseDistributionMode _mode = ExpenseDistributionMode.cashDate;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _year = widget.args.year;
    _selectedPlotId = widget.args.initialPlotId;
    if (widget.preloadedReport != null) {
      _report = widget.preloadedReport;
      _mode = widget.preloadedReport!.distributionMode;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rep = await ref.read(ownerReportRepositoryProvider).loadAnnualReport(
      ownerAccountId: widget.args.ownerAccountId,
      year: _year,
      plotId: _selectedPlotId,
      distributionMode: _mode,
    );
    if (!mounted) return;
    setState(() {
      _report = rep;
      _loading = false;
    });
  }

  void _openMonth(MonthlyNetSummary m) {
    if (widget.onTapMonth != null) {
      widget.onTapMonth!(m);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MonthDrilldownScreen(
          year: _year,
          summary: m,
        ),
      ),
    );
  }

  Future<void> _shareReport(OwnerAnnualReport rep) async {
    final l10n = AppLocalizations.of(context)!;
    final now = ref.read(clockProvider).localToday();
    final todayYmd =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final doc = buildOwnerNetReportExport(
      report: rep,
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
    final scheme = Theme.of(context).colorScheme;
    final rep = _report;

    return Scaffold(
      key: const Key('owner_net_report_screen'),
      appBar: AppBar(
        title: Text(l10n.ownerReportScreenTitle),
        actions: [
          if (rep != null)
            TextButton.icon(
              key: const Key('owner_report_share_button'),
              style: TextButton.styleFrom(
                foregroundColor: scheme.onPrimary,
              ),
              onPressed: () => _shareReport(rep),
              icon: const Icon(Icons.share_outlined),
              label: Text(l10n.exportShareButton),
            ),
        ],
      ),
      body: _loading || rep == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<ExpenseDistributionMode>(
                  key: const Key('report_distribution_mode_toggle'),
                  segments: [
                    ButtonSegment(
                      value: ExpenseDistributionMode.cashDate,
                      label: Text(l10n.ownerReportCashModeLabel),
                    ),
                    ButtonSegment(
                      value: ExpenseDistributionMode.spreadTwelveMonths,
                      label: Text(l10n.ownerReportSpreadModeLabel),
                    ),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) {
                    setState(() => _mode = s.first);
                    if (widget.preloadedReport == null) {
                      _load();
                    }
                  },
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ReportRow(
                          label: l10n.ownerReportIncomeLabel,
                          value: formatRupiah(rep.totalIncomeRupiah),
                        ),
                        _ReportRow(
                          label: l10n.ownerReportExpenseLabel,
                          value: formatRupiah(rep.totalOperationalExpenseRupiah),
                        ),
                        const Divider(),
                        _ReportRow(
                          key: const Key('report_net_income_row'),
                          label: l10n.ownerReportNetLabel,
                          value: formatRupiah(rep.totalNetIncomeRupiah),
                          highlightColor: rep.totalNetIncomeRupiah < 0
                              ? scheme.error
                              : Colors.green.shade800,
                        ),
                        _ReportRow(
                          key: const Key('report_cash_in_hand_row'),
                          label: l10n.ownerReportCashInHandLabel,
                          value: formatRupiah(rep.totalCashInHandRupiah),
                        ),
                        if (rep.totalInvestmentRupiah > 0) ...[
                          const Divider(),
                          _ReportRow(
                            key: const Key('report_investment_row'),
                            label: l10n.ownerReportInvestmentLabel,
                            value: formatRupiah(rep.totalInvestmentRupiah),
                          ),
                        ],
                        if (rep.unverifiedIncomeRupiah > 0) ...[
                          const SizedBox(height: 8),
                          Text(
                            l10n.ownerReportUnverifiedNote(
                              formatRupiah(rep.unverifiedIncomeRupiah),
                            ),
                            key: const Key('report_unverified_note'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        if (rep.pricePendingCount > 0) ...[
                          const SizedBox(height: 6),
                          Text(
                            l10n.ownerReportPricePendingNote(
                              rep.pricePendingCount,
                              formatKg(rep.pricePendingGram),
                            ),
                            key: const Key('report_price_pending_note'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        if (rep.cashVsSpreadDifferenceRupiah != 0) ...[
                          const SizedBox(height: 6),
                          Text(
                            l10n.ownerReportStockDiffNote(
                              formatRupiah(
                                rep.cashVsSpreadDifferenceRupiah.abs(),
                              ),
                            ),
                            key: const Key('report_stock_diff_note'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        if (rep.totalRubberNettoGram > 0 ||
                            rep.totalOilPalmNettoGram > 0) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 12,
                            children: [
                              if (rep.totalRubberNettoGram > 0)
                                Text(
                                  '${l10n.monitorTotalRubberKgLabel}: ${formatKg(rep.totalRubberNettoGram)}',
                                  key: const Key('report_total_rubber_kg'),
                                ),
                              if (rep.totalOilPalmNettoGram > 0)
                                Text(
                                  '${l10n.monitorTotalPalmKgLabel}: ${formatKg(rep.totalOilPalmNettoGram)}',
                                  key: const Key('report_total_palm_kg'),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.ownerReportMonthlyChartTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _TwelveMonthNetChart(
                  months: rep.months,
                  onTapMonth: _openMonth,
                ),
                const SizedBox(height: 12),
                for (final m in rep.months)
                  if (m.incomeRupiah != 0 ||
                      m.operationalExpenseRupiah != 0 ||
                      m.investmentRupiah != 0)
                    Card(
                      key: Key('report_month_tile_${m.month}'),
                      child: ListTile(
                        title: Row(
                          children: [
                            Text('${_monthShort(m.month)} $_year'),
                            if (m.isUpdated) ...[
                              const SizedBox(width: 8),
                              Chip(
                                label: Text(l10n.ownerReportMonthUpdatedBadge),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          '${formatRupiah(m.incomeRupiah)} − ${formatRupiah(m.operationalExpenseRupiah)}',
                        ),
                        trailing: Text(
                          formatRupiah(m.netIncomeRupiah),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: m.netIncomeRupiah < 0
                                ? scheme.error
                                : Colors.green.shade800,
                          ),
                        ),
                        onTap: () => _openMonth(m),
                      ),
                    ),
                if (rep.plotComparisons.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    l10n.ownerReportPlotComparisonTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final p in rep.plotComparisons)
                    Card(
                      key: Key('report_plot_comp_${p.plotId}'),
                      child: ListTile(
                        title: Text(p.plotName),
                        subtitle: Text(
                          l10n.ownerReportNetPerHaLabel(
                            formatRupiah(p.netPerHectareRupiah),
                          ),
                        ),
                        trailing: Text(formatRupiah(p.netIncomeRupiah)),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

/// 12-month bar chart that draws positive net bars ABOVE a horizontal zero line
/// and negative (loss) months BELOW the zero line (`UC-23-T3`).
class _TwelveMonthNetChart extends StatelessWidget {
  final List<MonthlyNetSummary> months;
  final void Function(MonthlyNetSummary month) onTapMonth;

  const _TwelveMonthNetChart({
    required this.months,
    required this.onTapMonth,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    var maxAbs = 1;
    for (final m in months) {
      maxAbs = math.max(maxAbs, m.netIncomeRupiah.abs());
    }
    const double halfHeight = 64;

    return Card(
      key: const Key('twelve_month_net_chart'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
              for (final m in months)
                Expanded(
                  child: InkWell(
                    key: Key('chart_month_bar_${m.month}'),
                    onTap: () => onTapMonth(m),
                    child: Column(
                      children: [
                        // Upper half: positive bars above zero line
                        SizedBox(
                          height: halfHeight,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: m.netIncomeRupiah > 0
                                ? Container(
                                    key: Key('chart_pos_bar_${m.month}'),
                                    width: 14,
                                    height: math.max(
                                      4,
                                      (m.netIncomeRupiah / maxAbs) * halfHeight,
                                    ),
                                    color: Colors.green.shade700,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                        // Horizontal zero axis line
                        Container(
                          height: 1.5,
                          color: scheme.outline,
                        ),
                        // Lower half: negative bars below zero line (`UC-23-T3`)
                        SizedBox(
                          height: halfHeight,
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: m.netIncomeRupiah < 0
                                ? Container(
                                    key: Key('chart_neg_bar_${m.month}'),
                                    width: 14,
                                    height: math.max(
                                      4,
                                      (m.netIncomeRupiah.abs() / maxAbs) *
                                          halfHeight,
                                    ),
                                    color: scheme.error,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${m.month}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlightColor;

  const _ReportRow({
    super.key,
    required this.label,
    required this.value,
    this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: highlightColor,
              fontWeight: highlightColor != null ? FontWeight.bold : null,
            ),
          ),
        ],
      ),
    );
  }
}

String _monthShort(int month) {
  final clamped = month.clamp(1, 12);
  return DateFormat.MMM('id').format(DateTime.utc(2026, clamped, 1));
}
