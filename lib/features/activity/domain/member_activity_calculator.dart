import 'package:bukutimbang/core/money/money.dart';

/// Input closed weighing session record for [MemberActivityCalculator].
class ActivitySessionRecord {
  final String sessionId;
  final String dateYmd;
  final String status;

  const ActivitySessionRecord({
    required this.sessionId,
    required this.dateYmd,
    required this.status,
  });

  bool get isClosed => status == 'tutup';
}

/// Input receipt record for [MemberActivityCalculator].
class ActivityReceiptRecord {
  final String receiptId;
  final String sessionId;
  final String memberId;
  final String status;

  const ActivityReceiptRecord({
    required this.receiptId,
    required this.sessionId,
    required this.memberId,
    required this.status,
  });

  /// Valid finalized receipts: `terkunci` or `harga_menyusul`.
  /// Draft (`draf`) and cancelled (`dibatalkan`) receipts do NOT count.
  bool get isValidForActivity =>
      status == 'terkunci' || status == 'harga_menyusul';
}

/// Input member record for [MemberActivityCalculator].
class ActivityMemberRecord {
  final String memberId;
  final String name;
  final String? nickname;
  final String registeredDateYmd;
  final bool isActive;

  const ActivityMemberRecord({
    required this.memberId,
    required this.name,
    this.nickname,
    required this.registeredDateYmd,
    this.isActive = true,
  });
}

/// Activity summary for one member over the evaluated period (`UC-28-T1`).
class MemberActivitySummary {
  final String memberId;
  final String memberName;
  final String? nickname;
  final int attendedSessions;
  final int eligibleClosedSessions;

  /// Attendance percentage in basis points (`100% = 10000`), rounded half-up.
  final int attendanceBp;

  const MemberActivitySummary({
    required this.memberId,
    required this.memberName,
    this.nickname,
    required this.attendedSessions,
    required this.eligibleClosedSessions,
    required this.attendanceBp,
  });
}

/// Computes member delivery activity (`UC-28-T1`, K1).
///
/// Rules (`docs/usecase/UC-28-keaktifan-dan-pengingat-utang.md`):
/// - Only closed sessions (`sesi_timbang.status == 'tutup'`) inside `[fromYmd, toYmd]`
///   are counted.
/// - For new members, only closed sessions on or after the member's
///   registration date (`session.dateYmd >= member.registeredDateYmd`) count
///   toward [eligibleClosedSessions] and [attendedSessions].
/// - Only valid non-cancelled, non-draft receipts (`terkunci`, `harga_menyusul`)
///   count as attendance; multiple receipts in the same session count once.
class MemberActivityCalculator {
  const MemberActivityCalculator();

  List<MemberActivitySummary> calculate({
    required List<ActivityMemberRecord> members,
    required List<ActivitySessionRecord> sessions,
    required List<ActivityReceiptRecord> receipts,
    String? fromYmd,
    String? toYmd,
  }) {
    final closedSessions = sessions.where((s) {
      if (!s.isClosed) return false;
      if (fromYmd != null && s.dateYmd.compareTo(fromYmd) < 0) return false;
      if (toYmd != null && s.dateYmd.compareTo(toYmd) > 0) return false;
      return true;
    }).toList();

    final closedSessionById = {
      for (final s in closedSessions) s.sessionId: s,
    };

    // Map memberId -> set of closed sessionIds with at least one valid receipt.
    final attendedSessionsByMember = <String, Set<String>>{};
    for (final r in receipts) {
      if (!r.isValidForActivity) continue;
      if (!closedSessionById.containsKey(r.sessionId)) continue;
      attendedSessionsByMember
          .putIfAbsent(r.memberId, () => <String>{})
          .add(r.sessionId);
    }

    final summaries = <MemberActivitySummary>[];
    for (final member in members) {
      final eligibleSessionIds = <String>{
        for (final s in closedSessions)
          if (s.dateYmd.compareTo(member.registeredDateYmd) >= 0) s.sessionId,
      };

      final memberAttended = attendedSessionsByMember[member.memberId] ?? const {};
      final attendedCount =
          memberAttended.where(eligibleSessionIds.contains).length;
      final eligibleCount = eligibleSessionIds.length;
      final rateBp = eligibleCount == 0
          ? 0
          : roundHalfUp(attendedCount * 10000, eligibleCount);

      summaries.add(
        MemberActivitySummary(
          memberId: member.memberId,
          memberName: member.name,
          nickname: member.nickname,
          attendedSessions: attendedCount,
          eligibleClosedSessions: eligibleCount,
          attendanceBp: rateBp,
        ),
      );
    }

    summaries.sort((a, b) {
      final bpCmp = b.attendanceBp.compareTo(a.attendanceBp);
      if (bpCmp != 0) return bpCmp;
      final attCmp = b.attendedSessions.compareTo(a.attendedSessions);
      if (attCmp != 0) return attCmp;
      return a.memberName.toLowerCase().compareTo(b.memberName.toLowerCase());
    });

    return summaries;
  }
}
