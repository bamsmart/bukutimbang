/// Supported commodities in `bisnis.komoditas`.
///
/// In Phase 1 only [Commodity.rubber] (`karet`) can be selected;
/// [Commodity.palmOil] (`sawit`) is displayed as coming soon.
enum Commodity {
  rubber('karet'),
  palmOil('sawit');

  final String dbValue;
  const Commodity(this.dbValue);

  bool get isSupportedInPhase1 => this == Commodity.rubber;

  static Commodity fromDbValue(String value) {
    return Commodity.values.firstWhere(
      (c) => c.dbValue == value,
      orElse: () => throw ArgumentError.value(value, 'value', 'Unknown komoditas'),
    );
  }
}

class Business {
  final String id;
  final String name;
  final Commodity commodity;
  final String ownerAccountId;
  final int roundingGram;
  final bool canOverrideDeduction;
  final int? maxDeductionBp;
  final int? requirePhotoAboveGram;

  const Business({
    required this.id,
    required this.name,
    required this.commodity,
    required this.ownerAccountId,
    this.roundingGram = 0,
    this.canOverrideDeduction = false,
    this.maxDeductionBp,
    this.requirePhotoAboveGram,
  });
}

class WeighingLocation {
  final String id;
  final String businessId;
  final String name;
  final bool isActive;
  final bool isUsedInReceipts;

  const WeighingLocation({
    required this.id,
    required this.businessId,
    required this.name,
    required this.isActive,
    this.isUsedInReceipts = false,
  });
}

class QualityGrade {
  final String id;
  final String businessId;
  final String name;
  final bool isActive;
  final bool isUsedInReceipts;

  const QualityGrade({
    required this.id,
    required this.businessId,
    required this.name,
    required this.isActive,
    this.isUsedInReceipts = false,
  });
}

class ChangeHistoryEntry {
  final String id;
  final String table;
  final String rowId;
  final String column;
  final String? oldValue;
  final String? newValue;
  final String? reason;
  final String createdAt;

  const ChangeHistoryEntry({
    required this.id,
    required this.table,
    required this.rowId,
    required this.column,
    required this.createdAt,
    this.oldValue,
    this.newValue,
    this.reason,
  });
}

/// Validation result for creating a new business.
class BusinessSetupValidation {
  final String? businessNameError;
  final String? locationNameError;
  final String? qualityNameError;
  final String? commodityError;

  const BusinessSetupValidation({
    this.businessNameError,
    this.locationNameError,
    this.qualityNameError,
    this.commodityError,
  });

  bool get isValid =>
      businessNameError == null &&
      locationNameError == null &&
      qualityNameError == null &&
      commodityError == null;
}

BusinessSetupValidation validateBusinessSetup({
  required String businessName,
  required Commodity commodity,
  required String firstLocationName,
  required String defaultQualityName,
}) {
  return BusinessSetupValidation(
    businessNameError: businessName.trim().isEmpty ? 'required' : null,
    commodityError: commodity.isSupportedInPhase1 ? null : 'unsupported',
    locationNameError: firstLocationName.trim().isEmpty ? 'required' : null,
    qualityNameError: defaultQualityName.trim().isEmpty ? 'required' : null,
  );
}

class EntityInUseException implements Exception {
  final String entityType;
  final String entityId;
  const EntityInUseException(this.entityType, this.entityId);

  @override
  String toString() =>
      'EntityInUseException($entityType:$entityId cannot be deleted, deactivate instead)';
}

class CommodityLockedException implements Exception {
  const CommodityLockedException();

  @override
  String toString() =>
      'CommodityLockedException: commodity cannot change after receipts exist';
}
