import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/activity/domain/member_activity_calculator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Repository loading member delivery activity from local SQLite (`UC-28-T3`).
class MemberActivityRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final MemberActivityCalculator _calculator;

  const MemberActivityRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    MemberActivityCalculator calculator = const MemberActivityCalculator(),
  }) : _db = db,
       _clock = clock,
       _calculator = calculator;

  /// Loads member activity for [businessId] over the given `[fromYmd, toYmd]`
  /// range (defaults to the trailing 365 days up to today).
  Future<List<MemberActivitySummary>> loadActivity({
    required String businessId,
    String? fromYmd,
    String? toYmd,
    bool activeMembersOnly = true,
  }) async {
    final today = _clock.localToday();
    final effectiveTo = toYmd ?? _formatYmd(today);
    final effectiveFrom =
        fromYmd ?? _formatYmd(today.subtract(const Duration(days: 365)));

    final activeClause = activeMembersOnly ? 'AND aktif = 1' : '';
    final memberRows = await _db.getAll(
      '''
      SELECT id, nama, julukan, dibuat_pada, aktif
      FROM anggota
      WHERE bisnis_id = ? $activeClause
      ''',
      [businessId],
    );

    final sessionRows = await _db.getAll(
      '''
      SELECT id, tanggal, status
      FROM sesi_timbang
      WHERE bisnis_id = ?
        AND status = 'tutup'
        AND tanggal >= ?
        AND tanggal <= ?
      ''',
      [businessId, effectiveFrom, effectiveTo],
    );

    final receiptRows = await _db.getAll(
      '''
      SELECT id, sesi_id, anggota_id, status
      FROM nota
      WHERE bisnis_id = ?
        AND status IN ('terkunci', 'harga_menyusul')
      ''',
      [businessId],
    );

    final members = [
      for (final r in memberRows)
        ActivityMemberRecord(
          memberId: r['id'] as String,
          name: r['nama'] as String,
          nickname: r['julukan'] as String?,
          registeredDateYmd: _extractYmd(r['dibuat_pada'] as String),
          isActive: ((r['aktif'] as num?) ?? 1) == 1,
        ),
    ];

    final sessions = [
      for (final r in sessionRows)
        ActivitySessionRecord(
          sessionId: r['id'] as String,
          dateYmd: r['tanggal'] as String,
          status: r['status'] as String,
        ),
    ];

    final receipts = [
      for (final r in receiptRows)
        ActivityReceiptRecord(
          receiptId: r['id'] as String,
          sessionId: r['sesi_id'] as String,
          memberId: r['anggota_id'] as String,
          status: r['status'] as String,
        ),
    ];

    return _calculator.calculate(
      members: members,
      sessions: sessions,
      receipts: receipts,
      fromYmd: effectiveFrom,
      toYmd: effectiveTo,
    );
  }

  String _formatYmd(DateTime utc) {
    return '${utc.year.toString().padLeft(4, '0')}-'
        '${utc.month.toString().padLeft(2, '0')}-'
        '${utc.day.toString().padLeft(2, '0')}';
  }

  String _extractYmd(String isoOrYmd) {
    if (isoOrYmd.length >= 10) return isoOrYmd.substring(0, 10);
    return isoOrYmd;
  }
}

final memberActivityRepositoryProvider = Provider<MemberActivityRepository>(
  (ref) {
    return MemberActivityRepository(
      db: ref.watch(databaseProvider),
      clock: ref.watch(clockProvider),
    );
  },
);
