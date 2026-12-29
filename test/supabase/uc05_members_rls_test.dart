import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-05-T6 & T7: RLS and PowerSync sync rules isolate anggota & undangan and revoke unlinked accounts', () {
    final sql = File(
      'supabase/migrations/20261228000003_uc05_members_rls.sql',
    ).readAsStringSync();
    final syncYaml = File('powersync/sync-rules.yaml').readAsStringSync();

    // Members are strictly scoped by business owner (or linked self account).
    expect(sql, contains('ON public.anggota'));
    expect(sql, contains('public.adalah_pemilik_bisnis(bisnis_id)'));
    expect(sql, contains('akun_id = auth.uid()'));

    // No DELETE policy on anggota or undangan.
    expect(sql, isNot(contains('FOR DELETE')));

    // Invitations are scoped to target owner.
    expect(sql, contains('ON public.undangan'));
    expect(sql, contains('public.adalah_pemilik_target_undangan(jenis, target_id)'));

    // PowerSync sync rules scope both anggota and undangan per business owner.
    expect(syncYaml, contains('FROM anggota WHERE bisnis_id = bucket.bisnis_id'));
    expect(syncYaml, contains('FROM undangan WHERE jenis = \'anggota\' AND target_id = bucket.anggota_id'));
  });
}
