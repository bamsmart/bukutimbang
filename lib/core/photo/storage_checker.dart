/// Result of checking free storage space on the device before saving photos.
class StorageCheckResult {
  final int freeBytes;
  final bool isLowStorage;
  final bool shouldShrinkPhotosAggressively;

  const StorageCheckResult({
    required this.freeBytes,
    required this.isLowStorage,
    required this.shouldShrinkPhotosAggressively,
  });
}

/// Evaluates device free storage against [lowStorageThresholdBytes] (default
/// 100 MB). When low, numbers are still saved and photos are shrunk harder.
StorageCheckResult evaluateStorageSpace({
  required int freeBytes,
  int lowStorageThresholdBytes = 100 * 1024 * 1024,
}) {
  final isLow = freeBytes < lowStorageThresholdBytes;
  return StorageCheckResult(
    freeBytes: freeBytes,
    isLowStorage: isLow,
    shouldShrinkPhotosAggressively: isLow,
  );
}
