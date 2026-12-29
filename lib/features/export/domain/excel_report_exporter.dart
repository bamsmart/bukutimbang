import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bukutimbang/features/export/domain/report_export_models.dart';

/// Pure-Dart OpenXML `.xlsx` report exporter (`UC-30-T2`).
///
/// Guarantees:
/// - Produces a genuine OOXML ZIP `.xlsx` workbook readable by Microsoft Excel,
///   Google Sheets, and LibreOffice Calc.
/// - Every Rupiah and kg value is stored strictly as an OpenXML numeric cell
///   (`t="n"`) with pure integer-derived numeric values (never text, never
///   floating-point `double`).
/// - Includes generated date (`Tanggal dibuat`) and unverified report count.
/// - Supports cooperative cancellation and progress callbacks for large sets.
class ExcelReportExporter {
  const ExcelReportExporter();

  Future<Uint8List> export(
    ReportExportDocument document, {
    ExportCancelToken? cancelToken,
    ExportProgressCallback? onProgress,
  }) async {
    cancelToken?.throwIfCancelled();

    final summaryXml = _buildSummarySheetXml(document);
    final detailXml = await _buildDetailSheetXml(
      document,
      cancelToken: cancelToken,
      onProgress: onProgress,
    );

    cancelToken?.throwIfCancelled();

    final files = <String, Uint8List>{
      '[Content_Types].xml': utf8.encode(_contentTypesXml),
      '_rels/.rels': utf8.encode(_rootRelsXml),
      'xl/workbook.xml': utf8.encode(_workbookXml),
      'xl/_rels/workbook.xml.rels': utf8.encode(_workbookRelsXml),
      'xl/styles.xml': utf8.encode(_stylesXml),
      'xl/worksheets/sheet1.xml': utf8.encode(summaryXml),
      'xl/worksheets/sheet2.xml': utf8.encode(detailXml),
    };

    return _buildZipArchive(files);
  }

  String _buildSummarySheetXml(ReportExportDocument document) {
    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
      )
      ..write('<sheetData>');

    var rowNum = 1;
    void addTextRow(String colA, String colB, {int style = 0}) {
      buf.write('<row r="$rowNum">');
      buf.write(_inlineStrCell('A$rowNum', colA, style: style));
      buf.write(_inlineStrCell('B$rowNum', colB, style: style));
      buf.write('</row>');
      rowNum++;
    }

    addTextRow(document.title, document.periodLabel, style: 1);
    addTextRow('Tanggal dibuat', document.generatedDateYmd);

    // Unverified report count stored as a numeric cell.
    buf.write('<row r="$rowNum">');
    buf.write(_inlineStrCell('A$rowNum', 'Laporan belum terverifikasi'));
    buf.write(
      _numericCell('B$rowNum', document.unverifiedReportCount.toString(), style: 2),
    );
    buf.write('</row>');
    rowNum++;

    // Blank spacer row
    rowNum++;

    // Summary header
    buf.write('<row r="$rowNum">');
    buf.write(_inlineStrCell('A$rowNum', 'Ringkasan', style: 1));
    buf.write(_inlineStrCell('B$rowNum', 'Nilai', style: 1));
    buf.write(_inlineStrCell('C$rowNum', 'Satuan', style: 1));
    buf.write('</row>');
    rowNum++;

    for (final metric in document.summaryMetrics) {
      buf.write('<row r="$rowNum">');
      buf.write(_inlineStrCell('A$rowNum', metric.label));
      if (metric.rupiahValue != null) {
        buf.write(_numericCell('B$rowNum', metric.rupiahValue.toString(), style: 2));
        buf.write(_inlineStrCell('C$rowNum', 'Rp'));
      } else if (metric.gramsValue != null) {
        buf.write(
          _numericCell(
            'B$rowNum',
            gramsToExcelNumericKg(metric.gramsValue!),
            style: 3,
          ),
        );
        buf.write(_inlineStrCell('C$rowNum', 'kg'));
      } else {
        buf.write(_inlineStrCell('B$rowNum', metric.textValue ?? '-'));
        buf.write(_inlineStrCell('C$rowNum', ''));
      }
      buf.write('</row>');
      rowNum++;
    }

    buf.write('</sheetData></worksheet>');
    return buf.toString();
  }

  Future<String> _buildDetailSheetXml(
    ReportExportDocument document, {
    ExportCancelToken? cancelToken,
    ExportProgressCallback? onProgress,
  }) async {
    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
      )
      ..write('<sheetData>');

    // Header row
    buf.write('<row r="1">');
    buf.write(_inlineStrCell('A1', 'Tanggal', style: 1));
    buf.write(_inlineStrCell('B1', 'Kebun / Anggota', style: 1));
    buf.write(_inlineStrCell('C1', 'Keterangan', style: 1));
    buf.write(_inlineStrCell('D1', 'Berat Bersih (kg)', style: 1));
    buf.write(_inlineStrCell('E1', 'Jumlah (Rp)', style: 1));
    buf.write(_inlineStrCell('F1', 'Status', style: 1));
    buf.write(_inlineStrCell('G1', 'Foto', style: 1));
    buf.write('</row>');

    final totalWork = document.rows.isEmpty ? 1 : document.rows.length;
    onProgress?.call(0, totalWork);

    for (var i = 0; i < document.rows.length; i++) {
      cancelToken?.throwIfCancelled();
      final r = document.rows[i];
      final rowNum = i + 2;
      buf.write('<row r="$rowNum">');
      buf.write(_inlineStrCell('A$rowNum', r.dateYmd));
      buf.write(_inlineStrCell('B$rowNum', r.partyOrCategory));
      buf.write(_inlineStrCell('C$rowNum', r.description));
      if (r.nettoGram != null) {
        buf.write(
          _numericCell('D$rowNum', gramsToExcelNumericKg(r.nettoGram!), style: 3),
        );
      } else {
        buf.write(_inlineStrCell('D$rowNum', ''));
      }
      if (r.amountRupiah != null) {
        buf.write(_numericCell('E$rowNum', r.amountRupiah.toString(), style: 2));
      } else {
        buf.write(_inlineStrCell('E$rowNum', 'Menunggu harga'));
      }
      buf.write(_inlineStrCell('F$rowNum', r.statusLabel));
      buf.write(_inlineStrCell('G$rowNum', r.photoNote));
      buf.write('</row>');

      if ((i + 1) % 50 == 0) {
        onProgress?.call(i + 1, totalWork);
        await Future<void>.delayed(Duration.zero);
      } else if (i + 1 == document.rows.length) {
        onProgress?.call(i + 1, totalWork);
      }
    }

    if (document.rows.isEmpty) {
      onProgress?.call(1, 1);
    }

    buf.write('</sheetData></worksheet>');
    return buf.toString();
  }

  String _numericCell(String ref, String numericLiteral, {int style = 0}) {
    final sAttr = style > 0 ? ' s="$style"' : '';
    return '<c r="$ref" t="n"$sAttr><v>$numericLiteral</v></c>';
  }

  String _inlineStrCell(String ref, String text, {int style = 0}) {
    final sAttr = style > 0 ? ' s="$style"' : '';
    return '<c r="$ref" t="inlineStr"$sAttr><is><t>${_xmlEscape(text)}</t></is></c>';
  }

  static final RegExp _illegalXmlChars = RegExp(
    r'[\x00-\x08\x0B\x0C\x0E-\x1F]',
  );

  String _xmlEscape(String input) {
    return input
        .replaceAll(_illegalXmlChars, '')
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static const String _contentTypesXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>';

  static const String _rootRelsXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';

  static const String _workbookXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets>'
      '<sheet name="Ringkasan" sheetId="1" r:id="rId1"/>'
      '<sheet name="Rincian" sheetId="2" r:id="rId2"/>'
      '</sheets>'
      '</workbook>';

  static const String _workbookRelsXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/>'
      '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';

  // Styles:
  // 0: default
  // 1: bold header
  // 2: integer Rupiah format (#,##0)
  // 3: decimal kg format (#,##0.###)
  static const String _stylesXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<numFmts count="1">'
      '<numFmt numFmtId="164" formatCode="#,##0.###"/>'
      '</numFmts>'
      '<fonts count="2">'
      '<font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="2">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '</fills>'
      '<borders count="1">'
      '<border><left/><right/><top/><bottom/><diagonal/></border>'
      '</borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="4">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '<xf numFmtId="3" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
      '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
      '</cellXfs>'
      '</styleSheet>';

  /// Builds a valid PKZIP archive using RFC 1951 raw deflate (`ZLibCodec(raw: true)`)
  /// and IEEE 802.3 CRC-32 checksums.
  Uint8List _buildZipArchive(Map<String, Uint8List> entries) {
    final deflate = ZLibCodec(raw: true);
    final out = BytesBuilder();
    final centralDir = BytesBuilder();
    var entryCount = 0;

    for (final entry in entries.entries) {
      final nameBytes = utf8.encode(entry.key);
      final rawBytes = entry.value;
      final compressed = Uint8List.fromList(deflate.encode(rawBytes));
      final crc = _crc32(rawBytes);
      final localHeaderOffset = out.length;

      // Local file header (30 bytes + name)
      final local = ByteData(30);
      local.setUint32(0, 0x04034B50, Endian.little); // signature
      local.setUint16(4, 20, Endian.little); // version needed (2.0)
      local.setUint16(6, 0x0800, Endian.little); // UTF-8 filename flag
      local.setUint16(8, 8, Endian.little); // compression method: deflate
      local.setUint16(10, 0, Endian.little); // mod time
      local.setUint16(12, 0x5421, Endian.little); // mod date
      local.setUint32(14, crc, Endian.little);
      local.setUint32(18, compressed.length, Endian.little);
      local.setUint32(22, rawBytes.length, Endian.little);
      local.setUint16(26, nameBytes.length, Endian.little);
      local.setUint16(28, 0, Endian.little); // extra len
      out.add(local.buffer.asUint8List());
      out.add(nameBytes);
      out.add(compressed);

      // Central directory file header (46 bytes + name)
      final central = ByteData(46);
      central.setUint32(0, 0x02014B50, Endian.little); // signature
      central.setUint16(4, 20, Endian.little); // version made by
      central.setUint16(6, 20, Endian.little); // version needed
      central.setUint16(8, 0x0800, Endian.little); // UTF-8 flag
      central.setUint16(10, 8, Endian.little); // deflate
      central.setUint16(12, 0, Endian.little);
      central.setUint16(14, 0x5421, Endian.little);
      central.setUint32(16, crc, Endian.little);
      central.setUint32(20, compressed.length, Endian.little);
      central.setUint32(24, rawBytes.length, Endian.little);
      central.setUint16(28, nameBytes.length, Endian.little);
      central.setUint16(30, 0, Endian.little);
      central.setUint16(32, 0, Endian.little);
      central.setUint16(34, 0, Endian.little);
      central.setUint16(36, 0, Endian.little);
      central.setUint32(38, 0, Endian.little);
      central.setUint32(42, localHeaderOffset, Endian.little);
      centralDir.add(central.buffer.asUint8List());
      centralDir.add(nameBytes);

      entryCount++;
    }

    final centralDirOffset = out.length;
    final centralBytes = centralDir.toBytes();
    out.add(centralBytes);

    // End of central directory record (22 bytes)
    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054B50, Endian.little);
    eocd.setUint16(4, 0, Endian.little);
    eocd.setUint16(6, 0, Endian.little);
    eocd.setUint16(8, entryCount, Endian.little);
    eocd.setUint16(10, entryCount, Endian.little);
    eocd.setUint32(12, centralBytes.length, Endian.little);
    eocd.setUint32(16, centralDirOffset, Endian.little);
    eocd.setUint16(20, 0, Endian.little);
    out.add(eocd.buffer.asUint8List());

    return out.toBytes();
  }

  static final List<int> _crcTable = List<int>.generate(256, (n) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
    }
    return c;
  }, growable: false);

  static int _crc32(Uint8List bytes) {
    var c = 0xFFFFFFFF;
    for (final b in bytes) {
      c = _crcTable[(c ^ b) & 0xFF] ^ (c >>> 8);
    }
    return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}
