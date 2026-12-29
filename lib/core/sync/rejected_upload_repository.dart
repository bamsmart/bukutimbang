import 'package:bukutimbang/core/db/database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Represents a row in the device-only `kiriman_ditolak` table.
class RejectedUpload {
  final String id;
  final String table;
  final String rowId;
  final String payloadJson;
  final String reason;
  final String rejectedAt;
  final String? resolvedAt;

  const RejectedUpload({
    required this.id,
    required this.table,
    required this.rowId,
    required this.payloadJson,
    required this.reason,
    required this.rejectedAt,
    this.resolvedAt,
  });

  bool get isResolved => resolvedAt != null && resolvedAt!.isNotEmpty;
}

/// Manages local `kiriman_ditolak` rows so rejected uploads are never silently
/// dropped.
class RejectedUploadRepository {
  const RejectedUploadRepository();

  /// Translates raw server/Postgres rejection codes into concise Indonesian
  /// messages understandable by field users.
  static String humanizeReason(String rawReason) {
    final lower = rawReason.toLowerCase();
    if (lower.contains('rls') ||
        lower.contains('row-level security') ||
        lower.contains('permission') ||
        lower.contains('403')) {
      return 'Akses ditolak server. Periksa izin akun atau status HP ini.';
    }
    if (lower.contains('terkunci') || lower.contains('locked')) {
      return 'Nota sudah terkunci dan tidak bisa diubah. Buat nota koreksi.';
    }
    if (lower.contains('berhenti') || lower.contains('closed')) {
      return 'Lahan atau garapan sudah ditutup dan tidak menerima catatan baru.';
    }
    if (lower.contains('foreign key') || lower.contains('23503')) {
      return 'Data rujukan belum ditemukan di server.';
    }
    if (lower.contains('check constraint') || lower.contains('23514')) {
      return 'Isi catatan tidak sesuai aturan data.';
    }
    return rawReason.trim().isEmpty
        ? 'Kiriman ditolak oleh server.'
        : rawReason.trim();
  }

  Future<void> recordRejection(
    SqliteWriteContext db, {
    required String id,
    required String createdAt,
    required String createdBy,
    required String deviceCode,
    required String table,
    required String rowId,
    required String payloadJson,
    required String reason,
  }) async {
    final existing = await db.getOptional(
      '''
      SELECT id FROM kiriman_ditolak
      WHERE tabel = ? AND baris_id = ? AND selesai_pada IS NULL
      LIMIT 1
      ''',
      [table, rowId],
    );
    if (existing != null) {
      await db.execute(
        '''
        UPDATE kiriman_ditolak
        SET isi_json = ?, alasan = ?, ditolak_pada = ?
        WHERE id = ?
        ''',
        [payloadJson, humanizeReason(reason), createdAt, existing['id']],
      );
      return;
    }

    await db.execute(
      '''
      INSERT INTO kiriman_ditolak (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        tabel, baris_id, isi_json, alasan, ditolak_pada, selesai_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL)
      ''',
      [
        id,
        createdAt,
        createdBy,
        deviceCode,
        table,
        rowId,
        payloadJson,
        humanizeReason(reason),
        createdAt,
      ],
    );
  }

  Future<List<RejectedUpload>> listOpen(PowerSyncDatabase db) async {
    final rows = await db.getAll(
      '''
      SELECT id, tabel, baris_id, isi_json, alasan, ditolak_pada, selesai_pada
      FROM kiriman_ditolak
      WHERE selesai_pada IS NULL
      ORDER BY ditolak_pada DESC
      ''',
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<int> countOpen(PowerSyncDatabase db) async {
    final row = await db.get(
      'SELECT COUNT(*) AS total FROM kiriman_ditolak WHERE selesai_pada IS NULL',
    );
    return (row['total'] as int?) ?? 0;
  }

  Future<void> markResolved(
    SqliteWriteContext db, {
    required String id,
    required String resolvedAt,
  }) {
    return db.execute(
      'UPDATE kiriman_ditolak SET selesai_pada = ? WHERE id = ?',
      [resolvedAt, id],
    );
  }

  RejectedUpload _fromRow(Map<String, dynamic> row) {
    return RejectedUpload(
      id: row['id'] as String,
      table: row['tabel'] as String,
      rowId: row['baris_id'] as String,
      payloadJson: row['isi_json'] as String,
      reason: row['alasan'] as String,
      rejectedAt: row['ditolak_pada'] as String,
      resolvedAt: row['selesai_pada'] as String?,
    );
  }
}

final rejectedUploadRepositoryProvider = Provider<RejectedUploadRepository>(
  (ref) => const RejectedUploadRepository(),
);

final openRejectedUploadsProvider = FutureProvider<List<RejectedUpload>>((ref) {
  final db = ref.watch(databaseProvider);
  final repo = ref.watch(rejectedUploadRepositoryProvider);
  return repo.listOpen(db);
});
