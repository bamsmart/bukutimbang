import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UC-33-T6/T7 & UC-34-T3 Supabase RLS, Sync Rules, and Daily Expiry Job', () {
    test('migration isolates plot kasbon & collector kasbon, guards role transitions, and keeps foto_kesepakatan append-only', () {
      final sql = File(
        'supabase/migrations/20261229000021_uc33_uc34_kasbon_rls.sql',
      ).readAsStringSync();

      expect(sql, contains('trg_jaga_transisi_kasbon'));
      expect(sql, contains("pihak = 'pemilik_lahan'"));
      expect(sql, contains("pihak = 'pengepul'"));
      expect(sql, contains('public.adalah_pemilik_lahan(lahan_id)'));
      expect(sql, contains('public.adalah_penggarap_garapan(garapan_id)'));
      expect(sql, contains('public.adalah_pemilik_bisnis(bisnis_id)'));
      expect(sql, contains('public.adalah_anggota_kasbon(anggota_id)'));

      // Append-only foto_kesepakatan (NO UPDATE, NO DELETE policies!)
      expect(sql, contains('DROP POLICY IF EXISTS foto_kesepakatan_update'));
      expect(sql, contains('DROP POLICY IF EXISTS foto_kesepakatan_delete'));
      expect(sql, contains('CREATE POLICY foto_kesepakatan_select'));
      expect(sql, contains('CREATE POLICY foto_kesepakatan_insert'));
      expect(sql, isNot(contains('CREATE POLICY foto_kesepakatan_update')));
      expect(sql, isNot(contains('CREATE POLICY foto_kesepakatan_delete')));
    });

    test('PowerSync sync rules isolate plot kasbon from collectors and collector kasbon from plot owners', () {
      final yaml = File('powersync/sync-rules.yaml').readAsStringSync();

      expect(
        yaml,
        contains("SELECT * FROM kasbon WHERE bisnis_id = bucket.bisnis_id AND pihak = 'pengepul'"),
      );
      expect(
        yaml,
        contains('SELECT * FROM foto_kesepakatan WHERE bisnis_id = bucket.bisnis_id AND lahan_id IS NULL'),
      );
      expect(
        yaml,
        contains("SELECT * FROM kasbon WHERE lahan_id = bucket.lahan_id AND pihak = 'pemilik_lahan'"),
      );
      expect(
        yaml,
        contains('SELECT * FROM foto_kesepakatan WHERE lahan_id = bucket.lahan_id AND bisnis_id IS NULL'),
      );
    });

    test('cek-kasbon Edge Function reminds at day 2 without money amounts and expires at day 7', () {
      final fn = File(
        'supabase/functions/cek-kasbon/index.ts',
      ).readAsStringSync();

      expect(fn, contains('REMINDER_DAYS = 2'));
      expect(fn, contains('EXPIRE_DAYS = 7'));
      expect(fn, contains('status: "kedaluwarsa"'));
      expect(fn, isNot(contains('jumlah_diminta')));
      expect(fn, isNot(contains('jumlah_disetujui')));
    });
  });
}
