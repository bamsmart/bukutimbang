import 'dart:io';

import 'package:bukutimbang/features/monitoring/domain/yield_monitoring.dart';
import 'package:bukutimbang/features/owner_reports/domain/net_income.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UC-31: Owner web access for iPhone (Safari)', () {
    test('K1: Edge Function uses identical R8/R9/R11/R12 integer formulas as Android', () {
      final ts = File('supabase/functions/halaman-pemilik/index.ts')
          .readAsStringSync();

      // Exact half-up integer rounding matching Android `roundHalfUp`
      expect(ts, contains('Math.trunc((2 * n + d) / (2 * d))'));
      expect(ts, contains('export function ownerPortionRupiahR8'));
      expect(ts, contains('export function calculateOwnerNetIncomeR9'));
      expect(ts, contains('export function calculateAchievementPercent'));

      // Verify Android reference calculation for K1 example (Rp22.670.000) & achievement %
      final androidNet = calculateOwnerNetIncomeR9(
        ownerIncomeRupiah: 27720000,
        expenses: const [
          NetIncomeExpenseInput(amountRupiah: 4800000, ownerPortionBp: 10000),
          NetIncomeExpenseInput(amountRupiah: 250000, ownerPortionBp: 10000),
        ],
      );
      expect(androidNet.netIncomeRupiah, 22670000);
      expect(
        calculateAchievement(actualGram: 149000, fairGram: 330000)
            .achievementPercent,
        45,
      );

      // Strict plot-owner scoping: never reads collector `nota` or `timbangan`
      expect(ts, contains('.eq("pemilik_akun_id", ownerId)'));
      expect(ts, contains('.eq("buku", "penggarap_pemilik")'));
      expect(ts, isNot(contains('.from("nota")')));
      expect(ts, isNot(contains('.from("timbangan")')));
      // Supports signed photo URLs and remittance confirmation
      expect(ts, contains('createSignedUrl'));
      expect(ts, contains('action !== "konfirmasi_setoran"'));
      expect(ts, contains('jenis: "setoran_diterima"'));
      expect(ts, contains('jenis: "bayar_pinjaman"'));
    });

    test('UC-31-T3: web_nota/pemilik.html is Safari iPhone friendly with login, photos, and confirmation', () {
      final html = File('web_nota/pemilik.html').readAsStringSync();

      expect(html, contains('viewport-fit=cover'));
      expect(html, contains('-webkit-text-size-adjust: 100%'));
      expect(html, contains('env(safe-area-inset-top)'));
      expect(html, contains('min-height: 56px'));
      expect(html, contains('/functions/v1/halaman-pemilik'));
      expect(html, contains('Masuk dengan Google'));
      expect(html, contains('Konfirmasi uang diterima'));
      expect(html, contains('Foto nota'));
      expect(html, contains('Foto bukti transfer'));
      expect(html, contains('fitur menimbang hanya di aplikasi Android'));
    });
  });
}
