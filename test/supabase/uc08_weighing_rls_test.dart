import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-08-T8: RLS and PowerSync sync rules isolate weighing tables per business', () {
    final sql = File(
      'supabase/migrations/20261229000003_uc08_weighing_rls.sql',
    ).readAsStringSync();
    final syncYaml = File('powersync/sync-rules.yaml').readAsStringSync();

    for (final table in [
      'sesi_timbang',
      'nota',
      'timbangan',
      'potongan_timbangan',
    ]) {
      expect(sql, contains('ON public.$table'));
      expect(syncYaml, contains('FROM $table WHERE bisnis_id = bucket.bisnis_id'));
    }

    expect(sql, contains("status = 'draf'"));

    final plotOwnerSection = syncYaml.split('plot_owner:').last;
    expect(plotOwnerSection, isNot(contains('FROM nota ')));
    expect(plotOwnerSection, isNot(contains('FROM timbangan')));
    expect(plotOwnerSection, isNot(contains('FROM potongan_timbangan')));
  });
}
