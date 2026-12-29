/// Result of comparing the device clock with the server clock while online.
class ClockSkewResult {
  final Duration difference;
  final bool isSkewed;

  const ClockSkewResult({
    required this.difference,
    required this.isSkewed,
  });
}

/// Flags clock skew when the device clock differs from server time by strictly
/// more than 10 minutes while connected (`docs/skema-data.md` & `UC-02-T6`).
///
/// Delayed offline uploads are NOT clock skew; pass the current online device
/// time and server time at connection time.
ClockSkewResult checkDeviceClockSkew({
  required DateTime deviceNowUtc,
  required DateTime serverNowUtc,
  Duration threshold = const Duration(minutes: 10),
}) {
  final diff = deviceNowUtc.toUtc().difference(serverNowUtc.toUtc()).abs();
  return ClockSkewResult(
    difference: diff,
    isSkewed: diff > threshold,
  );
}
