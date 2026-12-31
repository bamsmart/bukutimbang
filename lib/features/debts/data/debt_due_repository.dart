import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/debts/domain/debt_fifo_allocator.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Loads due-soon (<= 7 days) and overdue debts across a business using
/// FIFO oldest-due-date-first allocation (`UC-28-T2`, `UC-28-T3`).
class DebtDueRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final DebtFifoAllocator _allocator;

  const DebtDueRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    DebtFifoAllocator allocator = const DebtFifoAllocator(),
  }) : _db = db,
       _clock = clock,
       _allocator = allocator;

  Future<List<DueDebtReminderItem>> listDueDebts({
    required String businessId,
    int windowDays = 7,
  }) async {
    final nowUtc = _clock.localToday();
    final todayYmd =
        '${nowUtc.year.toString().padLeft(4, '0')}-'
        '${nowUtc.month.toString().padLeft(2, '0')}-'
        '${nowUtc.day.toString().padLeft(2, '0')}';

    final memberRows = await _db.getAll(
      '''
      SELECT id, nama, nomor_wa, keadaan_utang
      FROM anggota
      WHERE bisnis_id = ?
      ''',
      [businessId],
    );

    final ledgerRows = await _db.getAll(
      '''
      SELECT id, anggota_id, jenis, efek_utang, dibuat_pada, jatuh_tempo, membalik_id, catatan
      FROM buku_kas
      WHERE buku = 'pengepul_anggota'
        AND bisnis_id = ?
        AND anggota_id IS NOT NULL
        AND (efek_utang != 0 OR jenis = 'pembalik')
      ''',
      [businessId],
    );

    final ledgerByMember = <String, List<DebtLedgerItem>>{};
    for (final row in ledgerRows) {
      final memberId = row['anggota_id'] as String;
      ledgerByMember.putIfAbsent(memberId, () => <DebtLedgerItem>[]).add(
        DebtLedgerItem(
          id: row['id'] as String,
          kind: row['jenis'] as String,
          debtEffect: (row['efek_utang'] as num).toInt(),
          createdAtIso: row['dibuat_pada'] as String,
          dueDateYmd: row['jatuh_tempo'] as String?,
          reversesId: row['membalik_id'] as String?,
          note: row['catatan'] as String?,
        ),
      );
    }

    final reminders = <DueDebtReminderItem>[];
    for (final m in memberRows) {
      final memberId = m['id'] as String;
      final entries = ledgerByMember[memberId];
      if (entries == null || entries.isEmpty) continue;

      final fifo = _allocator.allocate(entries);
      final dueItems = _allocator.filterDueSoonOrOverdue(
        allocation: fifo,
        todayYmd: todayYmd,
        windowDays: windowDays,
      );

      final debtState = DebtState.fromDbValue(
        (m['keadaan_utang'] as String?) ?? 'normal',
      );
      final name = m['nama'] as String;
      final wa = m['nomor_wa'] as String?;

      for (final d in dueItems) {
        final dueYmd = d.dueDateYmd!;
        final days = _allocator.daysUntilDue(
          dueDateYmd: dueYmd,
          todayYmd: todayYmd,
        );
        if (days == null) continue;

        reminders.add(
          DueDebtReminderItem(
            memberId: memberId,
            memberName: name,
            whatsappNumber: wa,
            debtState: debtState,
            ledgerId: d.ledgerId,
            originalAmount: d.originalAmount,
            remainingAmount: d.remainingAmount,
            dueDateYmd: dueYmd,
            daysUntilDue: days,
          ),
        );
      }
    }

    reminders.sort((a, b) {
      final dueCmp = a.dueDateYmd.compareTo(b.dueDateYmd);
      if (dueCmp != 0) return dueCmp;
      return b.remainingAmount.compareTo(a.remainingAmount);
    });

    return reminders;
  }
}

final debtDueRepositoryProvider = Provider<DebtDueRepository>((ref) {
  return DebtDueRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  );
});
