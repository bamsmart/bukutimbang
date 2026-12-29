import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-06-T4: RLS and PowerSync sync rules restrict harga strictly to business owner', () {
    final sql = File(
      'supabase/migrations/20261229000001_uc06_prices_rls.sql',
    ).readAsStringSync();
    final syncYaml = File('powersync/sync-rules.yaml').readAsStringSync();

    expect(sql, contains('ON public.harga'));
    expect(sql, contains('public.adalah_pemilik_bisnis(bisnis_id)'));
    expect(sql, contains('harga_per_kg > 0'));
    expect(sql, isNot(contains('FOR DELETE')));

    // Synced only in business_owner bucket, never to plot_owner or plot_worker.
    expect(syncYaml, contains('FROM harga WHERE bisnis_id = bucket.bisnis_id'));
    final plotOwnerSection = syncYaml.split('plot_owner:').last;
    expect(plotOwnerSection, isNot(contains('FROM harga')));
  });
}
