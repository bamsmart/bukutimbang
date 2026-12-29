import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/collector_reports/domain/report_models.dart';
import 'package:bukutimbang/features/owner_reports/domain/net_income.dart';

/// Supported export formats (`UC-30`).
enum ExportFormat {
  pdf,
  excel,
}

/// Thrown when the user cancels a long-running report export.
class ExportCancelledException implements Exception {
  const ExportCancelledException();

  @override
  String toString() => 'ExportCancelledException: Ekspor dibatalkan.';
}

/// Cooperative cancellation token for large dataset exports (`UC-30`).
class ExportCancelToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
  }

  void throwIfCancelled() {
    if (_cancelled) {
      throw const ExportCancelledException();
    }
  }
}

/// Progress callback invoked during export generation.
typedef ExportProgressCallback = void Function(int processed, int total);

/// Converts integer [grams] into an exact numeric kg literal string for Excel
/// (using dot decimal separator and pure integer arithmetic — zero `double`).
///
/// Examples:
/// - `100000` -> `"100"`
/// - `125500` -> `"125.5"`
/// - `125050` -> `"125.05"`
/// - `-5250` -> `"-5.25"`
String gramsToExcelNumericKg(int grams) {
  final negative = grams < 0;
  final absGrams = grams.abs();
  final wholeKg = absGrams ~/ 1000;
  final remGrams = absGrams % 1000;
  final sign = negative ? '-' : '';
  if (remGrams == 0) {
    return '$sign$wholeKg';
  }
  final frac = remGrams.toString().padLeft(3, '0').replaceFirst(
        RegExp(r'0+$'),
        '',
      );
  return '$sign$wholeKg.$frac';
}

/// A single summary key-value metric included at the top of PDF/Excel exports.
class ExportSummaryMetric {
  final String label;
  final int? rupiahValue;
  final int? gramsValue;
  final String? textValue;

  const ExportSummaryMetric({
    required this.label,
    this.rupiahValue,
    this.gramsValue,
    this.textValue,
  });

  String formattedDisplayValue() {
    if (rupiahValue != null) return formatRupiah(rupiahValue!);
    if (gramsValue != null) return formatKg(gramsValue!);
    return textValue ?? '-';
  }
}

/// One detail row in the exported report table.
class ExportDetailRow {
  final String dateYmd;
  final String partyOrCategory;
  final String description;
  final int? nettoGram;
  final int? amountRupiah;
  final String statusLabel;
  final String photoNote;

  const ExportDetailRow({
    required this.dateYmd,
    required this.partyOrCategory,
    required this.description,
    this.nettoGram,
    this.amountRupiah,
    this.statusLabel = '',
    this.photoNote = '',
  });
}

/// Unified, offline-ready export model shared by both PDF and Excel writers.
class ReportExportDocument {
  /// Text written when an expected photo is not yet downloaded locally offline.
  static const String photoNotDownloadedText = 'foto belum diunduh';

  final String fileBaseName;
  final String title;
  final String periodLabel;
  final String generatedDateYmd;
  final int unverifiedReportCount;
  final List<ExportSummaryMetric> summaryMetrics;
  final List<ExportDetailRow> rows;

  const ReportExportDocument({
    required this.fileBaseName,
    required this.title,
    required this.periodLabel,
    required this.generatedDateYmd,
    required this.unverifiedReportCount,
    required this.summaryMetrics,
    required this.rows,
  });
}

/// Builds a [ReportExportDocument] directly from [OwnerAnnualReport] so every
/// exported figure matches `HitungBersih` (`calculateOwnerNetIncomeR9`) and the
/// owner net report screen exactly (`UC-30` K1).
ReportExportDocument buildOwnerNetReportExport({
  required OwnerAnnualReport report,
  required String generatedDateYmd,
  Set<String> locallyAvailablePhotoPaths = const {},
  Map<String, String?> receiptPhotoPaths = const {},
}) {
  var unverifiedCount = 0;
  final rows = <ExportDetailRow>[];

  for (final month in report.months) {
    for (final r in month.receipts) {
      if (r.isUnverified) unverifiedCount++;
      final photoPath = receiptPhotoPaths[r.plotReceiptId];
      final photoNote = (photoPath != null &&
              photoPath.isNotEmpty &&
              !locallyAvailablePhotoPaths.contains(photoPath))
          ? ReportExportDocument.photoNotDownloadedText
          : '';
      rows.add(
        ExportDetailRow(
          dateYmd: r.dateYmd,
          partyOrCategory: r.plotName,
          description: 'Penjualan • ${r.collectorName}',
          nettoGram: r.nettoGram,
          amountRupiah: r.ownerShareRupiah,
          statusLabel: r.isUnverified ? 'Belum terverifikasi' : 'Terverifikasi',
          photoNote: photoNote,
        ),
      );
    }
    for (final e in month.expenses) {
      rows.add(
        ExportDetailRow(
          dateYmd: e.payDateYmd,
          partyOrCategory: e.plotName,
          description: 'Biaya • ${e.category}',
          nettoGram: null,
          amountRupiah: -e.ownerPortionRupiah,
          statusLabel: 'Disetujui',
        ),
      );
    }
  }

  final metrics = <ExportSummaryMetric>[
    ExportSummaryMetric(
      label: 'Pemasukan pemilik',
      rupiahValue: report.totalIncomeRupiah,
    ),
    ExportSummaryMetric(
      label: 'Pengeluaran operasional',
      rupiahValue: report.totalOperationalExpenseRupiah,
    ),
    ExportSummaryMetric(
      label: 'Penghasilan bersih',
      rupiahValue: report.totalNetIncomeRupiah,
    ),
    ExportSummaryMetric(
      label: 'Sudah di tangan',
      rupiahValue: report.totalCashInHandRupiah,
    ),
    if (report.totalInvestmentRupiah > 0)
      ExportSummaryMetric(
        label: 'Investasi (di luar bersih)',
        rupiahValue: report.totalInvestmentRupiah,
      ),
    if (report.totalRubberNettoGram > 0)
      ExportSummaryMetric(
        label: 'Total karet (kg)',
        gramsValue: report.totalRubberNettoGram,
      ),
    if (report.totalOilPalmNettoGram > 0)
      ExportSummaryMetric(
        label: 'Total sawit (kg)',
        gramsValue: report.totalOilPalmNettoGram,
      ),
  ];

  return ReportExportDocument(
    fileBaseName: 'laporan_bersih_${report.year}',
    title: 'Laporan Penghasilan Bersih Pemilik',
    periodLabel: 'Tahun ${report.year}',
    generatedDateYmd: generatedDateYmd,
    unverifiedReportCount: unverifiedCount,
    summaryMetrics: metrics,
    rows: rows,
  );
}

/// Builds a [ReportExportDocument] directly from [CollectorRecapSummary] so
/// every exported figure matches `CollectorReportsScreen` (`UC-14` / `UC-30`).
ReportExportDocument buildCollectorRecapExport({
  required CollectorRecapSummary recap,
  required String periodLabel,
  required String generatedDateYmd,
  int? unverifiedCountOverride,
  Set<String> locallyAvailablePhotoPaths = const {},
  Map<String, String?> receiptPhotoPaths = const {},
}) {
  final rows = <ExportDetailRow>[];
  for (final r in recap.receipts) {
    final photoPath = receiptPhotoPaths[r.receiptId];
    final photoNote = (photoPath != null &&
            photoPath.isNotEmpty &&
            !locallyAvailablePhotoPaths.contains(photoPath))
        ? ReportExportDocument.photoNotDownloadedText
        : '';
    rows.add(
      ExportDetailRow(
        dateYmd: r.sessionDateYmd,
        partyOrCategory: r.memberName,
        description: 'Nota ${r.number}',
        nettoGram: r.nettoGram,
        amountRupiah: r.totalValueRupiah,
        statusLabel: r.unpaidRupiah > 0 ? 'Belum lunas' : 'Lunas',
        photoNote: photoNote,
      ),
    );
  }

  final metrics = <ExportSummaryMetric>[
    ExportSummaryMetric(
      label: 'Total berat bersih (kg)',
      gramsValue: recap.totalNettoGram,
    ),
    ExportSummaryMetric(
      label: 'Total nilai',
      rupiahValue: recap.totalValueRupiah,
    ),
    ExportSummaryMetric(
      label: 'Sudah dibayar',
      rupiahValue: recap.totalPaidRupiah,
    ),
    ExportSummaryMetric(
      label: 'Belum dibayar',
      rupiahValue: recap.totalUnpaidRupiah,
    ),
    if (recap.averagePricePerKg != null)
      ExportSummaryMetric(
        label: 'Harga rata-rata / kg',
        rupiahValue: recap.averagePricePerKg,
      ),
  ];

  final safeSlug = periodLabel
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  return ReportExportDocument(
    fileBaseName: 'rekap_pengepul_${safeSlug.isEmpty ? 'laporan' : safeSlug}',
    title: 'Laporan Rekap Pengepul',
    periodLabel: periodLabel,
    generatedDateYmd: generatedDateYmd,
    unverifiedReportCount: unverifiedCountOverride ?? recap.pendingPriceCount,
    summaryMetrics: metrics,
    rows: rows,
  );
}
