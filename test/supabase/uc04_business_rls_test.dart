import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-04-T5: RLS and PowerSync sync rules isolate business tables per owner', () {
    final sql = File(
      'supabase/migrations/20261228000002_uc04_business_rls.sql',
    ).readAsStringSync();
    final syncYaml = File('powersync/sync-rules.yaml').readAsStringSync();

    expect(sql, contains('CREATE OR REPLACE FUNCTION public.adalah_pemilik_bisnis'));
    expect(sql, contains('pemilik_akun_id = auth.uid()'));

    for (final table in [
      'bisnis',
      'tempat',
      'kualitas',
      'peran_pengguna',
      'riwayat_perubahan',
    ]) {
      expect(sql, contains('ON public.$table'), reason: 'Missing RLS on $table');
      expect(
        syncYaml,
        contains('FROM $table'),
        reason: 'Missing $table in PowerSync sync-rules.yaml',
      );
    }
  });
}
