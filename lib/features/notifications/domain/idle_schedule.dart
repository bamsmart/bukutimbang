import 'package:bukutimbang/features/notifications/domain/notification_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';

/// Answers a worker can choose on the Answer Idle Schedule screen (`UC-20-T5`).
enum IdleScheduleAnswer {
  notHarvested('belum_panen'),
  held('ditahan'),
  alreadySold('sudah_dijual');

  final String dbValue;
  const IdleScheduleAnswer(this.dbValue);

  static IdleScheduleAnswer fromDbValue(String raw) {
    return IdleScheduleAnswer.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => IdleScheduleAnswer.notHarvested,
    );
  }
}

/// Number of days after worker idle reminder before owner is notified (K2: day 15 -> day 17).
const int kOwnerIdleEscalationDelayDays = 2;

/// Number of days an unsold harvest waits before reminding the worker (`UC-20-T3`).
const int kUnsoldHarvestReminderDays = 7;

/// Input snapshot for evaluating one active tenancy's idle schedule (`UC-20-T3`).
class TenancyIdleCheckInput {
  final String plotId;
  final String plotName;
  final PlotStatus plotStatus;
  final int maxIdleDays;
  final String tenancyId;
  final TenancyStatus tenancyStatus;
  final String ownerAccountId;
  final String? workerAccountId;

  /// Latest valid sale date (`YYYY-MM-DD`) for THIS tenancy, or tenancy start
  /// date if never sold yet.
  final String referenceDateYmd;

  /// If worker marked harvest held with a new target date (`YYYY-MM-DD`),
  /// reminders pause until after that date.
  final String? heldUntilDateYmd;

  /// True if worker already answered this idle window via `kabar_panen`
  /// (including UC-32 weekly "tidak panen" answer).
  final bool answeredForCurrentWindow;

  /// Date (`YYYY-MM-DD`) when worker was reminded for this idle window, if any.
  final String? workerRemindedDateYmd;

  /// Already-sent deduplication keys (`"$accountId|$type|$windowKey"`).
  final Set<String> sentNotificationKeys;

  const TenancyIdleCheckInput({
    required this.plotId,
    required this.plotName,
    required this.plotStatus,
    required this.maxIdleDays,
    required this.tenancyId,
    required this.tenancyStatus,
    required this.ownerAccountId,
    this.workerAccountId,
    required this.referenceDateYmd,
    this.heldUntilDateYmd,
    this.answeredForCurrentWindow = false,
    this.workerRemindedDateYmd,
    this.sentNotificationKeys = const {},
  });
}

/// One notification emitted by the daily check (`UC-20-T3`) with its
/// deduplication key so the same idle window never fires twice.
class ScheduledNotificationAlert {
  final String dedupKey;
  final SafeNotificationPayload payload;

  const ScheduledNotificationAlert({
    required this.dedupKey,
    required this.payload,
  });
}

/// Evaluates daily idle schedule reminders per tenancy (`UC-20-T3`, K1–K5):
/// - Resting / closed plots -> NO alerts (K3).
/// - Non-active tenancies -> NO alerts.
/// - Held until a future date or already answered -> NO alerts.
/// - Days idle <= `maxIdleDays` (e.g. day 14 of 14) -> NO alerts.
/// - Days idle > `maxIdleDays` (e.g. day 15 of 14):
///   - If worker has an account: alert ONLY worker first (K1).
///   - If worker has NO account: alert owner directly.
/// - Once worker was reminded >= 2 days ago (e.g. day 17) without answering ->
///   alert owner ONCE (K2).
/// - Independent per tenancy -> K4 (two plots) and K5 (two workers on one plot)
///   automatically fire ONLY for the idle tenancy!
List<ScheduledNotificationAlert> evaluateIdleScheduleAlerts({
  required List<TenancyIdleCheckInput> tenancies,
  required DateTime todayUtc,
}) {
  final today = DateTime.utc(todayUtc.year, todayUtc.month, todayUtc.day);
  final alerts = <ScheduledNotificationAlert>[];

  for (final t in tenancies) {
    // K3: resting or closed plots receive no reminders
    if (t.plotStatus != PlotStatus.active) continue;
    if (t.tenancyStatus != TenancyStatus.active) continue;
    if (t.answeredForCurrentWindow) continue;

    // Respect held-until target date
    if (t.heldUntilDateYmd != null && t.heldUntilDateYmd!.isNotEmpty) {
      final heldUntil =
          DateTime.parse('${t.heldUntilDateYmd!.substring(0, 10)}T00:00:00Z');
      if (!today.isAfter(heldUntil)) continue;
    }

    final refDate =
        DateTime.parse('${t.referenceDateYmd.substring(0, 10)}T00:00:00Z');
    final idleDays = today.difference(refDate).inDays;

    // Day <= maxIdleDays (e.g. day 14 when limit is 14) -> not yet idle
    if (idleDays <= t.maxIdleDays) continue;

    final windowKey = '${t.tenancyId}:${t.referenceDateYmd}';

    // Worker without account -> notify owner directly
    if (t.workerAccountId == null || t.workerAccountId!.isEmpty) {
      final key =
          '${t.ownerAccountId}|${NotificationType.idleScheduleOwner.dbValue}|$windowKey';
      if (!t.sentNotificationKeys.contains(key)) {
        alerts.add(
          ScheduledNotificationAlert(
            dedupKey: key,
            payload: buildSafeNotificationPayload(
              recipientAccountId: t.ownerAccountId,
              type: NotificationType.idleScheduleOwner,
              plotName: t.plotName,
              title: 'Pengingat jadwal kebun',
              body:
                  '${t.plotName} belum ada penjualan ${t.maxIdleDays} hari. Apakah panen sedang ditunda?',
            ),
          ),
        );
      }
      continue;
    }

    // K1: Ask worker first on day maxIdleDays + 1 (e.g. day 15)
    final workerKey =
        '${t.workerAccountId}|${NotificationType.idleScheduleWorker.dbValue}|$windowKey';
    if (t.workerRemindedDateYmd == null &&
        !t.sentNotificationKeys.contains(workerKey)) {
      alerts.add(
        ScheduledNotificationAlert(
          dedupKey: workerKey,
          payload: buildSafeNotificationPayload(
            recipientAccountId: t.workerAccountId!,
            type: NotificationType.idleScheduleWorker,
            plotName: t.plotName,
            title: 'Kabar panen kebun',
            body:
                '${t.plotName} belum ada penjualan ${t.maxIdleDays} hari. Apakah panen ditunda?',
          ),
        ),
      );
      continue;
    }

    // K2: 2 days after worker reminder without answer (e.g. day 17) -> ONE owner alert
    if (t.workerRemindedDateYmd != null) {
      final remindedAt = DateTime.parse(
        '${t.workerRemindedDateYmd!.substring(0, 10)}T00:00:00Z',
      );
      final waitedDays = today.difference(remindedAt).inDays;
      if (waitedDays >= kOwnerIdleEscalationDelayDays) {
        final ownerKey =
            '${t.ownerAccountId}|${NotificationType.idleScheduleOwner.dbValue}|$windowKey';
        if (!t.sentNotificationKeys.contains(ownerKey)) {
          alerts.add(
            ScheduledNotificationAlert(
              dedupKey: ownerKey,
              payload: buildSafeNotificationPayload(
                recipientAccountId: t.ownerAccountId,
                type: NotificationType.idleScheduleOwner,
                plotName: t.plotName,
                title: 'Kabar jadwal kosong',
                body:
                    '${t.plotName} belum ada penjualan ${t.maxIdleDays} hari dan penggarap belum menjawab. Apakah ada kendala di kebun?',
              ),
            ),
          );
        }
      }
    }
  }

  return alerts;
}

/// Input for daily remittance due / overdue checks (`UC-20-T3`).
class RemittanceReminderInput {
  final String plotReceiptId;
  final String plotName;
  final String ownerAccountId;
  final String? workerAccountId;
  final String deadlineStartYmd;
  final int maxRemitDays;
  final int remainingOwnerShareRupiah;
  final Set<String> sentNotificationKeys;

  const RemittanceReminderInput({
    required this.plotReceiptId,
    required this.plotName,
    required this.ownerAccountId,
    this.workerAccountId,
    required this.deadlineStartYmd,
    required this.maxRemitDays,
    required this.remainingOwnerShareRupiah,
    this.sentNotificationKeys = const {},
  });
}

/// Evaluates remittance due-today (worker) and overdue (owner) alerts (`UC-20-T3`).
/// Notice: NEVER includes Rupiah figures in lock-screen text!
List<ScheduledNotificationAlert> evaluateRemittanceReminders({
  required List<RemittanceReminderInput> items,
  required DateTime todayUtc,
}) {
  final today = DateTime.utc(todayUtc.year, todayUtc.month, todayUtc.day);
  final alerts = <ScheduledNotificationAlert>[];

  for (final item in items) {
    if (item.remainingOwnerShareRupiah <= 0) continue;
    final start =
        DateTime.parse('${item.deadlineStartYmd.substring(0, 10)}T00:00:00Z');
    final elapsed = today.difference(start).inDays;

    if (elapsed == item.maxRemitDays &&
        item.workerAccountId != null &&
        item.workerAccountId!.isNotEmpty) {
      final key =
          '${item.workerAccountId}|${NotificationType.remittanceDueToday.dbValue}|${item.plotReceiptId}';
      if (!item.sentNotificationKeys.contains(key)) {
        alerts.add(
          ScheduledNotificationAlert(
            dedupKey: key,
            payload: buildSafeNotificationPayload(
              recipientAccountId: item.workerAccountId!,
              type: NotificationType.remittanceDueToday,
              plotName: item.plotName,
              title: 'Pengingat batas setor',
              body:
                  'Hari ini batas akhir setor bagi hasil ${item.plotName}. Apakah setoran sudah dikirim?',
            ),
          ),
        );
      }
    } else if (elapsed > item.maxRemitDays) {
      final lateDays = elapsed - item.maxRemitDays;
      final key =
          '${item.ownerAccountId}|${NotificationType.remittanceLate.dbValue}|${item.plotReceiptId}';
      if (!item.sentNotificationKeys.contains(key)) {
        alerts.add(
          ScheduledNotificationAlert(
            dedupKey: key,
            payload: buildSafeNotificationPayload(
              recipientAccountId: item.ownerAccountId,
              type: NotificationType.remittanceLate,
              plotName: item.plotName,
              title: 'Setoran melewati batas hari',
              body:
                  'Bagi hasil ${item.plotName} sudah melewati batas setor $lateDays hari. Apakah setoran sudah diterima?',
            ),
          ),
        );
      }
    }
  }
  return alerts;
}

/// Evaluates >7-day unsold harvest reminders (`UC-20-T3`).
List<ScheduledNotificationAlert> evaluateUnsoldHarvestReminders({
  required List<
      ({
        String harvestId,
        String plotName,
        String workerAccountId,
        String harvestDateYmd,
      })>
  unsoldHarvests,
  required DateTime todayUtc,
  Set<String> sentNotificationKeys = const {},
}) {
  final today = DateTime.utc(todayUtc.year, todayUtc.month, todayUtc.day);
  final alerts = <ScheduledNotificationAlert>[];

  for (final h in unsoldHarvests) {
    final harvested =
        DateTime.parse('${h.harvestDateYmd.substring(0, 10)}T00:00:00Z');
    final ageDays = today.difference(harvested).inDays;
    if (ageDays <= kUnsoldHarvestReminderDays) continue;

    final key =
        '${h.workerAccountId}|${NotificationType.unsoldHarvestPrompt.dbValue}|${h.harvestId}';
    if (sentNotificationKeys.contains(key)) continue;

    alerts.add(
      ScheduledNotificationAlert(
        dedupKey: key,
        payload: buildSafeNotificationPayload(
          recipientAccountId: h.workerAccountId,
          type: NotificationType.unsoldHarvestPrompt,
          plotName: h.plotName,
          title: 'Kabar hasil panen',
          body:
              'Panen ${h.plotName} sudah lebih dari $kUnsoldHarvestReminderDays hari belum tercatat terjual. Apakah hasil masih disimpan?',
        ),
      ),
    );
  }
  return alerts;
}
