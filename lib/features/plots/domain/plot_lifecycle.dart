import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';

/// Stop-request reminder & timeout thresholds (`UC-24`, `T7`, `K6`).
const int kStopReminderFirstDay = 3;
const int kStopReminderSecondDay = 7;
const int kStopUnilateralTimeoutDays = 14;

/// Reasons stored in `garapan.cara_berhenti` (`UC-24`).
enum TenancyStopReason {
  terminated('diberhentikan'),
  resigned('mengundurkan_diri'),
  deceased('meninggal'),
  plotClosed('lahan_berhenti'),
  temporaryEnded('pengganti_berakhir');

  final String dbValue;
  const TenancyStopReason(this.dbValue);

  static TenancyStopReason? fromDbValue(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final v in TenancyStopReason.values) {
      if (v.dbValue == raw) return v;
    }
    return null;
  }
}

/// Validates legal `lahan.status` transitions (`UC-24-T1`).
///
/// Allowed:
/// - `aktif` -> `istirahat`, `berhenti`, `pindah_pemilik`
/// - `istirahat` -> `aktif`, `berhenti`, `pindah_pemilik`
/// Disallowed:
/// - Any transition out of terminal states (`berhenti`, `pindah_pemilik`)
/// - Same-state no-op transitions
bool canTransitionPlotStatus({
  required PlotStatus from,
  required PlotStatus to,
}) {
  if (from == to) return false;
  return switch (from) {
    PlotStatus.active =>
      to == PlotStatus.resting ||
          to == PlotStatus.closed ||
          to == PlotStatus.transferred,
    PlotStatus.resting =>
      to == PlotStatus.active ||
          to == PlotStatus.closed ||
          to == PlotStatus.transferred,
    PlotStatus.closed => false,
    PlotStatus.transferred => false,
  };
}

/// Throws [StateError] if [from] -> [to] is not a valid `lahan.status` transition.
void assertValidPlotStatusTransition({
  required PlotStatus from,
  required PlotStatus to,
}) {
  if (!canTransitionPlotStatus(from: from, to: to)) {
    throw StateError(
      'Perpindahan status lahan dari ${from.dbValue} ke ${to.dbValue} tidak diizinkan.',
    );
  }
}

/// Validates legal `garapan.status` transitions (`UC-24-T1`).
///
/// Allowed:
/// - `menunggu` -> `aktif`, `selesai` (when rejected/cancelled before start)
/// - `aktif` -> `penyelesaian`, `belum_sepakat` (after 14d unanswered stop, `K6`)
/// - `penyelesaian` -> `selesai`, `belum_sepakat`
/// - `belum_sepakat` -> `selesai` (once both parties later agree)
/// Disallowed:
/// - Any transition out of terminal `selesai`
/// - Jumping directly from `aktif` to `selesai` without settlement
/// - Re-activating a `penyelesaian` or `belum_sepakat` tenancy
bool canTransitionTenancyStatus({
  required TenancyStatus from,
  required TenancyStatus to,
}) {
  if (from == to) return false;
  return switch (from) {
    TenancyStatus.waiting =>
      to == TenancyStatus.active || to == TenancyStatus.finished,
    TenancyStatus.active =>
      to == TenancyStatus.settling || to == TenancyStatus.disputed,
    TenancyStatus.settling =>
      to == TenancyStatus.finished || to == TenancyStatus.disputed,
    TenancyStatus.disputed => to == TenancyStatus.finished,
    TenancyStatus.finished => false,
  };
}

/// Throws [StateError] if [from] -> [to] is not a valid `garapan.status` transition.
void assertValidTenancyStatusTransition({
  required TenancyStatus from,
  required TenancyStatus to,
}) {
  if (!canTransitionTenancyStatus(from: from, to: to)) {
    throw StateError(
      'Perpindahan status garapan dari ${from.dbValue} ke ${to.dbValue} tidak diizinkan.',
    );
  }
}

/// Evaluates whether monitoring & reminders should be paused for [plotStatus]
/// (`UC-24-T6`).
bool isMonitoringPausedForPlot(PlotStatus plotStatus) {
  return plotStatus == PlotStatus.resting ||
      plotStatus == PlotStatus.closed ||
      plotStatus == PlotStatus.transferred;
}

/// Progress of a pending stop request (`Ajukan berhenti`, `UC-24-T7`, `K6`).
class StopRequestProgress {
  final int daysWaiting;
  final bool shouldSendDay3Reminder;
  final bool shouldSendDay7Reminder;
  final bool canUnilaterallyStop;

  const StopRequestProgress({
    required this.daysWaiting,
    required this.shouldSendDay3Reminder,
    required this.shouldSendDay7Reminder,
    required this.canUnilaterallyStop,
  });
}

/// Evaluates elapsed waiting days for an unanswered stop request (`UC-24-T7`, `K6`).
StopRequestProgress evaluateStopRequestProgress({
  required String requestedAtDateYmd,
  required String todayYmd,
}) {
  final days = diffDaysYmd(requestedAtDateYmd, todayYmd);
  return StopRequestProgress(
    daysWaiting: days < 0 ? 0 : days,
    shouldSendDay3Reminder: days >= kStopReminderFirstDay && days < kStopReminderSecondDay,
    shouldSendDay7Reminder:
        days >= kStopReminderSecondDay && days < kStopUnilateralTimeoutDays,
    canUnilaterallyStop: days >= kStopUnilateralTimeoutDays,
  );
}

/// Result of checking a delayed harvest report against `garapan.berhenti` (`K2`).
class HarvestStopDateCheck {
  final bool accepted;
  final bool sentAfterStopBadge;
  final String? rejectReason;

  const HarvestStopDateCheck({
    required this.accepted,
    this.sentAfterStopBadge = false,
    this.rejectReason,
  });
}

/// Checks whether a harvest report dated [harvestDateYmd] synced on [syncDateYmd]
/// is allowed when a tenancy stopped on [stopDateYmd] (`UC-24`, `K2`, `T4`).
///
/// - If `stopDateYmd == null`: accepted normally.
/// - If `harvestDateYmd <= stopDateYmd`: accepted; stamped `"terkirim setelah berhenti"`
///   when `syncDateYmd > stopDateYmd` (`K2`: stop Jul 10, harvest Jul 9, sync Jul 12 -> accepted with badge).
/// - If `harvestDateYmd > stopDateYmd`: REJECTED!
HarvestStopDateCheck evaluateHarvestAgainstStopDate({
  required String harvestDateYmd,
  required String syncDateYmd,
  required String? stopDateYmd,
}) {
  if (stopDateYmd == null || stopDateYmd.isEmpty) {
    return const HarvestStopDateCheck(accepted: true);
  }
  if (harvestDateYmd.compareTo(stopDateYmd) > 0) {
    return const HarvestStopDateCheck(
      accepted: false,
      rejectReason: 'Panen setelah tanggal berhenti garapan ditolak.',
    );
  }
  final lateSync = syncDateYmd.compareTo(stopDateYmd) > 0;
  return HarvestStopDateCheck(
    accepted: true,
    sentAfterStopBadge: lateSync,
  );
}

/// Checks whether a former worker may record a sale for an existing harvest
/// after `garapan.berhenti` (`UC-24`, `K5`, `T8`).
///
/// Allowed during `penyelesaian` or `belum_sepakat` ONLY if the harvest
/// occurred on or before `stopDateYmd` (and uses the share rule active on
/// `harvestDateYmd`).
bool canRecordPostStopSaleForHarvest({
  required TenancyStatus tenancyStatus,
  required String? stopDateYmd,
  required String harvestDateYmd,
}) {
  if (stopDateYmd == null || stopDateYmd.isEmpty) return true;
  if (tenancyStatus == TenancyStatus.finished) return false;
  return harvestDateYmd.compareTo(stopDateYmd) <= 0;
}

/// Checks whether a temporary replacement tenancy (`penggarap pengganti`) has
/// passed its configured end date (`UC-24-T5`).
bool isTemporaryReplacementExpired({
  required String endDateYmd,
  required String todayYmd,
}) {
  return todayYmd.compareTo(endDateYmd) > 0;
}
