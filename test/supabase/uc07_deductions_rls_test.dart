import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-07-T6: RLS and PowerSync sync rules restrict aturan_potongan to business owner', () {
    final sql = File(
      'supabase/migrations/20261229000002_uc07_deductions_rls.sql',
    ).readAsStringSync();
    final syncYaml = File('powersync/sync-rules.yaml').readAsStringSync();

    expect(sql, contains('ON public.aturan_potongan'));
    expect(sql, contains('public.adalah_pemilik_bisnis(bisnis_id)'));
    expect(sql, contains('nilai >= 0'));
    expect(sql, isNot(contains('FOR DELETE')));

    expect(
      syncYaml,
      contains('FROM aturan_potongan WHERE bisnis_id = bucket.bisnis_id'),
    );
    final plotOwnerSection = syncYaml.split('plot_owner:').last;
    expect(plotOwnerSection, isNot(contains('FROM aturan_potongan')));
  });
}
