import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

void main() {
  group('LedgerEffects.forType', () {
    const amount = 100000;

    final expectedByType = <LedgerEntryType, LedgerEffects>{
      LedgerEntryType.harvestValue: const LedgerEffects(harvestEffect: amount),
      LedgerEntryType.cashPayment: const LedgerEffects(harvestEffect: -amount),
      LedgerEntryType.advancePayment: const LedgerEffects(
        harvestEffect: -amount,
      ),
      LedgerEntryType.deposit: const LedgerEffects(harvestEffect: -amount),
      LedgerEntryType.useDeposit: const LedgerEffects(harvestEffect: amount),
      LedgerEntryType.roundDown: const LedgerEffects(harvestEffect: -amount),
      LedgerEntryType.roundUp: const LedgerEffects(harvestEffect: amount),
      LedgerEntryType.payOwner: const LedgerEffects(harvestEffect: -amount),
      LedgerEntryType.newDebt: const LedgerEffects(debtEffect: amount),
      LedgerEntryType.debtDeduction: const LedgerEffects(
        harvestEffect: -amount,
        debtEffect: -amount,
      ),
      LedgerEntryType.cashInstallment: const LedgerEffects(debtEffect: -amount),
      LedgerEntryType.ownerShare: const LedgerEffects(shareEffect: amount),
      LedgerEntryType.remittanceReceived: const LedgerEffects(
        shareEffect: -amount,
      ),
      LedgerEntryType.workerBorneCost: const LedgerEffects(shareEffect: amount),
      LedgerEntryType.reimbursement: const LedgerEffects(
        reimbursementEffect: amount,
      ),
      LedgerEntryType.payReimbursement: const LedgerEffects(
        reimbursementEffect: -amount,
      ),
      LedgerEntryType.loan: const LedgerEffects(loanEffect: amount),
      LedgerEntryType.payLoan: const LedgerEffects(loanEffect: -amount),
      LedgerEntryType.payWorkerShare: const LedgerEffects(shareEffect: amount),
    };

    test('covers all 19 jenis values in docs/skema-data.md and bayar_bagian_penggarap', () {
      expect(LedgerEntryType.values.length, 20);
      expect(expectedByType.length, 19); // all non-reversal types
    });

    for (final entry in expectedByType.entries) {
      test('computes exact effects for ${entry.key.dbValue}', () {
        expect(LedgerEffects.forType(entry.key, amount), entry.value);
      });
    }

    test('rejects non-positive amount and direct reversal call', () {
      expect(
        () => LedgerEffects.forType(LedgerEntryType.harvestValue, 0),
        throwsArgumentError,
      );
      expect(
        () => LedgerEffects.forType(LedgerEntryType.harvestValue, -500),
        throwsArgumentError,
      );
      expect(
        () => LedgerEffects.forType(LedgerEntryType.reversal, amount),
        throwsArgumentError,
      );
    });
  });

  group('CashLedger database writes and reversals', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    const ledger = CashLedger();

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bukutimbang_ledger_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'ledger.db'));
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('writes every non-reversal jenis and reverses it cleanly', () async {
      var seq = 0;
      String nextId() {
        seq++;
        return '00000000-0000-4000-8000-${seq.toString().padLeft(12, '0')}';
      }

      for (final type in LedgerEntryType.values) {
        if (type == LedgerEntryType.reversal) continue;

        final entryId = nextId();
        final reversalId = nextId();

        final expected = await ledger.writeEntry(
          db,
          id: entryId,
          createdAt: '2026-12-28T07:00:00Z',
          createdBy: 'acc-1',
          deviceCode: 'K7QD',
          book: LedgerBook.collectorMember,
          type: type,
          amount: 250000,
          source: LedgerSource.cash,
          businessId: 'biz-1',
          memberId: 'mem-1',
        );

        final row = await db.get(
          'SELECT * FROM buku_kas WHERE id = ?',
          [entryId],
        );
        expect(row['jenis'], type.dbValue);
        expect(row['jumlah'], 250000);
        expect(row['efek_panen'], expected.harvestEffect);
        expect(row['efek_utang'], expected.debtEffect);
        expect(row['efek_bagian'], expected.shareEffect);
        expect(row['efek_ganti'], expected.reimbursementEffect);
        expect(row['efek_pinjam'], expected.loanEffect);

        final reversed = await ledger.writeReversal(
          db,
          id: reversalId,
          createdAt: '2026-12-28T07:05:00Z',
          createdBy: 'acc-1',
          deviceCode: 'K7QD',
          reversesId: entryId,
          note: 'Salah input',
        );

        expect(reversed, expected.negated());

        final revRow = await db.get(
          'SELECT * FROM buku_kas WHERE id = ?',
          [reversalId],
        );
        expect(revRow['jenis'], 'pembalik');
        expect(revRow['membalik_id'], entryId);
        expect(revRow['jumlah'], 250000);
        expect(revRow['efek_panen'], -expected.harvestEffect);
        expect(revRow['efek_utang'], -expected.debtEffect);
        expect(revRow['efek_bagian'], -expected.shareEffect);
        expect(revRow['efek_ganti'], -expected.reimbursementEffect);
        expect(revRow['efek_pinjam'], -expected.loanEffect);
      }

      // Net balance across all original + reversal pairs must be exactly 0.
      final totals = await db.get('''
        SELECT
          SUM(efek_panen) AS panen,
          SUM(efek_utang) AS utang,
          SUM(efek_bagian) AS bagian,
          SUM(efek_ganti) AS ganti,
          SUM(efek_pinjam) AS pinjam
        FROM buku_kas
      ''');

      expect(totals['panen'], 0);
      expect(totals['utang'], 0);
      expect(totals['bagian'], 0);
      expect(totals['ganti'], 0);
      expect(totals['pinjam'], 0);
    });

    test('writeReversal rejects missing membalik_id or unknown row', () async {
      expect(
        () => ledger.writeReversal(
          db,
          id: 'rev-1',
          createdAt: '2026-12-28T07:05:00Z',
          createdBy: 'acc-1',
          deviceCode: 'K7QD',
          reversesId: '',
        ),
        throwsArgumentError,
      );

      expect(
        () => ledger.writeReversal(
          db,
          id: 'rev-2',
          createdAt: '2026-12-28T07:05:00Z',
          createdBy: 'acc-1',
          deviceCode: 'K7QD',
          reversesId: 'non-existent',
        ),
        throwsStateError,
      );
    });
  });
}
