import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/notifications/local_reminder_scheduler.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Offline-first repository for `jadwal_kebun` and `kegiatan_kebun` (`UC-21`).
class CalendarRepository {
  final PowerSyncDatabase _db;
  final IdGenerator _idGenerator;
  final Clock _clock;
  final LocalReminderScheduler _reminderScheduler;

  const CalendarRepository({
    required PowerSyncDatabase db,
    required IdGenerator idGenerator,
    required Clock clock,
    required LocalReminderScheduler reminderScheduler,
  }) : _db = db,
       _idGenerator = idGenerator,
       _clock = clock,
       _reminderScheduler = reminderScheduler;

  String _todayYmd() => formatYmdUtc(_clock.localToday());

  /// Seeds default recurring schedules for a plot based on its [commodity]
  /// (`UC-21-T2`, `K1`). Idempotent: skips if the plot already has schedules.
  Future<List<PlotSchedule>> seedDefaultSchedulesForPlot({
    required String plotId,
    required PlotCommodity commodity,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final existing = await listSchedulesForPlot(plotId);
    if (existing.isNotEmpty) return existing;

    final now = _clock.nowIsoUtc();
    final templates = defaultSchedulesForCommodity(commodity);
    final created = <PlotSchedule>[];

    await _db.writeTransaction((tx) async {
      for (final tpl in templates) {
        final id = _idGenerator.nextId();
        await tx.execute(
          '''
          INSERT INTO jadwal_kebun (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, pekerjaan, jarak_hari, tanggal_berikutnya,
            perkiraan_biaya, aktif
          ) VALUES (?, ?, ?, ?, ?, ?, ?, NULL, NULL, 1)
          ''',
          [
            id,
            now,
            actorAccountId,
            deviceCode,
            plotId,
            tpl.taskName,
            tpl.intervalDays,
          ],
        );
        created.add(
          PlotSchedule(
            id: id,
            plotId: plotId,
            taskName: tpl.taskName,
            intervalDays: tpl.intervalDays,
            nextDateYmd: null,
            estimatedCostRupiah: null,
            active: true,
            createdAt: now,
          ),
        );
      }
    });

    return created;
  }

  /// Lists all recurring schedules for [plotId].
  Future<List<PlotSchedule>> listSchedulesForPlot(String plotId) async {
    final rows = await _db.getAll(
      '''
      SELECT * FROM jadwal_kebun
      WHERE lahan_id = ?
      ORDER BY jarak_hari ASC, pekerjaan ASC
      ''',
      [plotId],
    );
    return rows.map(_mapSchedule).toList(growable: false);
  }

  /// Owner-only update of a recurring schedule's interval, next date,
  /// estimated cost, or active flag (`UC-21-T4`).
  ///
  /// Throws [OwnerOnlyScheduleException] if [actorAccountId] is not the plot owner.
  /// Always cancels the old local reminder and schedules a fresh one (`UC-21-T3`).
  Future<PlotSchedule> updateScheduleByOwner({
    required String scheduleId,
    required String actorAccountId,
    int? intervalDays,
    String? nextDateYmd,
    bool clearNextDate = false,
    int? estimatedCostRupiah,
    bool clearEstimatedCost = false,
    bool? active,
    bool ownerApproved = true,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT j.*, l.pemilik_akun_id, l.nama AS nama_lahan, l.status AS status_lahan
      FROM jadwal_kebun j
      JOIN lahan l ON l.id = j.lahan_id
      WHERE j.id = ?
      ''',
      [scheduleId],
    );
    if (row == null) {
      throw StateError('Jadwal tidak ditemukan: $scheduleId');
    }
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyScheduleException();
    }

    final newInterval = intervalDays ?? (row['jarak_hari'] as int);
    if (newInterval <= 0) {
      throw ArgumentError.value(
        newInterval,
        'intervalDays',
        'Jarak ulang harus > 0 hari',
      );
    }
    final newNextDate = clearNextDate
        ? null
        : (nextDateYmd ?? row['tanggal_berikutnya'] as String?);
    final newEstimatedCost = clearEstimatedCost
        ? null
        : (estimatedCostRupiah ?? row['perkiraan_biaya'] as int?);
    final newActive = active ?? ((row['aktif'] as int?) == 1);

    await _db.execute(
      '''
      UPDATE jadwal_kebun
      SET jarak_hari = ?,
          tanggal_berikutnya = ?,
          perkiraan_biaya = ?,
          aktif = ?
      WHERE id = ?
      ''',
      [
        newInterval,
        newNextDate,
        newEstimatedCost,
        newActive ? 1 : 0,
        scheduleId,
      ],
    );

    final updated = PlotSchedule(
      id: scheduleId,
      plotId: row['lahan_id'] as String,
      taskName: row['pekerjaan'] as String,
      intervalDays: newInterval,
      nextDateYmd: newNextDate,
      estimatedCostRupiah: newEstimatedCost,
      active: newActive,
      createdAt: row['dibuat_pada'] as String,
    );

    await _reminderScheduler.syncScheduleReminder(
      schedule: updated,
      plotName: row['nama_lahan'] as String,
      plotStatus: PlotStatus.fromDbValue(row['status_lahan'] as String),
      ownerApproved: ownerApproved,
    );

    return updated;
  }

  /// Creates an activity instance from a schedule or ad-hoc task (`UC-21`).
  Future<CareActivity> createActivity({
    required String plotId,
    String? scheduleId,
    required String taskName,
    required String plannedDateYmd,
    required String actorAccountId,
    required String deviceCode,
    CareActivityStatus initialStatus = CareActivityStatus.scheduled,
  }) async {
    final cleanName = taskName.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Nama pekerjaan wajib diisi');
    }
    parseYmdUtc(plannedDateYmd);

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();

    await _db.execute(
      '''
      INSERT INTO kegiatan_kebun (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, jadwal_id, pekerjaan, rencana, selesai, status,
        foto_path, lat, lng, lokasi_tiruan, jumlah_pakai, satuan, alasan
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, NULL, NULL, NULL, 0, NULL, NULL, NULL)
      ''',
      [
        id,
        now,
        actorAccountId,
        deviceCode,
        plotId,
        scheduleId,
        cleanName,
        plannedDateYmd,
        initialStatus.dbValue,
      ],
    );

    return CareActivity(
      id: id,
      plotId: plotId,
      scheduleId: scheduleId,
      taskName: cleanName,
      plannedDateYmd: plannedDateYmd,
      status: initialStatus,
      createdAt: now,
    );
  }

  /// Owner approves a scheduled activity (`disetujui`) and updates the local
  /// reminder without `"belum disetujui"` (`UC-21`).
  Future<void> approveActivityByOwner({
    required String activityId,
    required String actorAccountId,
  }) async {
    final row = await _loadActivityWithPlot(activityId);
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyScheduleException(
        'Hanya pemilik yang dapat menyetujui jadwal.',
      );
    }

    await _db.execute(
      'UPDATE kegiatan_kebun SET status = ? WHERE id = ?',
      [CareActivityStatus.approved.dbValue, activityId],
    );

    final scheduleId = row['jadwal_id'] as String?;
    if (scheduleId != null) {
      final schedRow = await _db.getOptional(
        'SELECT * FROM jadwal_kebun WHERE id = ?',
        [scheduleId],
      );
      if (schedRow != null) {
        await _reminderScheduler.syncScheduleReminder(
          schedule: _mapSchedule(schedRow),
          plotName: row['nama_lahan'] as String,
          plotStatus: PlotStatus.fromDbValue(row['status_lahan'] as String),
          ownerApproved: true,
        );
      }
    }
  }

  /// Postpones an activity (e.g. rain or dry season) with a mandatory [reason]
  /// and [newPlannedDateYmd], moving the schedule's next date and replacing the
  /// local reminder (`UC-21-T1`, `T3`).
  Future<void> postponeActivity({
    required String activityId,
    required String newPlannedDateYmd,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Alasan penundaan wajib diisi');
    }
    parseYmdUtc(newPlannedDateYmd);

    final row = await _loadActivityWithPlot(activityId);
    final scheduleId = row['jadwal_id'] as String?;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE kegiatan_kebun
        SET rencana = ?, status = ?, alasan = ?
        WHERE id = ?
        ''',
        [
          newPlannedDateYmd,
          CareActivityStatus.postponed.dbValue,
          cleanReason,
          activityId,
        ],
      );
      if (scheduleId != null) {
        await tx.execute(
          'UPDATE jadwal_kebun SET tanggal_berikutnya = ? WHERE id = ?',
          [newPlannedDateYmd, scheduleId],
        );
      }
    });

    if (scheduleId != null) {
      final schedRow = await _db.getOptional(
        'SELECT * FROM jadwal_kebun WHERE id = ?',
        [scheduleId],
      );
      if (schedRow != null) {
        await _reminderScheduler.syncScheduleReminder(
          schedule: _mapSchedule(schedRow),
          plotName: row['nama_lahan'] as String,
          plotStatus: PlotStatus.fromDbValue(row['status_lahan'] as String),
          ownerApproved: true,
        );
      }
    }
  }

  /// Skips an activity (`dilewati`) with a reason and advances the recurring
  /// schedule's `tanggal_berikutnya` from the planned date (`UC-21-T1`).
  Future<String?> skipActivity({
    required String activityId,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Alasan melewati pekerjaan wajib diisi');
    }

    final row = await _loadActivityWithPlot(activityId);
    final scheduleId = row['jadwal_id'] as String?;
    String? nextDate;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE kegiatan_kebun
        SET status = ?, alasan = ?
        WHERE id = ?
        ''',
        [CareActivityStatus.skipped.dbValue, cleanReason, activityId],
      );
      if (scheduleId != null) {
        final sched = await tx.getOptional(
          'SELECT * FROM jadwal_kebun WHERE id = ?',
          [scheduleId],
        );
        if (sched != null) {
          nextDate = calculateNextDateAfterSkip(
            plannedDateYmd: row['rencana'] as String,
            intervalDays: sched['jarak_hari'] as int,
          );
          await tx.execute(
            'UPDATE jadwal_kebun SET tanggal_berikutnya = ? WHERE id = ?',
            [nextDate, scheduleId],
          );
        }
      }
    });

    if (scheduleId != null) {
      final schedRow = await _db.getOptional(
        'SELECT * FROM jadwal_kebun WHERE id = ?',
        [scheduleId],
      );
      if (schedRow != null) {
        await _reminderScheduler.syncScheduleReminder(
          schedule: _mapSchedule(schedRow),
          plotName: row['nama_lahan'] as String,
          plotStatus: PlotStatus.fromDbValue(row['status_lahan'] as String),
          ownerApproved: false,
        );
      }
    }

    return nextDate;
  }

  /// Marks an activity as completed (`selesai`) atomically (`UC-21`, `K2`, `K4`):
  /// - Validates camera photo OR `"tidak bisa memotret"` + reason (`K4`).
  /// - Validates manual fertilizer amount for fertilizing tasks.
  /// - Updates `kegiatan_kebun` (`selesai`, `status = 'selesai'`, photo, GPS,
  ///   `jumlah_pakai`, `satuan`, `alasan`).
  /// - Computes next `jadwal_kebun.tanggal_berikutnya` from [completedDateYmd]
  ///   (NOT planned date, `K2`).
  /// - Enqueues photo into `antrean_foto` if present.
  /// - Replaces the local device reminder with the new next date (`UC-21-T3`).
  Future<({CareActivity activity, String? nextScheduleDateYmd, bool photoOutsidePlot})>
  completeActivity({
    required String activityId,
    required String actorAccountId,
    required String deviceCode,
    String? completedDateYmd,
    String? photoPath,
    bool fromCamera = true,
    bool cannotPhotograph = false,
    String? cannotPhotographReason,
    double? lat,
    double? lng,
    bool isMockLocation = false,
    double? usedQuantity,
    String? unit,
  }) async {
    final row = await _loadActivityWithPlot(activityId);
    final taskName = row['pekerjaan'] as String;
    final plotLat = (row['plot_lat'] as num?)?.toDouble();
    final plotLng = (row['plot_lng'] as num?)?.toDouble();

    final validation = validateActivityCompletion(
      taskName: taskName,
      photoPath: photoPath,
      fromCamera: fromCamera,
      cannotPhotograph: cannotPhotograph,
      cannotPhotographReason: cannotPhotographReason,
      usedQuantity: usedQuantity,
      photoLat: lat,
      photoLng: lng,
      plotLat: plotLat,
      plotLng: plotLng,
    );
    if (!validation.isValid) {
      throw ArgumentError(validation.errorMessage);
    }

    final actualCompletedYmd = completedDateYmd ?? _todayYmd();
    parseYmdUtc(actualCompletedYmd);
    final cleanPhoto = (photoPath?.trim().isEmpty ?? true)
        ? null
        : photoPath!.trim();
    final cleanReason = (cannotPhotographReason?.trim().isEmpty ?? true)
        ? null
        : cannotPhotographReason!.trim();
    final cleanUnit = (unit?.trim().isEmpty ?? true) ? null : unit!.trim();
    final scheduleId = row['jadwal_id'] as String?;
    final now = _clock.nowIsoUtc();

    String? nextScheduleDate;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE kegiatan_kebun
        SET selesai = ?,
            status = ?,
            foto_path = ?,
            lat = ?,
            lng = ?,
            lokasi_tiruan = ?,
            jumlah_pakai = ?,
            satuan = ?,
            alasan = ?
        WHERE id = ?
        ''',
        [
          actualCompletedYmd,
          CareActivityStatus.done.dbValue,
          cleanPhoto,
          lat,
          lng,
          isMockLocation ? 1 : 0,
          usedQuantity,
          cleanUnit,
          cleanReason,
          activityId,
        ],
      );

      if (cleanPhoto != null) {
        final photoQueueId = _idGenerator.nextId();
        await tx.execute(
          '''
          INSERT INTO antrean_foto (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
          ) VALUES (?, ?, ?, ?, 'kegiatan_kebun', ?, ?, ?, 0, NULL)
          ''',
          [
            photoQueueId,
            now,
            actorAccountId,
            deviceCode,
            activityId,
            cleanPhoto,
            'kegiatan_kebun/$photoQueueId.jpg',
          ],
        );
      }

      if (scheduleId != null) {
        final sched = await tx.getOptional(
          'SELECT * FROM jadwal_kebun WHERE id = ?',
          [scheduleId],
        );
        if (sched != null) {
          // K2: Always calculate next date from ACTUAL completion date!
          nextScheduleDate = calculateNextScheduleDate(
            completedDateYmd: actualCompletedYmd,
            intervalDays: sched['jarak_hari'] as int,
          );
          await tx.execute(
            'UPDATE jadwal_kebun SET tanggal_berikutnya = ? WHERE id = ?',
            [nextScheduleDate, scheduleId],
          );
        }
      }
    });

    if (scheduleId != null) {
      final schedRow = await _db.getOptional(
        'SELECT * FROM jadwal_kebun WHERE id = ?',
        [scheduleId],
      );
      if (schedRow != null) {
        await _reminderScheduler.syncScheduleReminder(
          schedule: _mapSchedule(schedRow),
          plotName: row['nama_lahan'] as String,
          plotStatus: PlotStatus.fromDbValue(row['status_lahan'] as String),
          ownerApproved: false,
        );
      }
    }

    final updatedActivity = CareActivity(
      id: activityId,
      plotId: row['lahan_id'] as String,
      plotName: row['nama_lahan'] as String,
      commodity: PlotCommodity.fromDbValue(row['komoditas'] as String),
      scheduleId: scheduleId,
      taskName: taskName,
      plannedDateYmd: row['rencana'] as String,
      completedDateYmd: actualCompletedYmd,
      status: CareActivityStatus.done,
      photoPath: cleanPhoto,
      lat: lat,
      lng: lng,
      isMockLocation: isMockLocation,
      usedQuantity: usedQuantity,
      unit: cleanUnit,
      reason: cleanReason,
      createdAt: row['dibuat_pada'] as String,
    );

    return (
      activity: updatedActivity,
      nextScheduleDateYmd: nextScheduleDate,
      photoOutsidePlot: validation.photoOutsidePlot,
    );
  }

  /// Lists activities for a single plot sorted chronologically by planned date,
  /// evaluating overdue status (> 7 days) dynamically (`UC-21-T1`).
  Future<List<CareActivity>> listActivitiesForPlot(
    String plotId, {
    String? todayYmd,
  }) async {
    final today = todayYmd ?? _todayYmd();
    final rows = await _db.getAll(
      '''
      SELECT k.*, l.nama AS nama_lahan, l.komoditas
      FROM kegiatan_kebun k
      JOIN lahan l ON l.id = k.lahan_id
      WHERE k.lahan_id = ?
      ORDER BY k.rencana ASC, k.dibuat_pada ASC
      ''',
      [plotId],
    );
    return rows.map((r) => _mapActivity(r, today)).toList(growable: false);
  }

  /// Unified multi-plot activity list for a worker across all their active
  /// plots, sorted by date with each plot's name attached and optional
  /// [filterPlotId] (`UC-21`, `UC-21-T4`).
  Future<List<CareActivity>> listActivitiesForWorker({
    required String workerAccountId,
    String? filterPlotId,
    String? todayYmd,
  }) async {
    final today = todayYmd ?? _todayYmd();
    final params = <Object?>[workerAccountId];
    final plotFilterClause = filterPlotId != null ? 'AND k.lahan_id = ?' : '';
    if (filterPlotId != null) params.add(filterPlotId);

    final rows = await _db.getAll(
      '''
      SELECT k.*, l.nama AS nama_lahan, l.komoditas
      FROM kegiatan_kebun k
      JOIN lahan l ON l.id = k.lahan_id
      JOIN garapan g ON g.lahan_id = l.id
      WHERE g.penggarap_akun_id = ?
        AND g.status = 'aktif'
        $plotFilterClause
      ORDER BY k.rencana ASC, l.nama ASC
      ''',
      params,
    );
    return rows.map((r) => _mapActivity(r, today)).toList(growable: false);
  }

  /// Synchronizes all active local reminders for a worker across their active
  /// plots (for offline / airplane mode firing 3 days prior, `K3`).
  Future<List<ScheduledLocalReminder>> syncAllWorkerReminders({
    required String workerAccountId,
  }) async {
    final rows = await _db.getAll(
      '''
      SELECT j.*, l.nama AS nama_lahan, l.status AS status_lahan
      FROM jadwal_kebun j
      JOIN lahan l ON l.id = j.lahan_id
      JOIN garapan g ON g.lahan_id = l.id
      WHERE g.penggarap_akun_id = ?
        AND g.status = 'aktif'
      ''',
      [workerAccountId],
    );

    final scheduled = <ScheduledLocalReminder>[];
    for (final row in rows) {
      final schedule = _mapSchedule(row);
      final activityRow = schedule.nextDateYmd == null
          ? null
          : await _db.getOptional(
              '''
              SELECT status FROM kegiatan_kebun
              WHERE jadwal_id = ? AND rencana = ?
              ORDER BY dibuat_pada DESC LIMIT 1
              ''',
              [schedule.id, schedule.nextDateYmd],
            );
      final approved =
          activityRow != null &&
          activityRow['status'] == CareActivityStatus.approved.dbValue;

      final rem = await _reminderScheduler.syncScheduleReminder(
        schedule: schedule,
        plotName: row['nama_lahan'] as String,
        plotStatus: PlotStatus.fromDbValue(row['status_lahan'] as String),
        ownerApproved: approved,
      );
      if (rem != null) scheduled.add(rem);
    }
    return scheduled;
  }

  Future<Map<String, dynamic>> _loadActivityWithPlot(String activityId) async {
    final row = await _db.getOptional(
      '''
      SELECT k.*,
             l.pemilik_akun_id,
             l.nama AS nama_lahan,
             l.komoditas,
             l.status AS status_lahan,
             l.lat AS plot_lat,
             l.lng AS plot_lng
      FROM kegiatan_kebun k
      JOIN lahan l ON l.id = k.lahan_id
      WHERE k.id = ?
      ''',
      [activityId],
    );
    if (row == null) {
      throw StateError('Kegiatan kebun tidak ditemukan: $activityId');
    }
    return row;
  }

  PlotSchedule _mapSchedule(Map<String, dynamic> row) {
    return PlotSchedule(
      id: row['id'] as String,
      plotId: row['lahan_id'] as String,
      taskName: row['pekerjaan'] as String,
      intervalDays: row['jarak_hari'] as int,
      nextDateYmd: row['tanggal_berikutnya'] as String?,
      estimatedCostRupiah: row['perkiraan_biaya'] as int?,
      active: (row['aktif'] as int?) == 1,
      createdAt: row['dibuat_pada'] as String,
    );
  }

  CareActivity _mapActivity(Map<String, dynamic> row, String todayYmd) {
    final storedStatus = CareActivityStatus.fromDbValue(
      row['status'] as String,
    );
    final plannedDate = row['rencana'] as String;
    final effectiveStatus = evaluateEffectiveActivityStatus(
      storedStatus: storedStatus,
      plannedDateYmd: plannedDate,
      todayYmd: todayYmd,
    );
    return CareActivity(
      id: row['id'] as String,
      plotId: row['lahan_id'] as String,
      plotName: row['nama_lahan'] as String?,
      commodity: row['komoditas'] != null
          ? PlotCommodity.fromDbValue(row['komoditas'] as String)
          : null,
      scheduleId: row['jadwal_id'] as String?,
      taskName: row['pekerjaan'] as String,
      plannedDateYmd: plannedDate,
      completedDateYmd: row['selesai'] as String?,
      status: effectiveStatus,
      photoPath: row['foto_path'] as String?,
      lat: (row['lat'] as num?)?.toDouble(),
      lng: (row['lng'] as num?)?.toDouble(),
      isMockLocation: (row['lokasi_tiruan'] as int?) == 1,
      usedQuantity: (row['jumlah_pakai'] as num?)?.toDouble(),
      unit: row['satuan'] as String?,
      reason: row['alasan'] as String?,
      createdAt: row['dibuat_pada'] as String,
    );
  }
}

final calendarRepositoryProvider = Provider<CalendarRepository>((ref) {
  return CalendarRepository(
    db: ref.watch(databaseProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
    reminderScheduler: ref.watch(localReminderSchedulerProvider),
  );
});
