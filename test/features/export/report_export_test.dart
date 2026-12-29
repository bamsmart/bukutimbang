import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/collector_reports/data/collector_report_repository.dart';
import 'package:bukutimbang/features/collector_reports/domain/report_models.dart';
import 'package:bukutimbang/features/collector_reports/ui/collector_reports_screen.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/export/domain/excel_report_exporter.dart';
import 'package:bukutimbang/features/export/domain/pdf_report_exporter.dart';
import 'package:bukutimbang/features/export/domain/report_export_models.dart';
import 'package:bukutimbang/features/export/domain/report_sharer.dart';
import 'package:bukutimbang/features/owner_reports/domain/net_income.dart';
import 'package:bukutimbang/features/owner_reports/ui/owner_net_report_screen.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimal ZIP reader for verifying generated `.xlsx` archives in tests.
Map<String, String> _unzipUtf8(Uint8List zipBytes) {
  final inflate = ZLibCodec(raw: true);
  final bd = ByteData.sublistView(zipBytes);
  final entries = <String, String>{};
  var offset = 0;

  while (offset + 30 <= zipBytes.length) {
    final sig = bd.getUint32(offset, Endian.little);
    if (sig != 0x04034B50) break;
    final method = bd.getUint16(offset + 8, Endian.little);
    final compressedLen = bd.getUint32(offset + 18, Endian.little);
    final nameLen = bd.getUint16(offset + 26, Endian.little);
    final extraLen = bd.getUint16(offset + 28, Endian.little);

    final nameStart = offset + 30;
    final dataStart = nameStart + nameLen + extraLen;
    final name = utf8.decode(zipBytes.sublist(nameStart, nameStart + nameLen));
    final compressed = zipBytes.sublist(dataStart, dataStart + compressedLen);
    final raw = method == 8 ? inflate.decode(compressed) : compressed;
    entries[name] = utf8.decode(raw);
    offset = dataStart + compressedLen;
  }
  return entries;
}

class _FixedClock implements Clock {
  final DateTime _now;
  const _FixedClock(this._now);

  @override
  DateTime nowUtc() => _now;

  @override
  String nowIsoUtc() => _now.toIso8601String();
}

class _SpyReportSharer implements ReportSharer {
  final List<({File file, String mimeType, String subject})> shared = [];

  @override
  Future<void> shareFile({
    required File file,
    required String mimeType,
    required String subject,
  }) async {
    shared.add((file: file, mimeType: mimeType, subject: subject));
  }
}

class _FakeCollectorReportRepository implements CollectorReportRepository {
  final CollectorRecapSummary recap;

  const _FakeCollectorReportRepository(this.recap);

  @override
  Future<List<CollectorSessionOption>> listSessions(String businessId) async =>
      const [];

  @override
  Future<CollectorRecapSummary> loadRecap({
    required String businessId,
    String? sessionId,
    String? yearMonth,
    String? startYmd,
    String? endYmd,
    bool includeCancelled = false,
  }) async =>
      recap;

  @override
  Future<List<UnpaidReceiptItem>> listUnpaidReceipts(
    String businessId,
  ) async =>
      const [];

  @override
  Future<List<MonthlyChartPoint>> loadMonthlySeries({
    required String businessId,
    required List<String> yearMonths,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

OwnerAnnualReport _buildK1OwnerReport() {
  // Exact K1 figures from `docs/contoh-hitungan.json#R9_penghasilan_bersih`:
  // bagian_pemilik = 27.720.000, biaya_pemilik = 5.050.000 -> bersih = 22.670.000
  final r9 = calculateOwnerNetIncomeR9(
    ownerIncomeRupiah: 27720000,
    expenses: const [
      NetIncomeExpenseInput(amountRupiah: 4800000, ownerPortionBp: 10000),
      NetIncomeExpenseInput(amountRupiah: 250000, ownerPortionBp: 10000),
    ],
  );
  expect(r9.netIncomeRupiah, 22670000);

  return OwnerAnnualReport(
    year: 2026,
    distributionMode: ExpenseDistributionMode.cashDate,
    totalIncomeRupiah: r9.ownerIncomeRupiah,
    totalOperationalExpenseRupiah: r9.ownerOperationalExpenseRupiah,
    totalNetIncomeRupiah: r9.netIncomeRupiah,
    totalCashInHandRupiah: 22005000,
    totalInvestmentRupiah: 0,
    cashVsSpreadDifferenceRupiah: 0,
    totalRubberNettoGram: 1980500, // 1.980,5 kg
    totalOilPalmNettoGram: 0,
    pricePendingCount: 0,
    pricePendingGram: 0,
    unverifiedIncomeRupiah: 1400000,
    months: [
      MonthlyNetSummary(
        month: 12,
        incomeRupiah: r9.ownerIncomeRupiah,
        operationalExpenseRupiah: r9.ownerOperationalExpenseRupiah,
        netIncomeRupiah: r9.netIncomeRupiah,
        investmentRupiah: 0,
        isUpdated: false,
        receipts: const [
          ReportReceiptLine(
            plotReceiptId: 'nl-1',
            plotId: 'plot-1',
            plotName: 'Kebun Karet A',
            commodity: PlotCommodity.rubber,
            dateYmd: '2026-12-20',
            collectorName: 'Pengepul Budi',
            nettoGram: 1980500,
            totalValueRupiah: 55440000,
            ownerShareRupiah: 27720000,
            isUnverified: true,
            isUpdated: false,
          ),
        ],
        expenses: const [
          ReportExpenseLine(
            expenseId: 'exp-1',
            plotId: 'plot-1',
            plotName: 'Kebun Karet A',
            category: 'Pupuk',
            payDateYmd: '2026-12-05',
            group: ExpenseGroup.operational,
            totalAmountRupiah: 5050000,
            ownerPortionRupiah: 5050000,
            paidBy: ExpensePayer.owner,
          ),
        ],
      ),
    ],
    plotComparisons: const [],
  );
}

void main() {
  group('UC-30-T1 & K1: PDF export matches HitungBersih (Rp22.670.000)', () {
    test('exports valid PDF 1.4 with exact total, date, unverified count & offline photo fallback', () async {
      final report = _buildK1OwnerReport();
      final doc = buildOwnerNetReportExport(
        report: report,
        generatedDateYmd: '2026-12-29',
        receiptPhotoPaths: const {'nl-1': 'remote/photo_nl1.jpg'},
        locallyAvailablePhotoPaths: const {}, // offline, photo not downloaded
      );

      final bytes = await const PdfReportExporter().export(doc);
      final pdfText = latin1.decode(bytes);

      expect(pdfText, startsWith('%PDF-1.4'));
      expect(pdfText, contains('xref'));
      expect(pdfText, contains('%%EOF'));
      // K1: exact Rp22.670.000 matching HitungBersih
      expect(pdfText, contains('Penghasilan bersih: Rp22.670.000'));
      expect(pdfText, contains('Pemasukan pemilik: Rp27.720.000'));
      expect(pdfText, contains('Pengeluaran operasional: Rp5.050.000'));
      // Required metadata: generated date + unverified count
      expect(pdfText, contains('Tanggal dibuat: 2026-12-29'));
      expect(pdfText, contains('Laporan belum terverifikasi: 1'));
      // Offline photo fallback text
      expect(pdfText, contains('foto belum diunduh'));
    });
  });

  group('UC-30-T2 & K1: Excel (.xlsx) export uses strict numeric cells', () {
    test('exports valid OOXML xlsx where Rupiah and kg are numeric cells (t="n")', () async {
      expect(gramsToExcelNumericKg(100000), '100');
      expect(gramsToExcelNumericKg(125500), '125.5');
      expect(gramsToExcelNumericKg(125050), '125.05');
      expect(gramsToExcelNumericKg(-5250), '-5.25');

      final report = _buildK1OwnerReport();
      final doc = buildOwnerNetReportExport(
        report: report,
        generatedDateYmd: '2026-12-29',
        receiptPhotoPaths: const {'nl-1': 'remote/photo_nl1.jpg'},
        locallyAvailablePhotoPaths: const {},
      );

      final bytes = await const ExcelReportExporter().export(doc);
      // PKZIP signature
      expect(bytes[0], 0x50);
      expect(bytes[1], 0x4B);

      final entries = _unzipUtf8(bytes);
      expect(entries.keys, contains('[Content_Types].xml'));
      expect(entries.keys, contains('xl/workbook.xml'));
      expect(entries.keys, contains('xl/styles.xml'));
      expect(entries.keys, contains('xl/worksheets/sheet1.xml'));
      expect(entries.keys, contains('xl/worksheets/sheet2.xml'));

      final sheet1 = entries['xl/worksheets/sheet1.xml']!;
      final sheet2 = entries['xl/worksheets/sheet2.xml']!;

      // Metadata: generated date & numeric unverified count
      expect(sheet1, contains('Tanggal dibuat'));
      expect(sheet1, contains('2026-12-29'));
      expect(sheet1, contains('Laporan belum terverifikasi'));
      expect(sheet1, contains('<c r="B3" t="n" s="2"><v>1</v></c>'));

      // K1: Penghasilan bersih Rp22.670.000 stored strictly as numeric cell t="n"
      expect(
        sheet1,
        contains(
          '<c r="A8" t="inlineStr"><is><t>Penghasilan bersih</t></is></c>'
          '<c r="B8" t="n" s="2"><v>22670000</v></c>',
        ),
      );
      // Weight in kg stored strictly as numeric cell t="n" (1980.5 kg)
      expect(sheet1, contains('t="n" s="3"><v>1980.5</v></c>'));

      // Detail sheet: weight and money cells strictly t="n", offline photo note present
      expect(sheet2, contains('<c r="D2" t="n" s="3"><v>1980.5</v></c>'));
      expect(sheet2, contains('<c r="E2" t="n" s="2"><v>27720000</v></c>'));
      expect(sheet2, contains('<c r="E3" t="n" s="2"><v>-5050000</v></c>'));
      expect(sheet2, contains('foto belum diunduh'));
    });
  });

  group('UC-30 large dataset progress & cooperative cancellation', () {
    test('reports progress and honours ExportCancelToken for both PDF and Excel', () async {
      final manyRows = List.generate(
        180,
        (i) => ExportDetailRow(
          dateYmd: '2026-12-01',
          partyOrCategory: 'Anggota $i',
          description: 'Nota #$i',
          nettoGram: 50000,
          amountRupiah: 700000,
          statusLabel: 'Lunas',
        ),
      );
      final doc = ReportExportDocument(
        fileBaseName: 'big_report',
        title: 'Laporan Besar',
        periodLabel: '2026',
        generatedDateYmd: '2026-12-29',
        unverifiedReportCount: 0,
        summaryMetrics: const [
          ExportSummaryMetric(label: 'Total', rupiahValue: 126000000),
        ],
        rows: manyRows,
      );

      final pdfProgress = <int>[];
      await const PdfReportExporter().export(
        doc,
        onProgress: (done, total) => pdfProgress.add(done),
      );
      expect(pdfProgress.first, 0);
      expect(pdfProgress.last, 180);
      expect(pdfProgress.length, greaterThan(2));

      final pdfCancel = ExportCancelToken();
      await expectLater(
        const PdfReportExporter().export(
          doc,
          cancelToken: pdfCancel,
          onProgress: (done, _) {
            if (done >= 50) pdfCancel.cancel();
          },
        ),
        throwsA(isA<ExportCancelledException>()),
      );

      final excelCancel = ExportCancelToken();
      await expectLater(
        const ExcelReportExporter().export(
          doc,
          cancelToken: excelCancel,
          onProgress: (done, _) {
            if (done >= 50) excelCancel.cancel();
          },
        ),
        throwsA(isA<ExportCancelledException>()),
      );
    });
  });

  group('UC-30-T3: Offline export buttons in both report screens', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('uc30_export_');
    });

    tearDown(() async {
      await tempDir.delete(recursive: true);
    });

    Widget wrap(Widget child, List<dynamic> overrides) {
      return ProviderScope(
        overrides: overrides.cast(),
        child: MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
      );
    }

    testWidgets(
      'OwnerNetReportScreen Bagikan exports PDF & Excel offline with exact Rp22.670.000 (K1)',
      (tester) async {
        final spySharer = _SpyReportSharer();
        final report = _buildK1OwnerReport();

        await tester.pumpWidget(
          wrap(
            OwnerNetReportScreen(
              args: const OwnerNetReportArgs(
                ownerAccountId: 'owner-1',
                year: 2026,
              ),
              preloadedReport: report,
            ),
            [
              clockProvider.overrideWithValue(
                _FixedClock(DateTime.utc(2026, 12, 29, 8)),
              ),
              reportExportServiceProvider.overrideWithValue(
                ReportExportService(
                  sharer: spySharer,
                  directoryProvider: () async => tempDir,
                  fileWriter: (f, b) async => f.writeAsBytesSync(b),
                ),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        // Tap Bagikan -> PDF
        await tester.tap(find.byKey(const Key('owner_report_share_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('export_format_sheet')), findsOneWidget);

        await tester.tap(find.byKey(const Key('export_pdf_button')));
        await tester.pumpAndSettle();

        expect(spySharer.shared, hasLength(1));
        expect(spySharer.shared.first.mimeType, 'application/pdf');
        final pdfContent = latin1.decode(
          spySharer.shared.first.file.readAsBytesSync(),
        );
        expect(pdfContent, contains('Rp22.670.000'));

        // Tap Bagikan -> Excel
        await tester.tap(find.byKey(const Key('owner_report_share_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('export_excel_button')));
        await tester.pumpAndSettle();

        expect(spySharer.shared, hasLength(2));
        expect(
          spySharer.shared.last.mimeType,
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
        final xlsxEntries = _unzipUtf8(
          spySharer.shared.last.file.readAsBytesSync(),
        );
        expect(
          xlsxEntries['xl/worksheets/sheet1.xml'],
          contains('<v>22670000</v>'),
        );
      },
    );

    testWidgets(
      'CollectorReportsScreen Bagikan exports Excel offline matching recap figures',
      (tester) async {
        final spySharer = _SpyReportSharer();
        const recap = CollectorRecapSummary(
          lockedReceiptCount: 2,
          totalNettoGram: 250500, // 250,5 kg
          totalValueRupiah: 3507000,
          totalPaidRupiah: 3000000,
          totalUnpaidRupiah: 507000,
          averagePricePerKg: 14000,
          receipts: [
            ReceiptRecapItem(
              receiptId: 'r-1',
              rootReceiptId: 'r-1',
              number: 'N-001',
              memberId: 'm-1',
              memberName: 'Pak Slamet',
              sessionDateYmd: '2026-12-28',
              status: ReceiptStatus.locked,
              nettoGram: 250500,
              totalValueRupiah: 3507000,
              paidRupiah: 3000000,
              unpaidRupiah: 507000,
            ),
          ],
        );

        await tester.pumpWidget(
          wrap(
            const CollectorReportsScreen(businessId: 'biz-1'),
            [
              clockProvider.overrideWithValue(
                _FixedClock(DateTime.utc(2026, 12, 29, 8)),
              ),
              collectorReportRepositoryProvider.overrideWithValue(
                const _FakeCollectorReportRepository(recap),
              ),
              reportExportServiceProvider.overrideWithValue(
                ReportExportService(
                  sharer: spySharer,
                  directoryProvider: () async => tempDir,
                  fileWriter: (f, b) async => f.writeAsBytesSync(b),
                ),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('collector_report_share_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('export_excel_button')));
        await tester.pumpAndSettle();

        expect(spySharer.shared, hasLength(1));
        final xlsxEntries = _unzipUtf8(
          spySharer.shared.single.file.readAsBytesSync(),
        );
        final sheet1 = xlsxEntries['xl/worksheets/sheet1.xml']!;
        expect(sheet1, contains('t="n" s="3"><v>250.5</v></c>'));
        expect(sheet1, contains('t="n" s="2"><v>3507000</v></c>'));
      },
    );
  });
}
