import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/export/domain/report_export_models.dart';
import 'package:bukutimbang/features/export/domain/report_sharer.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens the format-picker modal sheet (`UC-30-T3`) allowing the user to export
/// [document] as PDF or Excel (`.xlsx`) completely offline, with progress bar
/// and cancellation for large datasets.
Future<ExportedReportFile?> showReportExportSheet(
  BuildContext context, {
  required ReportExportDocument document,
}) {
  return showModalBottomSheet<ExportedReportFile?>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (ctx) => _ReportExportSheet(document: document),
  );
}

class _ReportExportSheet extends ConsumerStatefulWidget {
  final ReportExportDocument document;

  const _ReportExportSheet({required this.document});

  @override
  ConsumerState<_ReportExportSheet> createState() => _ReportExportSheetState();
}

class _ReportExportSheetState extends ConsumerState<_ReportExportSheet> {
  bool _exporting = false;
  int _processed = 0;
  int _total = 1;
  ExportCancelToken? _cancelToken;

  Future<void> _startExport(ExportFormat format) async {
    final l10n = AppLocalizations.of(context)!;
    final token = ExportCancelToken();
    setState(() {
      _exporting = true;
      _processed = 0;
      _total = widget.document.rows.isEmpty ? 1 : widget.document.rows.length;
      _cancelToken = token;
    });

    try {
      final result = await ref
          .read(reportExportServiceProvider)
          .exportAndShare(
            document: widget.document,
            format: format,
            cancelToken: token,
            onProgress: (processed, total) {
              if (!mounted) return;
              setState(() {
                _processed = processed;
                _total = total > 0 ? total : 1;
              });
            },
          );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ExportCancelledException {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _cancelToken = null;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.exportCancelledMessage)));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _cancelToken = null;
      });
    }
  }

  void _cancel() {
    if (_exporting) {
      _cancelToken?.cancel();
    } else {
      Navigator.of(context).pop(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        key: const Key('export_format_sheet'),
        padding: const EdgeInsets.all(AppTheme.screenPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.exportFormatTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              l10n.exportFormatSubtitle,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            if (_exporting) ...[
              LinearProgressIndicator(
                key: const Key('export_progress_bar'),
                value: _total > 0 ? _processed / _total : null,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.exportProgressLabel(_processed, _total),
                key: const Key('export_progress_text'),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: AppTheme.primaryButtonMinHeight,
                child: OutlinedButton(
                  key: const Key('export_cancel_button'),
                  onPressed: _cancel,
                  child: Text(l10n.exportCancelButton),
                ),
              ),
            ] else ...[
              SizedBox(
                height: AppTheme.primaryButtonMinHeight,
                child: FilledButton.icon(
                  key: const Key('export_pdf_button'),
                  onPressed: () => _startExport(ExportFormat.pdf),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: Text(l10n.exportPdfButton),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: AppTheme.primaryButtonMinHeight,
                child: FilledButton.tonalIcon(
                  key: const Key('export_excel_button'),
                  onPressed: () => _startExport(ExportFormat.excel),
                  icon: const Icon(Icons.table_chart_outlined),
                  label: Text(l10n.exportExcelButton),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: AppTheme.primaryButtonMinHeight,
                child: TextButton(
                  key: const Key('export_close_button'),
                  onPressed: _cancel,
                  child: Text(l10n.exportCancelButton),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
