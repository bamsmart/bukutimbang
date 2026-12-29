import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UC-32-T5 Supabase RLS & month-close Edge Function', () {
    test('migration enforces unique (garapan_id, bulan), immutability trigger, and owner/worker isolation', () {
      final sql = File(
        'supabase/migrations/20261229000020_uc32_points_rls.sql',
      ).readAsStringSync();

      expect(sql, contains('idx_poin_bulanan_garapan_bulan_unique'));
      expect(sql, contains('ON public.poin_bulanan (garapan_id, bulan)'));
      expect(sql, contains('trg_jaga_poin_bulanan_tetap'));
      expect(sql, contains('DROP POLICY IF EXISTS poin_bulanan_insert'));
      expect(sql, contains('poin_bulanan_select'));
      expect(sql, contains('public.adalah_pemilik_lahan(lahan_id)'));
      expect(sql, contains('public.adalah_penggarap_garapan(garapan_id)'));
      expect(sql, contains('poin_bulanan_owner_update'));
      expect(sql, contains('aturan_bonus_owner_insert'));
    });

    test('tutup-poin-bulanan Edge Function uses idempotent upsert on (garapan_id, bulan)', () {
      final fn = File(
        'supabase/functions/tutup-poin-bulanan/index.ts',
      ).readAsStringSync();

      expect(fn, contains('onConflict: "garapan_id,bulan"'));
      expect(fn, contains('ignoreDuplicates: true'));
      expect(fn, contains('roundHalfUp'));
    });
  });
}
