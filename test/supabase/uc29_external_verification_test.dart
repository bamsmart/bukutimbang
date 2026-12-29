import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UC-29-T1 & T2: RLS, PowerSync isolation (K2), Edge Function & Web', () {
    test('migration enforces owner-only RLS on tautan_pembenaran and phone approval trigger', () {
      final sql = File(
        'supabase/migrations/20261229000019_uc29_external_verification.sql',
      ).readAsStringSync();

      expect(sql, contains('CREATE TABLE public.tautan_pembenaran'));
      expect(
        sql,
        contains('ALTER TABLE public.tautan_pembenaran ENABLE ROW LEVEL SECURITY'),
      );
      expect(sql, contains('CREATE POLICY tautan_pembenaran_owner_select'));
      expect(sql, contains('CREATE POLICY tautan_pembenaran_owner_insert'));
      expect(sql, contains('public.adalah_pemilik_lahan(lahan_id)'));
      expect(
        sql,
        contains('CREATE TRIGGER trg_cek_setuju_nomor_pengepul_pemilik'),
      );
      expect(sql, contains("NEW.kolom = 'nomor_pengepul_disetujui'"));
    });

    test('K2: PowerSync sync rules NEVER sync tautan_pembenaran to workers', () {
      final yaml = File('powersync/sync-rules.yaml').readAsStringSync();
      expect(yaml, isNot(contains('tautan_pembenaran')));
    });

    test('Edge Function pembenaran-nota-luar handles valid, expired, revoked, reused, benar (K1) and salah', () {
      final ts = File(
        'supabase/functions/pembenaran-nota-luar/index.ts',
      ).readAsStringSync();

      expect(ts, contains('SHA-256'));
      expect(ts, contains('status: "valid"'));
      expect(ts, contains('status: "revoked"'));
      expect(ts, contains('status: "expired"'));
      expect(ts, contains('status: "used"'));
      expect(ts, contains('.is("dipakai_pada", null)'));
      expect(ts, contains('label_sumber: "dibenarkan_pengepul"'));
      expect(ts, contains('jenis: "sanggahan_pengepul_luar"'));
      expect(ts, contains('409'));
      expect(ts, contains('410'));
    });

    test('static web page pembenaran.html provides Benar/Salah flow and correction fields', () {
      final html = File('web_nota/pembenaran.html').readAsStringSync();

      expect(html, contains('Pembenaran Nota Kertas'));
      expect(html, contains('/functions/v1/pembenaran-nota-luar'));
      expect(html, contains('id="btn-benar"'));
      expect(html, contains('id="btn-salah-toggle"'));
      expect(html, contains('id="koreksi-kg"'));
      expect(html, contains('id="koreksi-harga"'));
      expect(html, contains('id="koreksi-total"'));
      expect(html, contains('Dibenarkan pengepul'));
    });
  });
}
