import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-15-T6: RLS migration isolates plot owners and grants multi-plot worker access', () {
    final sql = File(
      'supabase/migrations/20261229000008_uc15_plots_rls.sql',
    ).readAsStringSync();

    // Helper functions.
    expect(sql, contains('CREATE OR REPLACE FUNCTION public.adalah_pemilik_lahan'));
    expect(sql, contains('CREATE OR REPLACE FUNCTION public.adalah_penggarap_lahan'));
    expect(sql, contains('CREATE OR REPLACE FUNCTION public.adalah_penggarap_garapan'));

    // Policies for all UC-15 tables.
    expect(sql, contains('ON public.lahan'));
    expect(sql, contains('ON public.garapan'));
    expect(sql, contains('ON public.aturan_bagi'));
    expect(sql, contains('ON public.kode_lahan'));
    expect(sql, contains('ON public.undangan'));
    expect(sql, contains('ON public.riwayat_perubahan'));

    // Strict owner isolation (pemilik_akun_id = auth.uid()).
    expect(sql, contains('pemilik_akun_id = auth.uid()'));
    // Multi-plot worker access (penggarap_akun_id = auth.uid()).
    expect(sql, contains('penggarap_akun_id = auth.uid()'));
  });

  test('UC-15-T4 & T7: terima-undangan handles worker invites, rejects wrong recipient, issues random kode_lahan', () {
    final ts = File(
      'supabase/functions/terima-undangan/index.ts',
    ).readAsStringSync();

    expect(ts, contains('invite.jenis === "penggarap"'));
    // Rejects invitation meant for another bound worker account (403).
    expect(ts, contains('wrong_recipient'));
    expect(ts, contains('tenancy.penggarap_akun_id !== user.id'));
    // Only updates the single target garapan (does not touch other tenancies, K5).
    expect(ts, contains('.eq("id", invite.target_id)'));
    // Approves share rule and issues random kode_lahan.
    expect(ts, contains('disetujui_penggarap_pada'));
    expect(ts, contains('generateRandomPlotCode'));
    expect(ts, contains('.from("kode_lahan")'));
  });
}
