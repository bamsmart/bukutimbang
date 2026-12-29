import 'dart:convert';
import 'dart:typed_data';

import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/export/domain/report_export_models.dart';

/// Pure-Dart PDF 1.4 report exporter (`UC-30-T1`).
///
/// Generates a standards-compliant multi-page `%PDF-1.4` document using Base-14
/// Helvetica fonts so it works 100% offline with zero external dependencies.
class PdfReportExporter {
  static const int _linesPerPage = 44;

  const PdfReportExporter();

  /// Generates valid PDF 1.4 bytes for [document].
  ///
  /// Invokes [onProgress] periodically and checks [cancelToken] so very large
  /// reports display progress and can be cancelled cleanly.
  Future<Uint8List> export(
    ReportExportDocument document, {
    ExportCancelToken? cancelToken,
    ExportProgressCallback? onProgress,
  }) async {
    cancelToken?.throwIfCancelled();

    final lines = <({String text, bool bold, int fontSize})>[
      (text: document.title, bold: true, fontSize: 16),
      (text: 'Periode: ${document.periodLabel}', bold: false, fontSize: 10),
      (
        text: 'Tanggal dibuat: ${document.generatedDateYmd}',
        bold: false,
        fontSize: 10,
      ),
      (
        text:
            'Laporan belum terverifikasi: ${document.unverifiedReportCount}',
        bold: false,
        fontSize: 10,
      ),
      (text: '', bold: false, fontSize: 10),
      (text: 'RINGKASAN', bold: true, fontSize: 12),
    ];

    for (final metric in document.summaryMetrics) {
      lines.add((
        text: '${metric.label}: ${metric.formattedDisplayValue()}',
        bold: metric.label == 'Penghasilan bersih' ||
            metric.label == 'Total nilai',
        fontSize: 11,
      ));
    }

    lines.add((text: '', bold: false, fontSize: 10));
    lines.add((text: 'RINCIAN TRANSAKSI', bold: true, fontSize: 12));
    lines.add((
      text: 'Tanggal | Pihak/Kebun | Keterangan | Netto | Jumlah | Status',
      bold: true,
      fontSize: 9,
    ));

    final totalWork = document.rows.isEmpty ? 1 : document.rows.length;
    onProgress?.call(0, totalWork);

    for (var i = 0; i < document.rows.length; i++) {
      cancelToken?.throwIfCancelled();
      final row = document.rows[i];
      final kgStr = row.nettoGram != null ? formatKg(row.nettoGram!) : '-';
      final rpStr = row.amountRupiah != null
          ? formatRupiah(row.amountRupiah!)
          : 'Menunggu harga';
      final photoSuffix =
          row.photoNote.isNotEmpty ? ' [${row.photoNote}]' : '';
      lines.add((
        text:
            '${row.dateYmd} | ${row.partyOrCategory} | ${row.description} | $kgStr | $rpStr | ${row.statusLabel}$photoSuffix',
        bold: false,
        fontSize: 9,
      ));

      if ((i + 1) % 50 == 0) {
        onProgress?.call(i + 1, totalWork);
        await Future<void>.delayed(Duration.zero);
      } else if (i + 1 == document.rows.length) {
        onProgress?.call(i + 1, totalWork);
      }
    }

    if (document.rows.isEmpty) {
      lines.add((text: '(Tidak ada rincian pada periode ini)', bold: false, fontSize: 9));
      onProgress?.call(1, 1);
    }

    cancelToken?.throwIfCancelled();
    return _assemblePdf(lines);
  }

  Uint8List _assemblePdf(
    List<({String text, bool bold, int fontSize})> lines,
  ) {
    // Split into pages
    final pages = <List<({String text, bool bold, int fontSize})>>[];
    for (var i = 0; i < lines.length; i += _linesPerPage) {
      final end =
          (i + _linesPerPage < lines.length) ? i + _linesPerPage : lines.length;
      pages.add(lines.sublist(i, end));
    }
    if (pages.isEmpty) {
      pages.add(const []);
    }

    // Object numbering:
    // 1: Catalog
    // 2: Pages
    // 3: Font Helvetica (/F1)
    // 4: Font Helvetica-Bold (/F2)
    // For each page p (0..pages.length-1):
    //   pageObj = 5 + p * 2
    //   contentObj = 6 + p * 2
    final objects = <int, String>{};
    final pageKids = <String>[];

    for (var p = 0; p < pages.length; p++) {
      final pageObjNum = 5 + p * 2;
      final contentObjNum = 6 + p * 2;
      pageKids.add('$pageObjNum 0 R');

      final streamBuf = StringBuffer();
      streamBuf.writeln('BT');
      var y = 800;
      for (final line in pages[p]) {
        final fontName = line.bold ? '/F2' : '/F1';
        final safe = _escapePdfText(line.text);
        if (safe.isNotEmpty) {
          streamBuf.writeln('$fontName ${line.fontSize} Tf');
          streamBuf.writeln('1 0 0 1 40 $y Tm');
          streamBuf.writeln('($safe) Tj');
        }
        y -= (line.fontSize + 6);
      }
      streamBuf.writeln('ET');
      final streamStr = streamBuf.toString();
      final streamLength = latin1.encode(streamStr).length;

      objects[pageObjNum] =
          '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> '
          '/Contents $contentObjNum 0 R >>';
      objects[contentObjNum] =
          '<< /Length $streamLength >>\nstream\n$streamStr\nendstream';
    }

    objects[1] = '<< /Type /Catalog /Pages 2 0 R >>';
    objects[2] =
        '<< /Type /Pages /Kids [${pageKids.join(' ')}] /Count ${pages.length} >>';
    objects[3] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>';
    objects[4] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>';

    final totalObjects = 4 + pages.length * 2;
    final out = BytesBuilder();
    void writeAscii(String s) => out.add(latin1.encode(s));

    writeAscii('%PDF-1.4\n');
    final offsets = List<int>.filled(totalObjects + 1, 0);

    for (var id = 1; id <= totalObjects; id++) {
      offsets[id] = out.length;
      writeAscii('$id 0 obj\n${objects[id]}\nendobj\n');
    }

    final xrefOffset = out.length;
    writeAscii('xref\n0 ${totalObjects + 1}\n');
    writeAscii('0000000000 65535 f \n');
    for (var id = 1; id <= totalObjects; id++) {
      writeAscii('${offsets[id].toString().padLeft(10, '0')} 00000 n \n');
    }
    writeAscii(
      'trailer\n<< /Size ${totalObjects + 1} /Root 1 0 R >>\n'
      'startxref\n$xrefOffset\n%%EOF\n',
    );

    return out.toBytes();
  }

  /// Escapes special PDF literal characters and maps non-ASCII characters to
  /// clean ASCII equivalents so Helvetica Type1 renders reliably everywhere.
  String _escapePdfText(String raw) {
    final normalized = raw
        .replaceAll('\u2022', '-')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-')
        .replaceAll('\u00A0', ' ');
    final buf = StringBuffer();
    for (final code in normalized.codeUnits) {
      if (code == 0x5C) {
        buf.write(r'\\');
      } else if (code == 0x28) {
        buf.write(r'\(');
      } else if (code == 0x29) {
        buf.write(r'\)');
      } else if (code >= 0x20 && code <= 0x7E) {
        buf.writeCharCode(code);
      } else {
        buf.write(' ');
      }
    }
    return buf.toString();
  }
}
