import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/notifications/domain/idle_schedule.dart';
import 'package:bukutimbang/features/notifications/domain/notification_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Stored `kabar_panen` answer record (`UC-20-T5`).
class IdleAnswerRecord {
  final String id;
  final String plotId;
  final String tenancyId;
  final String weekYmd;
  final IdleScheduleAnswer answer;
  final String? note;
  final String createdAt;

  const IdleAnswerRecord({
    required this.id,
    required this.plotId,
    required this.tenancyId,
    required this.weekYmd,
    required this.answer,
    this.note,
    required this.createdAt,
  });
}

/// Offline-first repository for `pemberitahuan` and `kabar_panen` (`UC-20-T4`, `T5`).
class NotificationRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;

  const NotificationRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator;

  /// Lists all notifications for [accountId], newest first.
  /// Works even when OS push notification permission is denied (`UC-20`).
  Future<List<NotificationItem>> listForAccount(String accountId) async {
    final rows = await _db.getAll(
      '''
      SELECT * FROM pemberitahuan
      WHERE akun_id = ?
      ORDER BY dibuat_pada DESC
      ''',
      [accountId],
    );
    return rows.map(_mapRow).toList(growable: false);
  }

  /// Counts unread notifications for [accountId].
  Future<int> unreadCount(String accountId) async {
    final row = await _db.get(
      '''
      SELECT COUNT(*) AS cnt FROM pemberitahuan
      WHERE akun_id = ? AND dibaca_pada IS NULL
      ''',
      [accountId],
    );
    return (row['cnt'] as int?) ?? 0;
  }

  /// Inserts a safe notification into local `pemberitahuan` (sanitizing any money).
  Future<NotificationItem> createNotification({
    required SafeNotificationPayload payload,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    await _db.execute(
      '''
      INSERT INTO pemberitahuan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        akun_id, jenis, judul, isi, rute, dibaca_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL)
      ''',
      [
        id,
        now,
        actorAccountId,
        deviceCode,
        payload.recipientAccountId,
        payload.type.dbValue,
        payload.title,
        payload.body,
        payload.route,
      ],
    );
    return NotificationItem(
      id: id,
      accountId: payload.recipientAccountId,
      type: payload.type,
      title: payload.title,
      body: payload.body,
      route: payload.route,
      readAt: null,
      createdAt: now,
    );
  }

  /// Marks one notification as read (`dibaca_pada`).
  Future<void> markAsRead(String notificationId) {
    final now = _clock.nowIsoUtc();
    return _db.execute(
      'UPDATE pemberitahuan SET dibaca_pada = COALESCE(dibaca_pada, ?) WHERE id = ?',
      [now, notificationId],
    );
  }

  /// Marks all notifications for [accountId] as read.
  Future<void> markAllAsRead(String accountId) {
    final now = _clock.nowIsoUtc();
    return _db.execute(
      'UPDATE pemberitahuan SET dibaca_pada = ? WHERE akun_id = ? AND dibaca_pada IS NULL',
      [now, accountId],
    );
  }

  /// Worker answers an idle schedule prompt (`UC-20-T5`):
  /// saves `kabar_panen` (Monday of current week in `minggu`, reason in `alasan`,
  /// optional target date / note in `catatan`) which immediately stops the
  /// owner day-17 escalation!
  Future<IdleAnswerRecord> answerIdleSchedule({
    required String plotId,
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    required IdleScheduleAnswer answer,
    String? heldUntilDateYmd,
    String? note,
  }) async {
    final nowIso = _clock.nowIsoUtc();
    final now = DateTime.parse(nowIso).toUtc();
    // Monday of the current week (YYYY-MM-DD)
    final monday = now.subtract(Duration(days: now.weekday - DateTime.monday));
    final weekYmd =
        '${monday.year.toString().padLeft(4, '0')}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';

    final cleanHeld =
        (heldUntilDateYmd == null || heldUntilDateYmd.trim().isEmpty)
        ? null
        : heldUntilDateYmd.trim();
    final cleanNote =
        (note == null || note.trim().isEmpty) ? null : note.trim();
    final combinedNote = [
      if (cleanHeld != null) 'target:$cleanHeld',
      ?cleanNote,
    ].join(' | ');
    final finalNote = combinedNote.isEmpty ? null : combinedNote;

    final id = _idGenerator.nextId();
    await _db.execute(
      '''
      INSERT INTO kabar_panen (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, garapan_id, minggu, alasan, catatan
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        id,
        nowIso,
        actorAccountId,
        deviceCode,
        plotId,
        tenancyId,
        weekYmd,
        answer.dbValue,
        finalNote,
      ],
    );

    return IdleAnswerRecord(
      id: id,
      plotId: plotId,
      tenancyId: tenancyId,
      weekYmd: weekYmd,
      answer: answer,
      note: finalNote,
      createdAt: nowIso,
    );
  }

  /// Returns whether a tenancy has answered `kabar_panen` on or after [sinceYmd],
  /// stopping owner idle-schedule escalation (`UC-20-T5`).
  Future<bool> hasAnsweredIdleSince({
    required String tenancyId,
    required String sinceYmd,
  }) async {
    final row = await _db.get(
      '''
      SELECT COUNT(*) AS cnt FROM kabar_panen
      WHERE garapan_id = ? AND substr(dibuat_pada, 1, 10) >= ?
      ''',
      [tenancyId, sinceYmd],
    );
    return ((row['cnt'] as int?) ?? 0) > 0;
  }

  NotificationItem _mapRow(Map<String, Object?> row) {
    return NotificationItem(
      id: row['id'] as String,
      accountId: row['akun_id'] as String,
      type: NotificationType.fromDbValue(row['jenis'] as String),
      title: row['judul'] as String,
      body: row['isi'] as String,
      route: row['rute'] as String?,
      readAt: row['dibaca_pada'] as String?,
      createdAt: row['dibuat_pada'] as String,
    );
  }
}

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
