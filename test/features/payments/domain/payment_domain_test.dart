import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/calculation_examples.dart';

void main() {
  group('UC-11-T1 HitungBayar R6 & R7', () {
    test('passes every R6_batas_potong_utang example in docs/contoh-hitungan.json', () {
      final examples = CalculationExamples.load().group('R6_batas_potong_utang');
      expect(examples, isNotEmpty);

      for (final example in examples) {
        final input = Map<String, dynamic>.from(example['masukan'] as Map);
        final expected = Map<String, dynamic>.from(example['hasil'] as Map);

        final actual = HitungBayar.batasPotongUtang(
          sisaUtang: input['sisa_utang'] as int,
          sisaTagihan: input['sisa_tagihan'] as int,
          totalNilai: input['total_nilai'] as int,
          jumlahBagianPemilik: input['jumlah_bagian_pemilik'] as int,
        );

        expect(actual, expected['batas'] as int, reason: 'Failed for $input');
      }
    });

    test('clamps R6 debt deduction limit at 0 when inputs are zero or negative', () {
      expect(
        HitungBayar.batasPotongUtang(
          sisaUtang: 0,
          sisaTagihan: 1330000,
          totalNilai: 1330000,
          jumlahBagianPemilik: 0,
        ),
        0,
      );
      expect(
        HitungBayar.batasPotongUtang(
          sisaUtang: 500000,
          sisaTagihan: 1330000,
          totalNilai: 1330000,
          jumlahBagianPemilik: 1330000,
        ),
        0,
      );
    });

    test('derives all four R7 payment statuses accurately', () {
      expect(
        HitungBayar.statusBayar(sisa: 1330000, adaPembayaran: false),
        ReceiptPaymentStatus.unpaid,
      );
      expect(
        HitungBayar.statusBayar(sisa: 200000, adaPembayaran: true),
        ReceiptPaymentStatus.partial,
      );
      expect(
        HitungBayar.statusBayar(sisa: 0, adaPembayaran: true),
        ReceiptPaymentStatus.paid,
      );
      expect(
        HitungBayar.statusBayar(sisa: -100000, adaPembayaran: true),
        ReceiptPaymentStatus.overpaid,
      );
    });

    test('rejects rounding above Rp1.000 and debt deduction above R6', () {
      expect(
        () => HitungBayar.rencanakanBayarSatuNota(
          sisaTagihan: 1000500,
          totalNilai: 1000500,
          sisaUtang: 0,
          saldoTitipan: 0,
          bayarTunai: 999000,
          pembulatanTurun: 1500,
        ),
        throwsArgumentError,
      );

      expect(
        () => HitungBayar.rencanakanBayarSatuNota(
          sisaTagihan: 1330000,
          totalNilai: 1330000,
          sisaUtang: 1000000,
          saldoTitipan: 0,
          jumlahBagianPemilik: 665000,
          potongUtang: 700000,
          bayarTunai: 630000,
        ),
        throwsA(isA<DebtDeductionLimitExceededException>()),
      );
    });

    test('detects duplicate payment only when sisa < 0 and >= 2 distinct kode_hp', () {
      const groupA = PaymentGroupSummary(
        groupId: 'g1',
        deviceCode: 'HP01',
        createdAt: '2026-12-28T08:00:00Z',
        primarySource: LedgerSource.cash,
        cashOrTransferRupiah: 1000000,
        debtDeductionRupiah: 0,
        depositUsedRupiah: 0,
        roundingDownRupiah: 0,
        roundingUpRupiah: 0,
        isCancelled: false,
        rowIds: ['r1'],
      );
      const groupB = PaymentGroupSummary(
        groupId: 'g2',
        deviceCode: 'HP02',
        createdAt: '2026-12-28T08:05:00Z',
        primarySource: LedgerSource.cash,
        cashOrTransferRupiah: 1000000,
        debtDeductionRupiah: 0,
        depositUsedRupiah: 0,
        roundingDownRupiah: 0,
        roundingUpRupiah: 0,
        isCancelled: false,
        rowIds: ['r2'],
      );

      // Same device overpaid -> not flagged as 2-device duplicate.
      expect(
        HitungBayar.deteksiBayarGanda(
          receiptId: 'n1',
          rootReceiptId: 'n1',
          receiptNumber: 'HP01-0001',
          memberId: 'm1',
          memberName: 'Darto',
          remainingBillRupiah: -100000,
          activePaymentGroups: [groupA],
        ),
        isNull,
      );

      // Two distinct devices + sisa < 0 -> flagged.
      final alert = HitungBayar.deteksiBayarGanda(
        receiptId: 'n1',
        rootReceiptId: 'n1',
        receiptNumber: 'HP01-0001',
        memberId: 'm1',
        memberName: 'Darto',
        remainingBillRupiah: -1000000,
        activePaymentGroups: [groupA, groupB],
      );
      expect(alert, isNotNull);
      expect(alert!.overpaidRupiah, 1000000);
      expect(alert.deviceCodes, ['HP01', 'HP02']);
    });
  });
}
