import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UC-05-T4 terima-undangan Edge Function', () {
    test('hashes token with SHA-256 and enforces valid, expired (410), and used-twice (409) paths', () {
      final ts = File(
        'supabase/functions/terima-undangan/index.ts',
      ).readAsStringSync();

      // Never queries raw token; hashes presented token with SHA-256.
      expect(ts, contains('crypto.subtle.digest("SHA-256"'));
      expect(ts, contains('.eq("token_hash", tokenHash)'));

      // Verifies JWT on POST confirmation.
      expect(ts, contains('userClient.auth.getUser()'));
      expect(ts, contains('status: "unauthorized"'));

      // K3: Single-use enforcement (already used -> 409, atomic IS NULL update).
      expect(ts, contains('invite.diterima_pada !== null'));
      expect(ts, contains('status: "used"'));
      expect(ts, contains('409'));
      expect(ts, contains('.is("diterima_pada", null)'));

      // Expired invitation -> 410.
      expect(ts, contains('new Date(invite.kedaluwarsa_pada) <= now'));
      expect(ts, contains('status: "expired"'));
      expect(ts, contains('410'));

      // K2: Valid confirmation links `akun_id` and sets `status_undangan = "aktif"`.
      expect(ts, contains('.from("anggota")'));
      expect(ts, contains('akun_id: user.id'));
      expect(ts, contains('status_undangan: "aktif"'));
      expect(ts, contains('status: "accepted"'));
    });
  });

  group('UC-05-T5 web_nota/undangan.html confirmation page', () {
    test('shows the worker the share before agreeing (UC-15 K3)', () {
      final html = File('web_nota/undangan.html').readAsStringSync();
      expect(html, contains('penggarap'));
      expect(html, contains('petugas'));
      expect(html, contains('pengaturan.js'));
    });

    test('works without an account token and ignores stopped tenancies', () {
      final config = File('supabase/config.toml').readAsStringSync();
      for (final name in [
        'baca-nota',
        'tanggapi-nota',
        'terima-undangan',
        'pembenaran-nota-luar',
      ]) {
        expect(config, contains('[functions.$name]\nverify_jwt = false'));
      }
      final ts = File(
        'supabase/functions/terima-undangan/index.ts',
      ).readAsStringSync();
      expect(ts, contains('.in("status", ["menunggu", "aktif"])'));
    });

    test('is mobile-responsive for 360px screens and handles valid, expired, and used states', () {
      final html = File('web_nota/undangan.html').readAsStringSync();

      // Responsive 360px viewport and overflow protection.
      expect(html, contains('width=device-width, initial-scale=1.0'));
      expect(html, contains('box-sizing: border-box'));
      expect(html, contains('overflow-x: hidden'));
      expect(html, contains('min-height: 58px'));

      // Calls terima-undangan Edge Function and handles all states in Indonesian.
      expect(html, contains('/terima-undangan'));
      expect(html, contains('Konfirmasi'));
      expect(html, contains('AKTIF'));
      expect(html, contains('kedaluwarsa'));
      expect(html, contains('sudah dipakai'));
    });
  });
}
