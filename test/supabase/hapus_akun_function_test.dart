import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'UC-03-T2: hapus-akun Edge Function authenticates owner, clears phone, preserves nota',
    () {
      final ts = File('supabase/functions/hapus-akun/index.ts').readAsStringSync();

      // Verifies JWT caller identity rather than trusting client-provided ID.
      expect(ts, contains('userClient.auth.getUser()'));
      expect(ts, contains('status: 401'));

      // Anonymizes `akun` and clears phone number on `anggota`.
      expect(ts, contains('.from("akun")'));
      expect(ts, contains('dihapus_pada: nowIso'));
      expect(ts, contains('.from("anggota")'));
      expect(ts, contains('nomor_wa: null'));

      // Never deletes `nota` rows.
      expect(ts, isNot(contains('.from("nota")')));

      // Closes Supabase Auth user.
      expect(ts, contains('adminClient.auth.admin.deleteUser'));
    },
  );
}
