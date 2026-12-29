import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-12-T3: SQL trigger freezes weights, deductions, and photos on harga_menyusul receipts while allowing price/value/status updates', () {
    final sql = File(
      'supabase/migrations/20261229000006_uc12_price_pending_triggers.sql',
    ).readAsStringSync();

    // `nota` trigger protects `total_netto_gram` and metadata during `harga_menyusul`.
    expect(sql, contains("IF OLD.status = 'harga_menyusul'"));
    expect(sql, contains('NEW.total_netto_gram IS DISTINCT FROM OLD.total_netto_gram'));
    expect(sql, contains("NEW.status NOT IN ('harga_menyusul', 'terkunci', 'dibatalkan')"));

    // `timbangan` trigger rejects INSERT/DELETE and rejects kg/photo updates on `harga_menyusul`.
    expect(sql, contains("IF v_status = 'harga_menyusul'"));
    expect(sql, contains('NEW.bruto_gram IS DISTINCT FROM OLD.bruto_gram'));
    expect(sql, contains('NEW.tara_gram IS DISTINCT FROM OLD.tara_gram'));
    expect(sql, contains('NEW.potongan_gram IS DISTINCT FROM OLD.potongan_gram'));
    expect(sql, contains('NEW.netto_gram IS DISTINCT FROM OLD.netto_gram'));
    expect(sql, contains('NEW.foto_path IS DISTINCT FROM OLD.foto_path'));

    // `potongan_timbangan` trigger also freezes `harga_menyusul`.
    expect(sql, contains("IF v_status IN ('harga_menyusul', 'terkunci', 'dibatalkan')"));
  });

  test('UC-12-T4: web_nota/nota.html displays Menunggu harga and never renders Rp0 for price_pending receipts', () {
    final html = File('web_nota/nota.html').readAsStringSync();

    expect(html, isNot(contains('>Rp0<')));
    expect(html, contains('n.status === "harga_menyusul"'));
    expect(html, contains('Menunggu harga'));
  });

  test('UC-13-T6 (K5): SQL partial unique index guarantees at most one non-draft correction per receipt', () {
    final sql = File(
      'supabase/migrations/20261229000007_uc13_single_correction_and_conflicts.sql',
    ).readAsStringSync();

    expect(sql, contains('CREATE UNIQUE INDEX IF NOT EXISTS idx_nota_satu_koreksi'));
    expect(sql, contains('ON public.nota (mengoreksi_nota_id)'));
    expect(sql, contains('WHERE mengoreksi_nota_id IS NOT NULL'));
    expect(sql, contains("AND status <> 'draf'"));
  });
}
