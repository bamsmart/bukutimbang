/// Availability state of an attached photo for a synced record.
enum PhotoAvailability {
  /// No photo was attached (`foto_path` is null or empty).
  noPhoto,

  /// `foto_path` is set, not yet on server, and within the 7-day upload window.
  /// UI shows "foto sedang dikirim" and does NOT mark as missing proof (K4).
  uploading,

  /// `foto_path` is set, still missing on server after 7 days -> create
  /// `pemeriksaan` (`docs/skema-data.md` R13).
  overdueAfterSevenDays,

  /// Photo exists on server storage.
  available,
}

/// Determines photo availability from `foto_path`, remote presence, and age.
PhotoAvailability evaluatePhotoAvailability({
  required String? photoPath,
  required bool existsOnServer,
  required DateTime recordCreatedAtUtc,
  required DateTime nowUtc,
  Duration overdueThreshold = const Duration(days: 7),
}) {
  if (photoPath == null || photoPath.trim().isEmpty) {
    return PhotoAvailability.noPhoto;
  }
  if (existsOnServer) {
    return PhotoAvailability.available;
  }
  final elapsed = nowUtc.toUtc().difference(recordCreatedAtUtc.toUtc());
  if (elapsed >= overdueThreshold) {
    return PhotoAvailability.overdueAfterSevenDays;
  }
  return PhotoAvailability.uploading;
}
