import 'dart:io';

import 'package:bukutimbang/core/db/schema.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Supabase migrations define all synced tables with RLS enabled',
    () {
      final initialSql = File(
        'supabase/migrations/20261228000000_initial_schema.sql',
      ).readAsStringSync();
      final uc27Sql = File(
        'supabase/migrations/20261229000018_uc27_factory_sales.sql',
      ).readAsStringSync();
      final uc22Sql = File(
        'supabase/migrations/20261231000028_uc22_uc35_uc36_expense_controls.sql',
      ).readAsStringSync();
      final clientUploadSql = File(
        'supabase/migrations/20261231000026_fix_rejected_client_uploads.sql',
      ).readAsStringSync();
      final allSchemaSql = '$initialSql\n$uc27Sql\n$uc22Sql\n$clientUploadSql';

      final syncedTables = appSchema.tables
          .where((table) => !table.localOnly)
          .toList();
      final localTables = appSchema.tables
          .where((table) => table.localOnly)
          .toList();

      expect(syncedTables.length, 55);
      expect(localTables.length, 2);

      for (final table in syncedTables) {
        final createRegex = RegExp(
          'CREATE TABLE public\\.${table.name}\\s*\\(([^;]+)\\);',
        );
        final match = createRegex.firstMatch(allSchemaSql);
        expect(
          match,
          isNotNull,
          reason: 'Missing CREATE TABLE public.${table.name}',
        );

        final addedColumns = RegExp(
          'ALTER TABLE public\\.${table.name}\\s+([^;]*ADD COLUMN[^;]+);',
        ).allMatches(allSchemaSql).map((m) => m.group(1)).join('\n');
        final body = '${match!.group(1)!}\n$addedColumns';
        expect(
          body,
          contains('diterima_server_pada timestamptz NOT NULL DEFAULT now()'),
          reason: 'Missing diterima_server_pada on ${table.name}',
        );

        for (final column in table.columns) {
          expect(
            RegExp('\\b${column.name}\\b').hasMatch(body),
            isTrue,
            reason: 'Missing column ${table.name}.${column.name} in SQL',
          );
        }

        expect(
          allSchemaSql,
          contains('ALTER TABLE public.${table.name} ENABLE ROW LEVEL SECURITY;'),
          reason: 'Missing ENABLE ROW LEVEL SECURITY on ${table.name}',
        );
      }

      for (final localTable in localTables) {
        expect(
          allSchemaSql,
          isNot(contains('CREATE TABLE public.${localTable.name}')),
          reason: 'Device-only table ${localTable.name} must not be on server',
        );
      }

      // Deny-all default: no permissive RLS policies in initial migration.
      expect(
        RegExp(r'\bCREATE POLICY\b', caseSensitive: false).hasMatch(initialSql),
        isFalse,
      );
    },
  );
}
