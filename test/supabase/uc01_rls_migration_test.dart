import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UC-01 RLS migration restricts akun & perangkat to owner and active devices', () {
    final sql = File(
      'supabase/migrations/20261228000001_uc01_account_device_rls.sql',
    ).readAsStringSync();

    expect(sql, contains('CREATE OR REPLACE FUNCTION public.perangkat_aktif'));
    expect(sql, contains('dikeluarkan_pada IS NOT NULL'));

    expect(sql, contains('ON public.akun'));
    expect(sql, contains('id = auth.uid()'));
    expect(sql, contains('ON public.perangkat'));
    expect(sql, contains('akun_id = auth.uid()'));
    expect(sql, contains('public.perangkat_pemanggil_aktif()'));
  });
}
