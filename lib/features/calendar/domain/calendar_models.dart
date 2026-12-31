import 'package:bukutimbang/features/garden/domain/auto_checks.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';

/// Standard thresholds from `UC-21`.
const int kOwnerApprovalLeadDays = 14;
const int kWorkerReminderLeadDays = 3;
const int kTaskOverdueGraceDays = 7;

/// Status values stored in `kegiatan_kebun.status` (`UC-21`).
enum CareActivityStatus {
  scheduled('terjadwal'),
  approved('disetujui'),
  unapproved('belum_disetujui'),
  postponed('ditunda'),
  skipped('dilewati'),
  done('selesai'),
  overdue('terlambat');

  final String dbValue;
  const CareActivityStatus(this.dbValue);

  static CareActivityStatus fromDbValue(String raw) {
    return CareActivityStatus.values.firstWhere(
      (s) => s.dbValue == raw,
      orElse: () => CareActivityStatus.scheduled,
    );
  }
}

/// Template for a default recurring plantation care schedule (`UC-21-T2`).
class DefaultScheduleTemplate {
  final String taskName;
  final int intervalDays;

  const DefaultScheduleTemplate({
    required this.taskName,
    required this.intervalDays,
  });
}

/// Returns the exact default schedules per commodity required by `UC-21` (`T2`, `K1`):
/// - **Rubber (`karet`)** — 4 schedules:
///   Pemupukan 182, Penyiangan 90, Periksa hama 30, Alat dan jalan 365.
/// - **Oil palm (`sawit`)** — 6 schedules:
///   Pemupukan 182, Piringan 60, Gawangan 90, Pangkas pelepah 240,
///   Periksa hama 30, Alat dan jalan 365.
List<DefaultScheduleTemplate> defaultSchedulesForCommodity(
  PlotCommodity commodity,
) {
  return switch (commodity) {
    PlotCommodity.rubber => const [
      DefaultScheduleTemplate(taskName: 'Pemupukan', intervalDays: 182),
      DefaultScheduleTemplate(taskName: 'Penyiangan', intervalDays: 90),
      DefaultScheduleTemplate(taskName: 'Periksa hama', intervalDays: 30),
      DefaultScheduleTemplate(taskName: 'Alat dan jalan', intervalDays: 365),
    ],
    PlotCommodity.oilPalm => const [
      DefaultScheduleTemplate(taskName: 'Pemupukan', intervalDays: 182),
      DefaultScheduleTemplate(taskName: 'Piringan', intervalDays: 60),
      DefaultScheduleTemplate(taskName: 'Gawangan', intervalDays: 90),
      DefaultScheduleTemplate(taskName: 'Pangkas pelepah', intervalDays: 240),
      DefaultScheduleTemplate(taskName: 'Periksa hama', intervalDays: 30),
      DefaultScheduleTemplate(taskName: 'Alat dan jalan', intervalDays: 365),
    ],
  };
}

/// A recurring schedule row (`jadwal_kebun`).
class PlotSchedule {
  final String id;
  final String plotId;
  final String taskName;
  final int intervalDays;
  final String? nextDateYmd;
  final int? estimatedCostRupiah;
  final bool active;
  final String createdAt;

  const PlotSchedule({
    required this.id,
    required this.plotId,
    required this.taskName,
    required this.intervalDays,
    this.nextDateYmd,
    this.estimatedCostRupiah,
    required this.active,
    required this.createdAt,
  });

  bool get isFertilizing => isFertilizingTask(taskName);
  bool get isPestCheck => isPestCheckTask(taskName);
}

/// One scheduled or ad-hoc care activity row (`kegiatan_kebun`).
class CareActivity {
  final String id;
  final String plotId;
  final String? plotName;
  final PlotCommodity? commodity;
  final String? scheduleId;
  final String taskName;
  final String plannedDateYmd;
  final String? completedDateYmd;
  final CareActivityStatus status;
  final String? photoPath;
  final double? lat;
  final double? lng;
  final bool isMockLocation;
  final double? usedQuantity;
  final String? unit;
  final String? reason;
  final String createdAt;

  const CareActivity({
    required this.id,
    required this.plotId,
    this.plotName,
    this.commodity,
    this.scheduleId,
    required this.taskName,
    required this.plannedDateYmd,
    this.completedDateYmd,
    required this.status,
    this.photoPath,
    this.lat,
    this.lng,
    this.isMockLocation = false,
    this.usedQuantity,
    this.unit,
    this.reason,
    required this.createdAt,
  });

  bool get isFertilizing => isFertilizingTask(taskName);
  bool get isRubberPestCheck =>
      commodity == PlotCommodity.rubber && isPestCheckTask(taskName);
  bool get isWithoutPhoto => photoPath == null || photoPath!.trim().isEmpty;
}

/// Matches Indonesian fertilizer task names (`Pemupukan`, `Pupuk`, etc.).
bool isFertilizingTask(String taskName) {
  final lower = taskName.toLowerCase();
  return lower.contains('pupuk') || lower.contains('mupuk');
}

/// Matches monthly pest check task (`Periksa hama`), which for rubber asks for
/// close-up tapping-panel ("bidang sadap") photos (`UC-21`).
bool isPestCheckTask(String taskName) {
  return taskName.toLowerCase().contains('hama');
}

/// Parses `YYYY-MM-DD` to a UTC [DateTime].
DateTime parseYmdUtc(String ymd) {
  final parts = ymd.split('-');
  if (parts.length != 3) {
    throw ArgumentError.value(ymd, 'ymd', 'Tanggal harus berformat YYYY-MM-DD');
  }
  return DateTime.utc(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

/// True for a real calendar date typed as `YYYY-MM-DD`.
bool isValidYmd(String ymd) =>
    RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(ymd) &&
    formatYmdUtc(parseYmdUtc(ymd)) == ymd;

/// Formats a UTC [DateTime] as `YYYY-MM-DD`.
String formatYmdUtc(DateTime dt) {
  final utc = dt.toUtc();
  return '${utc.year.toString().padLeft(4, '0')}-'
      '${utc.month.toString().padLeft(2, '0')}-'
      '${utc.day.toString().padLeft(2, '0')}';
}

/// Adds [days] calendar days to [baseDateYmd] (`YYYY-MM-DD`).
String addDaysYmd(String baseDateYmd, int days) {
  final base = parseYmdUtc(baseDateYmd);
  final next = DateTime.utc(base.year, base.month, base.day + days);
  return formatYmdUtc(next);
}

/// Whole calendar days between [fromYmd] and [toYmd] (`toYmd - fromYmd`).
int diffDaysYmd(String fromYmd, String toYmd) {
  return parseYmdUtc(toYmd).difference(parseYmdUtc(fromYmd)).inDays;
}

/// Computes the next schedule date from the **actual completion date** (`K2`),
/// NOT the originally planned date (`UC-21-T1`).
///
/// Example (`K2`): planned `2026-07-01`, completed `2026-07-10`, interval `182`
/// -> next date = `2026-07-10` + 182 days = `2027-01-08`.
String calculateNextScheduleDate({
  required String completedDateYmd,
  required int intervalDays,
}) {
  if (intervalDays <= 0) {
    throw ArgumentError.value(
      intervalDays,
      'intervalDays',
      'Jarak ulang harus > 0 hari',
    );
  }
  return addDaysYmd(completedDateYmd, intervalDays);
}

/// Computes the next schedule date when a task is skipped (`dilewati`):
/// advances from the planned date by [intervalDays] (`UC-21-T1`).
String calculateNextDateAfterSkip({
  required String plannedDateYmd,
  required int intervalDays,
}) {
  if (intervalDays <= 0) {
    throw ArgumentError.value(
      intervalDays,
      'intervalDays',
      'Jarak ulang harus > 0 hari',
    );
  }
  return addDaysYmd(plannedDateYmd, intervalDays);
}

/// Evaluates the effective status of an activity on [todayYmd] (`UC-21-T1`):
/// - Terminal states (`selesai`, `dilewati`) remain unchanged.
/// - Open states (`terjadwal`, `disetujui`, `belum_disetujui`, `ditunda`,
///   `terlambat`) become [CareActivityStatus.overdue] once
///   `todayYmd - plannedDateYmd > 7` days (`kTaskOverdueGraceDays`) without update.
CareActivityStatus evaluateEffectiveActivityStatus({
  required CareActivityStatus storedStatus,
  required String plannedDateYmd,
  required String todayYmd,
  int overdueGraceDays = kTaskOverdueGraceDays,
}) {
  if (storedStatus == CareActivityStatus.done ||
      storedStatus == CareActivityStatus.skipped) {
    return storedStatus;
  }
  final daysLate = diffDaysYmd(plannedDateYmd, todayYmd);
  if (daysLate > overdueGraceDays) {
    return CareActivityStatus.overdue;
  }
  return storedStatus;
}

/// Returns whether a schedule should send reminders/approval prompts given
/// the parent plot's lifecycle status (`UC-21`):
/// - `aktif`: active schedules send reminders.
/// - `istirahat`: ONLY schedules explicitly kept active by the owner send reminders.
/// - `berhenti` / `pindah_pemilik`: NEVER send anything.
bool shouldSendScheduleNotifications({
  required PlotStatus plotStatus,
  required bool scheduleActive,
}) {
  if (plotStatus == PlotStatus.closed || plotStatus == PlotStatus.transferred) {
    return false;
  }
  return scheduleActive;
}

/// Checks whether a photo taken at ([photoLat], [photoLng]) is outside the plot
/// boundary (> 1 km from plot coordinates) (`UC-21`).
bool isCarePhotoOutsidePlot({
  required double? photoLat,
  required double? photoLng,
  required double? plotLat,
  required double? plotLng,
}) {
  if (photoLat == null ||
      photoLng == null ||
      plotLat == null ||
      plotLng == null) {
    return false;
  }
  final distance = haversineMeters(
    lat1: photoLat,
    lng1: photoLng,
    lat2: plotLat,
    lng2: plotLng,
  );
  return distance > kMaxDistanceFromPlotMeters;
}

/// Validation result for completing a care activity (`K4`, `UC-21`).
class ActivityCompletionValidation {
  final bool isValid;
  final String? errorMessage;
  final bool photoOutsidePlot;

  const ActivityCompletionValidation({
    required this.isValid,
    this.errorMessage,
    this.photoOutsidePlot = false,
  });
}

/// Validates worker submission when tapping "Selesai" (`UC-21`, `K4`):
/// - Photo MUST come from the in-app camera (`photoPath` non-empty and
///   `fromCamera == true`), UNLESS [cannotPhotograph] is true AND
///   [cannotPhotographReason] is non-empty (`K4`).
/// - For fertilizing tasks, [usedQuantity] MUST be manually entered (> 0) —
///   never auto-filled (`UC-21`).
ActivityCompletionValidation validateActivityCompletion({
  required String taskName,
  required String? photoPath,
  required bool fromCamera,
  required bool cannotPhotograph,
  required String? cannotPhotographReason,
  required double? usedQuantity,
  double? photoLat,
  double? photoLng,
  double? plotLat,
  double? plotLng,
}) {
  final hasPhoto = photoPath != null && photoPath.trim().isNotEmpty;
  if (hasPhoto && !fromCamera) {
    return const ActivityCompletionValidation(
      isValid: false,
      errorMessage: 'Foto pekerjaan hanya boleh dari kamera aplikasi.',
    );
  }
  if (!hasPhoto) {
    final cleanReason = cannotPhotographReason?.trim() ?? '';
    if (!cannotPhotograph || cleanReason.isEmpty) {
      return const ActivityCompletionValidation(
        isValid: false,
        errorMessage:
            'Foto pekerjaan wajib diambil, kecuali memilih "tidak bisa memotret" dan mengisi alasan.',
      );
    }
  }
  if (isFertilizingTask(taskName)) {
    if (usedQuantity == null || usedQuantity <= 0) {
      return const ActivityCompletionValidation(
        isValid: false,
        errorMessage: 'Isi jumlah pupuk yang ditebar.',
      );
    }
  }
  final outside = isCarePhotoOutsidePlot(
    photoLat: photoLat,
    photoLng: photoLng,
    plotLat: plotLat,
    plotLng: plotLng,
  );
  return ActivityCompletionValidation(
    isValid: true,
    photoOutsidePlot: outside,
  );
}

/// Exception thrown when a non-owner attempts an owner-only schedule action
/// (such as changing recurrence interval) (`UC-21-T4`).
class OwnerOnlyScheduleException implements Exception {
  final String message;
  const OwnerOnlyScheduleException([
    this.message = 'Hanya pemilik kebun yang dapat mengubah jadwal.',
  ]);

  @override
  String toString() => 'OwnerOnlyScheduleException: $message';
}
