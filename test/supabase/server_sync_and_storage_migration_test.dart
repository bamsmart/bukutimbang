import 'dart:io';

import 'package:bukutimbang/core/db/schema.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final addedTablesSql = File(
    'supabase/migrations/20261231000025_uc22_uc35_uc36_expense_controls.sql',
  ).readAsStringSync().split('ALTER PUBLICATION powersync ADD TABLE').last;
  final migrationSql = File(
    'supabase/migrations/20261231000024_complete_server_sync_and_storage.sql',
  ).readAsStringSync();

  test(
    'PUBLICATION powersync includes all 55 synced tables and zero local-only tables',
    () {
      expect(migrationSql, contains('CREATE PUBLICATION powersync'));

      final syncedTables = appSchema.tables
          .where((table) => !table.localOnly)
          .map((table) => table.name)
          .toList();
      final localTables = appSchema.tables
          .where((table) => table.localOnly)
          .map((table) => table.name)
          .toList();

      expect(syncedTables.length, 55);
      for (final table in syncedTables) {
        expect(
          migrationSql.contains("'$table'") ||
              RegExp('public\\.$table[,;]').hasMatch(addedTablesSql),
          isTrue,
          reason: 'PUBLICATION powersync must include synced table $table',
        );
      }
      for (final localTable in localTables) {
        expect(
          migrationSql,
          isNot(contains("'$localTable'")),
          reason: 'Device-only table $localTable must never be in publication',
        );
      }
    },
  );

  test(
    'creates private foto-bukti storage bucket and active-device RLS policies',
    () {
      expect(migrationSql, contains("INSERT INTO storage.buckets"));
      expect(migrationSql, contains("'foto-bukti'"));
      expect(migrationSql, contains('foto_bukti_insert_authenticated'));
      expect(migrationSql, contains('foto_bukti_update_authenticated'));
      expect(migrationSql, contains('foto_bukti_select_authenticated'));
      expect(migrationSql, contains('public.perangkat_pemanggil_aktif()'));
    },
  );

  test(
    'preserves strict role boundaries across multi-device, collector, and worker RLS',
    () {
      // Multi-device registration verifies x-kode-hp and blocks revoked kode_hp.
      expect(migrationSql, contains('CREATE POLICY perangkat_insert_owner'));
      expect(migrationSql, contains('AND p.dikeluarkan_pada IS NOT NULL'));
      expect(migrationSql, contains("->> 'x-kode-hp'"));

      // Collector may INSERT/UPDATE QR-linked nota_lahan & insert ownerShare
      // buku_kas, but NEVER SELECT plot records.
      expect(
        migrationSql,
        contains('CREATE POLICY nota_lahan_update_from_collector'),
      );
      expect(
        migrationSql,
        contains('CREATE POLICY buku_kas_garden_insert_from_collector'),
      );
      expect(
        migrationSql,
        isNot(contains('nota_lahan_select_from_collector')),
      );
      expect(
        migrationSql,
        isNot(contains('buku_kas_garden_select_from_collector')),
      );

      // Worker stop-request updates cannot mutate immutable tenancy terms.
      expect(migrationSql, contains('CREATE POLICY garapan_update_worker'));
      expect(
        migrationSql,
        contains('CREATE OR REPLACE FUNCTION public.jaga_kolom_garapan_penggarap()'),
      );

      // Missing client-write policies are present.
      expect(
        migrationSql,
        contains('CREATE POLICY pemberitahuan_insert_actor'),
      );
      expect(
        migrationSql,
        contains('CREATE POLICY nota_luar_update_owner_or_worker'),
      );
      expect(
        migrationSql,
        contains('CREATE POLICY pengecualian_poin_update_owner'),
      );
      expect(
        migrationSql,
        contains('CREATE POLICY rekening_pemilik_update_owner_only'),
      );
      expect(
        migrationSql,
        contains('CREATE POLICY riwayat_perubahan_plot_worker_insert'),
      );
      expect(
        migrationSql,
        contains('CREATE POLICY tanggapan_nota_insert_owner'),
      );
    },
  );
}
