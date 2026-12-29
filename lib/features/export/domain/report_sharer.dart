import 'dart:io';

import 'package:bukutimbang/features/export/domain/excel_report_exporter.dart';
import 'package:bukutimbang/features/export/domain/pdf_report_exporter.dart';
import 'package:bukutimbang/features/export/domain/report_export_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Result of generating an export file on-device (offline-safe).
class ExportedReportFile {
  final File file;
  final ExportFormat format;
  final String mimeType;
  final int byteLength;

  const ExportedReportFile({
    required this.file,
    required this.format,
    required this.mimeType,
    required this.byteLength,
  });
}

/// Platform abstraction for opening the OS share sheet with a local file.
abstract class ReportSharer {
  Future<void> shareFile({
    required File file,
    required String mimeType,
    required String subject,
  });
}

/// Default Android/platform sharer using a MethodChannel so no third-party
/// share package is required, gracefully succeeding after saving on-device if
/// no platform handler is registered (e.g. headless/desktop runs).
class PlatformReportSharer implements ReportSharer {
  static const MethodChannel _channel = MethodChannel(
    'com.yubana.bukutimbang/report_share',
  );

  const PlatformReportSharer();

  @override
  Future<void> shareFile({
    required File file,
    required String mimeType,
    required String subject,
  }) async {
    try {
      await _channel.invokeMethod<void>('shareFile', <String, dynamic>{
        'path': file.path,
        'mimeType': mimeType,
        'subject': subject,
      });
    } on MissingPluginException {
      // File is already written locally on-device; gracefully no-op in tests
      // or platforms without a native share handler.
    }
  }
}

/// Orchestrates offline file generation (PDF or Excel) and invokes [ReportSharer].
class ReportExportService {
  final PdfReportExporter _pdfExporter;
  final ExcelReportExporter _excelExporter;
  final ReportSharer _sharer;
  final Future<Directory> Function() _directoryProvider;
  final Future<void> Function(File file, List<int> bytes) _fileWriter;

  ReportExportService({
    PdfReportExporter pdfExporter = const PdfReportExporter(),
    ExcelReportExporter excelExporter = const ExcelReportExporter(),
    required ReportSharer sharer,
    Future<Directory> Function()? directoryProvider,
    Future<void> Function(File file, List<int> bytes)? fileWriter,
  })  : _pdfExporter = pdfExporter,
        _excelExporter = excelExporter,
        _sharer = sharer,
        _directoryProvider = directoryProvider ?? getTemporaryDirectory,
        _fileWriter =
            fileWriter ?? ((file, bytes) => file.writeAsBytes(bytes, flush: true));

  Future<ExportedReportFile> exportAndShare({
    required ReportExportDocument document,
    required ExportFormat format,
    ExportCancelToken? cancelToken,
    ExportProgressCallback? onProgress,
  }) async {
    final bytes = switch (format) {
      ExportFormat.pdf => await _pdfExporter.export(
          document,
          cancelToken: cancelToken,
          onProgress: onProgress,
        ),
      ExportFormat.excel => await _excelExporter.export(
          document,
          cancelToken: cancelToken,
          onProgress: onProgress,
        ),
    };

    cancelToken?.throwIfCancelled();

    final ext = format == ExportFormat.pdf ? 'pdf' : 'xlsx';
    final mimeType = format == ExportFormat.pdf
        ? 'application/pdf'
        : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

    final dir = await _directoryProvider();
    final filePath = p.join(
      dir.path,
      '${document.fileBaseName}_${document.generatedDateYmd}.$ext',
    );
    final file = File(filePath);
    await _fileWriter(file, bytes);

    await _sharer.shareFile(
      file: file,
      mimeType: mimeType,
      subject: '${document.title} (${document.periodLabel})',
    );

    return ExportedReportFile(
      file: file,
      format: format,
      mimeType: mimeType,
      byteLength: bytes.length,
    );
  }
}

final reportSharerProvider = Provider<ReportSharer>((ref) {
  return const PlatformReportSharer();
});

final reportExportServiceProvider = Provider<ReportExportService>((ref) {
  return ReportExportService(sharer: ref.watch(reportSharerProvider));
});
