import 'package:bukutimbang/app/router.dart';

/// Notification categories stored in `pemberitahuan.jenis` (`UC-20-T2`, `T4`).
enum NotificationType {
  receiptArrived('nota_masuk'),
  remittanceSent('setoran_dikirim'),
  remittanceConfirmed('setoran_diterima'),
  remittanceConfirmationUndone('konfirmasi_setoran_dibatalkan'),
  reportQuestioned('laporan_ditanya'),
  idleScheduleWorker('jadwal_kosong_penggarap'),
  idleScheduleOwner('jadwal_kosong_pemilik'),
  remittanceDueToday('setoran_jatuh_tempo'),
  remittanceLate('setoran_terlambat'),
  unsoldHarvestPrompt('panen_belum_dijual'),
  bankAccountChanged('rekening_diganti'),
  harvestLost('panen_hilang'),
  receiptRejected('nota_ditolak'),
  other('lainnya');

  final String dbValue;
  const NotificationType(this.dbValue);

  static NotificationType fromDbValue(String raw) {
    return NotificationType.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => NotificationType.other,
    );
  }
}

/// Stored row from `pemberitahuan`.
class NotificationItem {
  final String id;
  final String accountId;
  final NotificationType type;
  final String title;
  final String body;
  final String? route;
  final String? readAt;
  final String createdAt;

  const NotificationItem({
    required this.id,
    required this.accountId,
    required this.type,
    required this.title,
    required this.body,
    this.route,
    this.readAt,
    required this.createdAt,
  });

  bool get isUnread => readAt == null || readAt!.trim().isEmpty;
}

/// Regex detecting Indonesian Rupiah / currency strings that MUST NEVER appear
/// on a lock-screen push notification (`UC-20` privacy rule).
final RegExp _moneyPattern = RegExp(
  r'(?:Rp\.?\s*\d[\d.,]*|IDR\s*\d[\d.,]*|\b\d{1,3}(?:\.\d{3})+\s*(?:rupiah|rb|ribu|jt|juta)\b|\b\d+\s*(?:rupiah|juta)\b)',
  caseSensitive: false,
);

/// Returns true if [text] contains any currency / Rupiah figure.
bool containsMoneyAmount(String text) => _moneyPattern.hasMatch(text);

/// Strips any money amount from lock-screen notification text so private cash
/// totals never appear on a locked phone screen (`UC-20-T2`).
String sanitizeLockScreenText(String raw) {
  return raw
      .replaceAll(_moneyPattern, '')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();
}

/// Outbound push + inbox notification payload constructed with UC-20 invariants:
/// - Always includes [plotName]
/// - NEVER contains money amounts on lock-screen title/body
class SafeNotificationPayload {
  final String recipientAccountId;
  final NotificationType type;
  final String title;
  final String body;
  final String route;

  const SafeNotificationPayload({
    required this.recipientAccountId,
    required this.type,
    required this.title,
    required this.body,
    required this.route,
  });
}

/// Builds a privacy-safe notification payload guaranteeing:
/// 1. Lock-screen title and body NEVER contain money figures.
/// 2. Body always mentions [plotName].
SafeNotificationPayload buildSafeNotificationPayload({
  required String recipientAccountId,
  required NotificationType type,
  required String plotName,
  required String title,
  required String body,
  String? routeOverride,
}) {
  final safeTitle = sanitizeLockScreenText(title);
  var safeBody = sanitizeLockScreenText(body);
  final cleanPlot = plotName.trim();
  if (cleanPlot.isNotEmpty &&
      !safeBody.toLowerCase().contains(cleanPlot.toLowerCase())) {
    safeBody = '$cleanPlot: $safeBody';
  }
  return SafeNotificationPayload(
    recipientAccountId: recipientAccountId,
    type: type,
    title: safeTitle,
    body: safeBody,
    route: routeOverride ?? defaultRouteForNotificationType(type),
  );
}

/// Maps every [NotificationType] to its exact GoRouter destination (`UC-20-T4`).
String defaultRouteForNotificationType(NotificationType type) {
  return switch (type) {
    NotificationType.receiptArrived => inspectReportRoute,
    NotificationType.remittanceSent => inspectReportRoute,
    NotificationType.remittanceConfirmed => workerHomeRoute,
    NotificationType.remittanceConfirmationUndone => inspectReportRoute,
    NotificationType.reportQuestioned => inspectReportRoute,
    NotificationType.idleScheduleWorker => answerIdleRoute,
    NotificationType.idleScheduleOwner => ownerHomeRoute,
    NotificationType.remittanceDueToday => sendRemittanceRoute,
    NotificationType.remittanceLate => ownerHomeRoute,
    NotificationType.unsoldHarvestPrompt => workerHomeRoute,
    NotificationType.bankAccountChanged => sendRemittanceRoute,
    NotificationType.harvestLost => ownerHomeRoute,
    NotificationType.receiptRejected => ownerHomeRoute,
    NotificationType.other => notificationsRoute,
  };
}

/// Resolves the navigation route when a user taps [item] in the Kabar inbox (`UC-20-T4`).
String resolveNotificationRoute(NotificationItem item) {
  final raw = item.route?.trim();
  if (raw != null && raw.startsWith('/')) {
    return raw;
  }
  return defaultRouteForNotificationType(item.type);
}
