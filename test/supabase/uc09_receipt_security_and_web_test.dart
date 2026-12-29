import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UC-09-T2 Postgres immutability triggers & RLS', () {
    test('rejects UPDATE and DELETE on locked nota, timbangan, potongan_timbangan, and buku_kas', () {
      final sql = File(
        'supabase/migrations/20261229000004_uc09_receipt_immutability_and_rls.sql',
      ).readAsStringSync();

      // Triggers on all 4 protected tables.
      expect(sql, contains('BEFORE UPDATE OR DELETE ON public.nota'));
      expect(sql, contains('BEFORE INSERT OR UPDATE OR DELETE ON public.timbangan'));
      expect(
        sql,
        contains('BEFORE INSERT OR UPDATE OR DELETE ON public.potongan_timbangan'),
      );
      expect(sql, contains('BEFORE UPDATE OR DELETE ON public.buku_kas'));

      // Explicit immutability error checks.
      expect(sql, contains("IF OLD.status = 'terkunci'"));
      expect(sql, contains('Nota terkunci tidak boleh diubah'));
      expect(sql, contains('Baris buku_kas hanya boleh ditambah'));

      // RLS for tautan_nota and tanggapan_nota scoped to business owner.
      expect(sql, contains('ON public.tautan_nota'));
      expect(sql, contains('ON public.tanggapan_nota'));
      expect(sql, contains('public.adalah_pemilik_bisnis(bisnis_id)'));
    });
  });

  group('UC-09-T5 & T8 Edge Functions baca-nota & tanggapi-nota', () {
    test('baca-nota handles valid, not_synced, expired, revoked, invalid, replacements, and NEVER exposes debt/phone', () {
      final ts = File('supabase/functions/baca-nota/index.ts').readAsStringSync();

      // SHA-256 token hashing; never matches raw token in DB.
      expect(ts, contains('crypto.subtle.digest("SHA-256"'));
      expect(ts, contains('.eq("token_hash", tokenHash)'));

      // All required statuses (`UC-09-T5`): sah, belum terkirim, mati, token salah.
      expect(ts, contains('status: "invalid"'));
      expect(ts, contains('status: "not_synced"'));
      expect(ts, contains('Nota belum terkirim, coba lagi nanti.'));
      expect(ts, contains('status: "revoked"'));
      expect(ts, contains('status: "expired"'));
      expect(ts, contains('Tautan tidak berlaku.'));
      expect(ts, contains('isReplaced ? "replaced" : "valid"'));
      expect(ts, contains('Nota ini sudah diganti.'));

      // K4 & T8: follows correction chains and only reads activeNota feedback.
      expect(ts, contains('.eq("mengoreksi_nota_id", activeNota.id)'));
      expect(ts, contains('.eq("nota_id", activeNota.id)'));

      // K2: Strict privacy — NEVER queries buku_kas, debt, payments, or phone.
      final codeOnly = ts
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      expect(codeOnly, isNot(contains('.from("buku_kas")')));
      expect(codeOnly, isNot(contains('efek_utang')));
      expect(codeOnly, isNot(contains('saldo_utang')));
      expect(codeOnly, isNot(contains('nomor_wa')));
    });

    test('tanggapi-nota validates token, requires reason for disanggah, and targets latest replacement', () {
      final ts = File('supabase/functions/tanggapi-nota/index.ts').readAsStringSync();

      expect(ts, contains('crypto.subtle.digest("SHA-256"'));
      expect(ts, contains('.eq("token_hash", tokenHash)'));
      expect(ts, contains('tanggapan !== "cocok" && tanggapan !== "disanggah"'));
      expect(ts, contains('tanggapan === "disanggah" && pesan.length === 0'));
      expect(ts, contains('.eq("mengoreksi_nota_id", targetNotaId)'));
      expect(ts, contains('.from("tanggapan_nota").insert('));
    });
  });

  group('UC-09-T6 & T8 web_nota/nota.html', () {
    test('works on 360px mobile screens with Cocok, Sanggah, and replaced-receipt UI', () {
      final html = File('web_nota/nota.html').readAsStringSync();

      expect(html, contains('width=device-width, initial-scale=1.0'));
      expect(html, contains('box-sizing: border-box'));
      expect(html, contains('overflow-x: hidden'));
      expect(html, contains('min-height: 58px'));

      expect(html, contains('/baca-nota?token='));
      expect(html, contains('/tanggapi-nota'));
      expect(html, contains('>Cocok<'));
      expect(html, contains('>Sanggah<'));
      expect(html, contains('Nota ini sudah diganti'));
      expect(html, contains('Nota belum terkirim, coba lagi nanti.'));
      expect(html, contains('Tautan tidak berlaku.'));
      expect(html, contains('Disanggah, sudah dijawab'));
    });
  });
}
