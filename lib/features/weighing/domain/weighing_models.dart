import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';

/// Valid statuses for `sesi_timbang.status`.
enum WeighingSessionStatus {
  open('buka'),
  closed('tutup');

  final String dbValue;
  const WeighingSessionStatus(this.dbValue);

  static WeighingSessionStatus fromDbValue(String value) {
    return WeighingSessionStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => throw ArgumentError.value(value, 'value', 'Unknown status sesi'),
    );
  }
}

/// Valid statuses for `nota.status`.
enum ReceiptStatus {
  draft('draf'),
  pricePending('harga_menyusul'),
  locked('terkunci'),
  cancelled('dibatalkan');

  final String dbValue;
  const ReceiptStatus(this.dbValue);

  static ReceiptStatus fromDbValue(String value) {
    return ReceiptStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => throw ArgumentError.value(value, 'value', 'Unknown status nota'),
    );
  }
}

/// Domain model for `sesi_timbang`.
class WeighingSession {
  final String id;
  final String businessId;
  final String locationId;
  final String dateYmd;
  final WeighingSessionStatus status;
  final String createdAt;

  const WeighingSession({
    required this.id,
    required this.businessId,
    required this.locationId,
    required this.dateYmd,
    required this.status,
    required this.createdAt,
  });
}

/// Aggregated session summary for Daftar Sesi (`UC-08-T7`).
class SessionSummary {
  final WeighingSession session;
  final String locationName;
  final int receiptCount;
  final int draftCount;
  final int totalNettoGram;
  final int totalValueRupiah;

  const SessionSummary({
    required this.session,
    required this.locationName,
    required this.receiptCount,
    required this.draftCount,
    required this.totalNettoGram,
    required this.totalValueRupiah,
  });
}

/// Domain model for a row in `timbangan`.
class WeighingItem {
  final String id;
  final String businessId;
  final String receiptId;
  final int sequence;
  final String qualityId;
  final int brutoGram;
  final int taraGram;
  final int sackCount;
  final int deductionGram;
  final int nettoGram;
  final int? pricePerKg;
  final String? priceReason;
  final int? valueRupiah;
  final String? photoPath;
  final List<CalculatedDeductionItem> deductions;

  const WeighingItem({
    required this.id,
    required this.businessId,
    required this.receiptId,
    required this.sequence,
    required this.qualityId,
    required this.brutoGram,
    required this.taraGram,
    required this.sackCount,
    required this.deductionGram,
    required this.nettoGram,
    this.pricePerKg,
    this.priceReason,
    this.valueRupiah,
    this.photoPath,
    this.deductions = const [],
  });

  bool get hasSpecialPrice =>
      priceReason != null && priceReason!.trim().isNotEmpty;
}

/// Domain model for a row in `nota`.
class Receipt {
  final String id;
  final String businessId;
  final String sessionId;
  final String memberId;
  final String number;
  final ReceiptStatus status;
  final int totalNettoGram;
  final int adjustmentRupiah;
  final String? adjustmentNote;
  final int? totalValueRupiah;
  final String rootReceiptId;
  final String? correctsReceiptId;
  final String? correctionReason;
  final String? delivererName;
  final String? lockedAt;
  final String createdAt;
  final String deviceCode;

  const Receipt({
    required this.id,
    required this.businessId,
    required this.sessionId,
    required this.memberId,
    required this.number,
    required this.status,
    required this.totalNettoGram,
    required this.adjustmentRupiah,
    required this.rootReceiptId,
    required this.createdAt,
    required this.deviceCode,
    this.adjustmentNote,
    this.totalValueRupiah,
    this.correctsReceiptId,
    this.correctionReason,
    this.delivererName,
    this.lockedAt,
  });
}

/// Calculated single weighing output (`R1` + `R2` + `R3`).
class CalculatedWeighing {
  final DeductionCalculationResult deduction;
  final int? pricePerKg;
  final int? valueRupiah;

  const CalculatedWeighing({
    required this.deduction,
    required this.pricePerKg,
    required this.valueRupiah,
  });

  int get nettoGram => deduction.nettoGram;
  int get deductionGram => deduction.totalDeductionGram;
}

/// Pure Dart calculator for a single weighing (`R1`, `R2`, and `R3` item value).
CalculatedWeighing calculateWeighing({
  required int brutoGram,
  required int taraGram,
  required int sackCount,
  required List<DeductionInput> deductions,
  int roundingGram = 0,
  int? pricePerKg,
}) {
  if (pricePerKg != null && pricePerKg <= 0) {
    throw ArgumentError.value(pricePerKg, 'pricePerKg', 'Must be > 0');
  }

  final dedResult = calculateDeductions(
    brutoGram: brutoGram,
    taraGram: taraGram,
    sackCount: sackCount,
    deductions: deductions,
    roundingGram: roundingGram,
  );

  final valueRupiah = pricePerKg != null
      ? roundHalfUp(dedResult.nettoGram * pricePerKg, 1000)
      : null;

  return CalculatedWeighing(
    deduction: dedResult,
    pricePerKg: pricePerKg,
    valueRupiah: valueRupiah,
  );
}

/// Calculated receipt totals (`HitungNota` for R3).
class ReceiptTotals {
  final int totalNettoGram;
  final int? subtotalRupiah;
  final int adjustmentRupiah;
  final int? totalRupiah;

  const ReceiptTotals({
    required this.totalNettoGram,
    required this.subtotalRupiah,
    required this.adjustmentRupiah,
    required this.totalRupiah,
  });
}

/// Pure Dart receipt total calculator (`HitungNota`, R3 in `docs/skema-data.md`).
///
/// - Enforces that non-zero [adjustmentRupiah] MUST have a non-empty
///   [adjustmentNote] (`UC-08-T9`).
/// - Enforces that total value is never below 0.
ReceiptTotals calculateReceiptTotals({
  required List<int> itemNettoGrams,
  required List<int?> itemValuesRupiah,
  int adjustmentRupiah = 0,
  String? adjustmentNote,
}) {
  if (itemNettoGrams.length != itemValuesRupiah.length) {
    throw ArgumentError('itemNettoGrams and itemValuesRupiah length mismatch');
  }

  if (adjustmentRupiah != 0 &&
      (adjustmentNote == null || adjustmentNote.trim().isEmpty)) {
    throw ArgumentError(
      'keterangan_penyesuaian wajib diisi jika penyesuaian tidak 0',
    );
  }

  var totalNetto = 0;
  for (final g in itemNettoGrams) {
    totalNetto += g;
  }

  if (itemValuesRupiah.isEmpty) {
    return ReceiptTotals(
      totalNettoGram: 0,
      subtotalRupiah: 0,
      adjustmentRupiah: adjustmentRupiah,
      totalRupiah: adjustmentRupiah >= 0 ? adjustmentRupiah : 0,
    );
  }

  final hasMissingPrice = itemValuesRupiah.any((v) => v == null);
  if (hasMissingPrice) {
    return ReceiptTotals(
      totalNettoGram: totalNetto,
      subtotalRupiah: null,
      adjustmentRupiah: adjustmentRupiah,
      totalRupiah: null,
    );
  }

  var subtotal = 0;
  for (final v in itemValuesRupiah) {
    subtotal += v!;
  }

  final total = subtotal + adjustmentRupiah;
  if (total < 0) {
    throw ArgumentError('Total nota tidak boleh di bawah 0 ($total)');
  }

  return ReceiptTotals(
    totalNettoGram: totalNetto,
    subtotalRupiah: subtotal,
    adjustmentRupiah: adjustmentRupiah,
    totalRupiah: total,
  );
}

/// Checks if [candidateGram] is strictly greater than 3x the median of the
/// member's last up-to-10 weighings (`UC-08-T6`, K4).
///
/// Skips (returns `false`) when fewer than 3 historical weights exist.
bool isUnusualWeight({
  required int candidateGram,
  required List<int> recentWeightsGram,
}) {
  if (recentWeightsGram.length < 3) return false;
  final sample = recentWeightsGram.take(10).toList()..sort();
  final n = sample.length;
  final median = n.isOdd
      ? sample[n ~/ 2]
      : roundHalfUp(sample[n ~/ 2 - 1] + sample[n ~/ 2], 2);
  if (median <= 0) return false;
  return candidateGram > median * 3;
}

/// Checks if the same weight was entered twice within 60 seconds (`UC-08`).
bool isDuplicateRapidWeighing({
  required int previousBrutoGram,
  required DateTime previousAtUtc,
  required int nextBrutoGram,
  required DateTime nextAtUtc,
}) {
  if (previousBrutoGram != nextBrutoGram) return false;
  final diff = nextAtUtc.difference(previousAtUtc).abs();
  return diff.inSeconds <= 60;
}

/// Validates a backdated event date (allowed from 30 days ago up to today,
/// `UC-08-T10`).
bool isValidBackdatedEventDate({
  required String eventDateYmd,
  required String todayYmd,
}) {
  final eventDate = parseYmdDate(eventDateYmd);
  final today = parseYmdDate(todayYmd);
  if (eventDate == null || today == null) return false;
  final diffDays = today.difference(eventDate).inDays;
  return diffDays >= 0 && diffDays <= 30;
}

/// True when a receipt's session date is earlier than today ("dicatat belakangan").
bool isBackdatedSession({
  required String sessionDateYmd,
  required String todayYmd,
}) {
  return sessionDateYmd.compareTo(todayYmd) < 0;
}

/// Entry used to detect duplicate submissions from two different devices (`kode_hp`)
/// for the same member, date, and exact netto (`K7`, `UC-08-T10`).
class DuplicateSubmissionCandidate {
  final String receiptId;
  final String memberId;
  final String sessionDateYmd;
  final int totalNettoGram;
  final String deviceCode;

  const DuplicateSubmissionCandidate({
    required this.receiptId,
    required this.memberId,
    required this.sessionDateYmd,
    required this.totalNettoGram,
    required this.deviceCode,
  });
}

/// Returns the set of `receiptId`s that share the exact same
/// `(memberId, sessionDateYmd, totalNettoGram)` with another receipt created on
/// a different `kode_hp`. Never deletes any receipt automatically (K7).
Set<String> findDuplicateDeviceReceiptIds(
  List<DuplicateSubmissionCandidate> candidates,
) {
  final groups = <String, List<DuplicateSubmissionCandidate>>{};
  for (final c in candidates) {
    if (c.totalNettoGram <= 0) continue;
    final key = '${c.memberId}|${c.sessionDateYmd}|${c.totalNettoGram}';
    groups.putIfAbsent(key, () => []).add(c);
  }

  final flagged = <String>{};
  for (final group in groups.values) {
    final distinctDevices = group.map((c) => c.deviceCode).toSet();
    if (distinctDevices.length >= 2) {
      for (final c in group) {
        flagged.add(c.receiptId);
      }
    }
  }
  return flagged;
}
