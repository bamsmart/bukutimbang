import 'package:bukutimbang/features/members/domain/member_models.dart';

/// Raw `buku_kas` debt ledger entry for FIFO due-date allocation (`UC-28-T2`).
class DebtLedgerItem {
  final String id;
  final String kind;
  final int debtEffect;
  final String createdAtIso;
  final String? dueDateYmd;
  final String? reversesId;
  final String? note;

  const DebtLedgerItem({
    required this.id,
    required this.kind,
    required this.debtEffect,
    required this.createdAtIso,
    this.dueDateYmd,
    this.reversesId,
    this.note,
  });
}

/// Allocated status of a single debt item after applying repayments FIFO
/// (earliest due date first, `UC-28-T2`, K2).
class AllocatedDebtItem {
  final String ledgerId;
  final int originalAmount;
  final int paidAmount;
  final int remainingAmount;
  final String createdAtIso;
  final String? dueDateYmd;
  final String? note;

  const AllocatedDebtItem({
    required this.ledgerId,
    required this.originalAmount,
    required this.paidAmount,
    required this.remainingAmount,
    required this.createdAtIso,
    this.dueDateYmd,
    this.note,
  });

  bool get isPaidOff => remainingAmount == 0;
  bool get isPartiallyPaid => paidAmount > 0 && remainingAmount > 0;
}

/// Result of FIFO allocation across a member's debt ledger.
class DebtFifoResult {
  final List<AllocatedDebtItem> debts;
  final int totalOriginalDebt;
  final int totalPaid;
  final int totalRemaining;

  const DebtFifoResult({
    required this.debts,
    required this.totalOriginalDebt,
    required this.totalPaid,
    required this.totalRemaining,
  });
}

/// Due-soon or overdue debt reminder item for a member (`UC-28-T3`).
class DueDebtReminderItem {
  final String memberId;
  final String memberName;
  final String? whatsappNumber;
  final DebtState debtState;
  final String ledgerId;
  final int originalAmount;
  final int remainingAmount;
  final String dueDateYmd;

  /// Negative means already overdue by `-daysUntilDue` days; 0 = due today;
  /// 1..7 = due within 7 days.
  final int daysUntilDue;

  const DueDebtReminderItem({
    required this.memberId,
    required this.memberName,
    this.whatsappNumber,
    required this.debtState,
    required this.ledgerId,
    required this.originalAmount,
    required this.remainingAmount,
    required this.dueDateYmd,
    required this.daysUntilDue,
  });

  bool get isOverdue => daysUntilDue < 0;

  /// Per UC-28 rules: disputed debts (`keadaan_utang == 'dipersoalkan'`) MUST
  /// NOT show an "Ingatkan" button.
  bool get canRemind => debtState != DebtState.disputed;
}

/// Allocates repayments to debts with the earliest `jatuh_tempo` first (`UC-28-T2`, K2).
///
/// Reversed rows (`membalik_id`) are cancelled out before allocating remaining
/// repayments (`efek_utang < 0`) to active debt items (`efek_utang > 0`).
class DebtFifoAllocator {
  const DebtFifoAllocator();

  DebtFifoResult allocate(List<DebtLedgerItem> entries) {
    final reversedIds = <String>{
      for (final e in entries)
        if (e.kind == 'pembalik' &&
            e.reversesId != null &&
            e.reversesId!.isNotEmpty)
          e.reversesId!,
    };

    final activeDebts = <DebtLedgerItem>[];
    var totalRepayments = 0;

    for (final e in entries) {
      if (e.kind == 'pembalik') continue;
      if (reversedIds.contains(e.id)) continue;

      if (e.debtEffect > 0) {
        activeDebts.add(e);
      } else if (e.debtEffect < 0) {
        totalRepayments += -e.debtEffect;
      }
    }

    // Sort debts by earliest due date first; items without a due date come
    // after dated debts, ordered by oldest createdAtIso.
    activeDebts.sort((a, b) {
      final aDue = a.dueDateYmd?.trim();
      final bDue = b.dueDateYmd?.trim();
      final aHasDue = aDue != null && aDue.isNotEmpty;
      final bHasDue = bDue != null && bDue.isNotEmpty;

      if (aHasDue && bHasDue) {
        final cmp = aDue.compareTo(bDue);
        if (cmp != 0) return cmp;
      } else if (aHasDue != bHasDue) {
        return aHasDue ? -1 : 1;
      }

      final createdCmp = a.createdAtIso.compareTo(b.createdAtIso);
      if (createdCmp != 0) return createdCmp;
      return a.id.compareTo(b.id);
    });

    var paymentPool = totalRepayments;
    var totalOriginal = 0;
    var totalAllocatedPaid = 0;
    var totalRemaining = 0;
    final allocated = <AllocatedDebtItem>[];

    for (final debt in activeDebts) {
      final orig = debt.debtEffect;
      final applied = paymentPool >= orig ? orig : paymentPool;
      paymentPool -= applied;
      final rem = orig - applied;

      totalOriginal += orig;
      totalAllocatedPaid += applied;
      totalRemaining += rem;

      allocated.add(
        AllocatedDebtItem(
          ledgerId: debt.id,
          originalAmount: orig,
          paidAmount: applied,
          remainingAmount: rem,
          createdAtIso: debt.createdAtIso,
          dueDateYmd: debt.dueDateYmd,
          note: debt.note,
        ),
      );
    }

    return DebtFifoResult(
      debts: allocated,
      totalOriginalDebt: totalOriginal,
      totalPaid: totalAllocatedPaid,
      totalRemaining: totalRemaining,
    );
  }

  /// Filters allocated debts that still have a positive remaining balance and
  /// are due within [windowDays] (default 7) or already overdue.
  List<AllocatedDebtItem> filterDueSoonOrOverdue({
    required DebtFifoResult allocation,
    required String todayYmd,
    int windowDays = 7,
  }) {
    final today = _parseYmd(todayYmd);
    if (today == null) return const [];

    return [
      for (final d in allocation.debts)
        if (d.remainingAmount > 0 && d.dueDateYmd != null)
          if ((_parseYmd(d.dueDateYmd!)?.difference(today).inDays ?? 9999) <=
              windowDays)
            d,
    ];
  }

  int? daysUntilDue({
    required String dueDateYmd,
    required String todayYmd,
  }) {
    final due = _parseYmd(dueDateYmd);
    final today = _parseYmd(todayYmd);
    if (due == null || today == null) return null;
    return due.difference(today).inDays;
  }

  DateTime? _parseYmd(String ymd) {
    final parts = ymd.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime.utc(y, m, d);
  }
}
