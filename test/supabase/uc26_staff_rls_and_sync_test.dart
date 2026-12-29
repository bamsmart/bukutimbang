import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-26-T1 & K1: staff RLS enforces read-only harga & UC-07 deduction flag', () {
    final sql = File(
      'supabase/migrations/20261229000017_uc26_staff_rls.sql',
    ).readAsStringSync();

    // Helper functions for active staff and 7-day device sync freshness.
    expect(sql, contains('CREATE OR REPLACE FUNCTION public.adalah_petugas_aktif'));
    expect(
      sql,
      contains('CREATE OR REPLACE FUNCTION public.perangkat_petugas_masih_segar'),
    );
    expect(sql, contains("interval '7 days'"));

    // K1: Staff has SELECT on harga, but NEVER INSERT, UPDATE, or DELETE.
    expect(sql, contains('CREATE POLICY harga_select_staff'));
    expect(
      RegExp(
        r'CREATE POLICY \w+ ON public\.harga\s+FOR (INSERT|UPDATE|DELETE)',
        multiLine: true,
      ).hasMatch(sql),
      isFalse,
      reason: 'Staff must never have INSERT/UPDATE/DELETE policy on harga (K1)',
    );

    // Same read-only rule for aturan_potongan, bisnis, tempat, kualitas.
    expect(sql, contains('CREATE POLICY aturan_potongan_select_staff'));
    expect(sql, contains('CREATE POLICY bisnis_select_staff'));
    expect(sql, contains('CREATE POLICY tempat_select_staff'));
    expect(sql, contains('CREATE POLICY kualitas_select_staff'));

    // Staff can only override deduction when bisnis.boleh_ubah_potongan = 1.
    expect(sql, contains('CREATE POLICY potongan_timbangan_insert_staff'));
    expect(sql, contains('b.boleh_ubah_potongan = 1'));

    // Staff buku_kas insert restricted strictly to nilai_panen.
    expect(sql, contains('CREATE POLICY buku_kas_insert_nilai_panen_staff'));
    expect(sql, contains("jenis = 'nilai_panen'"));

    // Owner can invite staff (`jenis = 'petugas'`).
    expect(sql, contains('CREATE POLICY undangan_owner_staff_all'));
    expect(sql, contains("jenis = 'petugas'"));
  });

  test('UC-26-T1: PowerSync business_staff excludes factory sales/profit tables', () {
    final yaml = File('powersync/sync-rules.yaml').readAsStringSync();
    expect(yaml, contains('business_staff:'));
    expect(yaml, contains("peran = 'petugas'"));
    expect(yaml, contains('business_staff_invitations:'));

    final lines = yaml.split('\n');
    final buf = StringBuffer();
    var inBucket = false;
    for (final line in lines) {
      if (line.startsWith('  business_staff:')) {
        inBucket = true;
        continue;
      }
      if (inBucket && RegExp(r'^  [a-z_]+:').hasMatch(line)) break;
      if (inBucket) buf.writeln(line);
    }
    final staffSection = buf.toString();

    expect(staffSection, contains('FROM nota'));
    expect(staffSection, contains('FROM timbangan'));
    expect(staffSection, contains('FROM harga'));
    expect(staffSection, isNot(contains('FROM penjualan')));
    expect(staffSection, isNot(contains('FROM penjualan_sesi')));
    expect(staffSection, isNot(contains('FROM biaya_usaha')));
  });

  test('UC-26-T2: terima-undangan Edge Function handles petugas invitations', () {
    final fn = File('supabase/functions/terima-undangan/index.ts').readAsStringSync();
    expect(fn, contains('invite.jenis === "petugas"'));
    expect(fn, contains('from("peran_pengguna")'));
    expect(fn, contains('peran: "petugas"'));
  });
}
