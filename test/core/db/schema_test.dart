import 'dart:io';

import 'package:bukutimbang/core/db/schema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';

/// Parses table and column definitions from `docs/skema-data.md`.
Map<String, List<String>> _parseSchemaFromDocs() {
  final content = File('docs/skema-data.md').readAsStringSync();
  final result = <String, List<String>>{};

  var inSchemaTable = false;
  for (final rawLine in content.split('\n')) {
    final line = rawLine.trim();

    if (line.startsWith('| Tabel | Kolom |')) {
      inSchemaTable = true;
      continue;
    }

    if (!inSchemaTable) continue;

    if (!line.startsWith('|')) {
      inSchemaTable = false;
      continue;
    }

    if (line.startsWith('| ---')) continue;

    final cells = line.split('|').map((s) => s.trim()).toList();
    if (cells.length < 3) continue;

    final tableName = RegExp(r'`([^`]+)`').firstMatch(cells[1])?.group(1);
    if (tableName == null) continue;

    // Take only the column list before any trailing note sentence after `. `.
    final columnsPart = cells[2].split('. ').first;
    final columns = RegExp(r'`([^`]+)`')
        .allMatches(columnsPart)
        .map((m) => m.group(1)!.replaceAll('?', ''))
        .toList();

    result[tableName] = columns;
  }

  return result;
}

void main() {
  test('PowerSync schema passes built-in validation', () {
    expect(() => appSchema.validate(), returnsNormally);
  });

  test('all table and column names match docs/skema-data.md', () {
    final fromDocs = _parseSchemaFromDocs();
    expect(fromDocs.length, 48);

    final fromSchema = {
      for (final table in appSchema.tables) table.name: table,
    };

    expect(
      fromSchema.keys.toSet(),
      fromDocs.keys.toSet(),
      reason: 'Table names must match docs/skema-data.md exactly',
    );

    const expectedCommonColumns = ['dibuat_pada', 'dibuat_oleh', 'kode_hp'];

    for (final entry in fromDocs.entries) {
      final tableName = entry.key;
      final docColumns = entry.value;
      final table = fromSchema[tableName]!;

      final schemaColumns = table.columns.map((c) => c.name).toList();
      expect(
        schemaColumns,
        isNot(contains('id')),
        reason: 'PowerSync adds id automatically on $tableName',
      );
      expect(
        schemaColumns,
        equals([...expectedCommonColumns, ...docColumns]),
        reason: 'Columns on $tableName must match docs/skema-data.md',
      );
    }
  });

  test('device-only tables are localOnly and all other tables are synced', () {
    const localOnlyTables = {'kiriman_ditolak', 'antrean_foto'};

    for (final table in appSchema.tables) {
      if (localOnlyTables.contains(table.name)) {
        expect(
          table.localOnly,
          isTrue,
          reason: '${table.name} must be localOnly',
        );
      } else {
        expect(
          table.localOnly,
          isFalse,
          reason: '${table.name} must be synced',
        );
      }
    }
  });

  test('gram and basis-point columns use integer type', () {
    for (final table in appSchema.tables) {
      for (final column in table.columns) {
        if (column.name.endsWith('_gram') || column.name.endsWith('_bp')) {
          expect(
            column.type,
            ColumnType.integer,
            reason: '${table.name}.${column.name} must be integer',
          );
        }
      }
    }
  });
}
