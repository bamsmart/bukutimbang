import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/staff/data/staff_repository.dart';
import 'package:bukutimbang/features/staff/domain/staff_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Displays per-staff receipt correction & cancellation counts (`UC-26-T4`).
class StaffCorrectionReportScreen extends ConsumerStatefulWidget {
  final String businessId;

  const StaffCorrectionReportScreen({super.key, required this.businessId});

  @override
  ConsumerState<StaffCorrectionReportScreen> createState() =>
      _StaffCorrectionReportScreenState();
}

class _StaffCorrectionReportScreenState
    extends ConsumerState<StaffCorrectionReportScreen> {
  List<StaffCorrectionStats> _rows = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await ref
        .read(staffRepositoryProvider)
        .loadCorrectionReport(widget.businessId);
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _loading = false;
    });
  }

  String _formatPercentFromBp(int bp) {
    final whole = bp ~/ 100;
    final frac = (bp % 100) ~/ 10;
    return frac == 0 ? '$whole%' : '$whole,$frac%';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('staff_correction_report_screen'),
      appBar: AppBar(title: Text(l10n.staffCorrectionReportTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _rows.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.screenPadding),
                  child: Text(
                    l10n.staffCorrectionReportEmpty,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                itemCount: _rows.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppTheme.cardGap),
                itemBuilder: (context, index) {
                  final stat = _rows[index];
                  final hasIssues = stat.totalIssues > 0;
                  return Card(
                    key: Key('staff_correction_row_${stat.staffAccountId}'),
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  stat.staffName,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: hasIssues
                                      ? AppTheme.warningBackgroundColor
                                      : AppTheme.lightGreenSurfaceColor,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _formatPercentFromBp(stat.issueRateBp),
                                  style: TextStyle(
                                    color: hasIssues
                                        ? AppTheme.warningTextColor
                                        : AppTheme.primaryColor,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 16,
                            runSpacing: 6,
                            children: [
                              Text(
                                l10n.staffCorrectionTotalLabel(
                                  stat.totalReceipts,
                                ),
                              ),
                              Text(
                                l10n.staffCorrectionCorrectedLabel(
                                  stat.correctedReceipts,
                                ),
                              ),
                              Text(
                                l10n.staffCorrectionCancelledLabel(
                                  stat.cancelledReceipts,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
