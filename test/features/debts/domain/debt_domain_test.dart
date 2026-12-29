import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/features/debts/domain/debt_models.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UC-10 debt domain rules', () {
    test('UC-10-T2: allocateInstallmentPayment rejects or splits excess into titipan', () {
      final normal = allocateInstallmentPayment(
        currentDebtBalance: 500000,
        paymentAmount: 200000,
        excessAction: InstallmentExcessAction.reject,
      );
      expect(normal.debtPortionRupiah, 200000);
      expect(normal.depositPortionRupiah, 0);

      expect(
        () => allocateInstallmentPayment(
          currentDebtBalance: 300000,
          paymentAmount: 400000,
          excessAction: InstallmentExcessAction.reject,
        ),
        throwsA(isA<InstallmentExceedsDebtException>()),
      );

      final withDeposit = allocateInstallmentPayment(
        currentDebtBalance: 300000,
        paymentAmount: 400000,
        excessAction: InstallmentExcessAction.storeAsDeposit,
      );
      expect(withDeposit.debtPortionRupiah, 300000);
      expect(withDeposit.depositPortionRupiah, 100000);
    });

    test('UC-10-T3: canReverseLedgerEntry blocks double reversal and reversing a reversal', () {
      expect(
        canReverseLedgerEntry(
          entryId: 'e1',
          type: LedgerEntryType.cashInstallment,
          alreadyReversedIds: const {},
        ),
        isTrue,
      );
      expect(
        canReverseLedgerEntry(
          entryId: 'e1',
          type: LedgerEntryType.cashInstallment,
          alreadyReversedIds: const {'e1'},
        ),
        isFalse,
      );
      expect(
        canReverseLedgerEntry(
          entryId: 'rev-1',
          type: LedgerEntryType.reversal,
          alreadyReversedIds: const {},
        ),
        isFalse,
      );
    });

    test('UC-10-T4 & K3: saldo awal note formatting and disputed/frozen suppress auto deduction', () {
      expect(
        formatNewDebtNote(isOpeningBalance: true, rawNote: ''),
        'saldo awal',
      );
      expect(
        formatNewDebtNote(isOpeningBalance: true, rawNote: 'Dari buku 2025'),
        'saldo awal — Dari buku 2025',
      );
      expect(
        formatNewDebtNote(isOpeningBalance: false, rawNote: '  '),
        isNull,
      );

      // Normal state offers auto deduction up to R6 limit.
      expect(shouldOfferAutoDebtDeduction(DebtState.normal), isTrue);
      expect(
        suggestedAutoDebtDeduction(
          debtState: DebtState.normal,
          currentDebtBalance: 300000,
          remainingReceiptBill: 1330000,
          totalReceiptValue: 1330000,
          ownerSharesTotal: 665000,
        ),
        300000,
      );

      // K3: Disputed debt defaults auto deduction to 0.
      expect(shouldOfferAutoDebtDeduction(DebtState.disputed), isFalse);
      expect(
        suggestedAutoDebtDeduction(
          debtState: DebtState.disputed,
          currentDebtBalance: 300000,
          remainingReceiptBill: 1330000,
          totalReceiptValue: 1330000,
        ),
        0,
      );

      // Frozen debt (deceased member) also defaults auto deduction to 0.
      expect(shouldOfferAutoDebtDeduction(DebtState.frozen), isFalse);
      expect(
        suggestedAutoDebtDeduction(
          debtState: DebtState.frozen,
          currentDebtBalance: 300000,
          remainingReceiptBill: 1330000,
          totalReceiptValue: 1330000,
        ),
        0,
      );
    });

    test('UC-10-T7 & K4: WA message includes new debt Rp300.000, date, and sisa Rp500.000 without photo', () {
      final newDebtMsg = buildDebtWhatsappMessage(
        businessName: 'Timbangan Karet',
        memberName: 'Pak Darto',
        entryType: LedgerEntryType.newDebt,
        entryAmountRupiah: 300000,
        dateYmd: '2026-12-28',
        remainingDebtRupiah: 500000,
        dueDateYmd: '2027-01-15',
      );
      expect(newDebtMsg, contains('Rp300.000'));
      expect(newDebtMsg, contains('2026-12-28'));
      expect(newDebtMsg, contains('Rp500.000'));
      expect(newDebtMsg, isNot(contains('.jpg')));

      final installmentMsg = buildDebtWhatsappMessage(
        businessName: 'Timbangan Karet',
        memberName: 'Pak Darto',
        entryType: LedgerEntryType.cashInstallment,
        entryAmountRupiah: 200000,
        dateYmd: '2026-12-29',
        remainingDebtRupiah: 300000,
      );
      expect(installmentMsg, contains('Cicilan utang: Rp200.000'));
      expect(installmentMsg, contains('Sisa utang sekarang: Rp300.000'));
    });
  });
}
