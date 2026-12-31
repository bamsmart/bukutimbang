import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/owner_reports/domain/net_income.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Monthly drill-down tracing every Rupiah down to individual `nota_lahan`
/// receipts and `biaya_kebun` expenses (`UC-23-T4`).
class MonthDrilldownScreen extends StatelessWidget {
  final int year;
  final MonthlyNetSummary summary;

  const MonthDrilldownScreen({
    super.key,
    required this.year,
    required this.summary,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = '${summary.month.toString().padLeft(2, '0')}/$year';

    return Scaffold(
      key: const Key('month_drilldown_screen'),
      appBar: AppBar(title: Text(l10n.ownerReportDrilldownTitle(label))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: Text(l10n.ownerReportNetLabel),
              subtitle: Text(
                '${l10n.ownerReportIncomeLabel}: ${formatRupiah(summary.incomeRupiah)} • ${l10n.ownerReportExpenseLabel}: ${formatRupiah(summary.operationalExpenseRupiah)}',
              ),
              trailing: Text(
                formatRupiah(summary.netIncomeRupiah),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (summary.receipts.isEmpty && summary.expenses.isEmpty)
            Center(child: Text(l10n.ownerReportNoEntriesMonth)),
          if (summary.receipts.isNotEmpty) ...[
            Text(
              l10n.ownerReportReceiptsSection,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final r in summary.receipts)
              Card(
                key: Key('drilldown_receipt_${r.plotReceiptId}'),
                child: ListTile(
                  title: Text('${r.plotName} • ${r.collectorName}'),
                  subtitle: Text(
                    '${formatDateForPeople(r.dateYmd)} • ${formatKg(r.nettoGram)}',
                  ),
                  trailing: Text(formatRupiah(r.ownerShareRupiah ?? 0)),
                ),
              ),
            const SizedBox(height: 16),
          ],
          if (summary.expenses.isNotEmpty) ...[
            Text(
              l10n.ownerReportExpensesSection,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final e in summary.expenses)
              Card(
                key: Key('drilldown_expense_${e.expenseId}'),
                child: ListTile(
                  title: Text('${e.category} • ${e.plotName}'),
                  subtitle: Text(e.payDateYmd),
                  trailing: Text(formatRupiah(e.ownerPortionRupiah)),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
