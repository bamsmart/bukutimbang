import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-27-T4: factory sales & profit tables are strictly owner-only in RLS', () {
    final sql = File(
      'supabase/migrations/20261229000018_uc27_factory_sales.sql',
    ).readAsStringSync();

    for (final table in ['penjualan', 'penjualan_sesi', 'biaya_usaha']) {
      expect(sql, contains('CREATE TABLE public.$table'));
      expect(
        sql,
        contains('ALTER TABLE public.$table ENABLE ROW LEVEL SECURITY;'),
      );
      expect(sql, contains('CREATE POLICY ${table}_owner_all'));
    }

    // Only business owner is permitted — staff, members, owners/workers denied.
    expect(sql, contains('public.adalah_pemilik_bisnis(bisnis_id)'));
    expect(sql, isNot(contains('adalah_petugas_aktif')));
    expect(sql, isNot(contains('adalah_anggota')));
  });

  test('UC-27-T4: PowerSync syncs penjualan/biaya_usaha ONLY to business_owner', () {
    final yaml = File('powersync/sync-rules.yaml').readAsStringSync();

    String extractBucket(String name) {
      final lines = yaml.split('\n');
      final buf = StringBuffer();
      var inBucket = false;
      for (final line in lines) {
        if (line.startsWith('  $name:')) {
          inBucket = true;
          continue;
        }
        if (inBucket && RegExp(r'^  [a-z_]+:').hasMatch(line)) break;
        if (inBucket) buf.writeln(line);
      }
      return buf.toString();
    }

    final ownerBucket = extractBucket('business_owner');
    final staffBucket = extractBucket('business_staff');
    final plotOwnerBucket = extractBucket('plot_owner');
    final plotWorkerBucket = extractBucket('plot_worker');

    for (final table in ['penjualan', 'penjualan_sesi', 'biaya_usaha']) {
      expect(ownerBucket, contains('FROM $table'));
      expect(staffBucket, isNot(contains('FROM $table')));
      expect(plotOwnerBucket, isNot(contains('FROM $table')));
      expect(plotWorkerBucket, isNot(contains('FROM $table')));
    }
  });
}
