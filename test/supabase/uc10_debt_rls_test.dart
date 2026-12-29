import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-10-T5: buku_kas and foto_kesepakatan are append-only and isolated from plot owners', () {
    final uc09Sql = File(
      'supabase/migrations/20261229000004_uc09_receipt_immutability_and_rls.sql',
    ).readAsStringSync();
    final uc10Sql = File(
      'supabase/migrations/20261229000005_uc10_debt_rls.sql',
    ).readAsStringSync();
    final syncYaml = File('powersync/sync-rules.yaml').readAsStringSync();

    // Append-only triggers reject UPDATE and DELETE on buku_kas & foto_kesepakatan.
    expect(uc09Sql, contains('BEFORE UPDATE OR DELETE ON public.buku_kas'));
    expect(
      uc10Sql,
      contains('BEFORE UPDATE OR DELETE ON public.foto_kesepakatan'),
    );

    // Double reversal prevented at DB level via unique partial index on membalik_id.
    expect(uc10Sql, contains('CREATE UNIQUE INDEX IF NOT EXISTS idx_buku_kas_membalik_unik'));
    expect(uc10Sql, contains('ON public.buku_kas (membalik_id)'));

    // Collector policies are SELECT and INSERT only (no UPDATE/DELETE policies).
    expect(uc10Sql, contains('CREATE POLICY buku_kas_collector_select'));
    expect(uc10Sql, contains('CREATE POLICY buku_kas_collector_insert'));
    expect(uc10Sql, isNot(contains('FOR UPDATE\n  ON public.buku_kas')));
    expect(uc10Sql, isNot(contains('FOR DELETE\n  ON public.buku_kas')));
    expect(uc10Sql, contains("buku = 'pengepul_anggota'"));

    expect(uc10Sql, contains('CREATE POLICY foto_kesepakatan_collector_select'));
    expect(uc10Sql, contains('CREATE POLICY foto_kesepakatan_collector_insert'));
    expect(uc10Sql, contains('lahan_id IS NULL'));

    // PowerSync sync rules ensure plot owner NEVER receives `pengepul_anggota`
    // rows or collector `foto_kesepakatan`.
    final plotOwnerSection = syncYaml.split('plot_owner:').last.split('plot_worker:').first;
    expect(plotOwnerSection, contains("buku = 'penggarap_pemilik'"));
    expect(plotOwnerSection, isNot(contains('pengepul_anggota')));
    expect(
      plotOwnerSection,
      contains('FROM foto_kesepakatan WHERE lahan_id = bucket.lahan_id AND bisnis_id IS NULL'),
    );
  });
}
