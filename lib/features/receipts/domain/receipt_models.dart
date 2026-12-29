import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';

/// Member response stored in `tanggapan_nota.tanggapan`.
enum ReceiptFeedbackType {
  matched('cocok'),
  disputed('disanggah');

  final String dbValue;
  const ReceiptFeedbackType(this.dbValue);

  static ReceiptFeedbackType fromDbValue(String value) {
    return ReceiptFeedbackType.values.firstWhere(
      (t) => t.dbValue == value,
      orElse: () =>
          throw ArgumentError.value(value, 'value', 'Unknown tanggapan'),
    );
  }
}

/// UI-facing feedback state for a locked receipt (`UC-09-T7`, `UC-09-T8`).
enum ReceiptFeedbackStatus {
  none,
  matched,
  disputed,
  disputedReplied,
}

/// Domain model for a row in `tanggapan_nota`.
class ReceiptFeedback {
  final String id;
  final String businessId;
  final String receiptId;
  final ReceiptFeedbackType type;
  final String? message;
  final String? reply;
  final String? repliedAt;
  final String createdAt;

  const ReceiptFeedback({
    required this.id,
    required this.businessId,
    required this.receiptId,
    required this.type,
    required this.createdAt,
    this.message,
    this.reply,
    this.repliedAt,
  });

  bool get hasReply => reply != null && reply!.trim().isNotEmpty;
}

/// Domain model for a row in `tautan_nota`.
///
/// Never stores the raw token — only [tokenHash] (SHA-256 hex).
class ReceiptLinkRecord {
  final String id;
  final String businessId;
  final String receiptId;
  final String tokenHash;
  final String expiresAt;
  final String? revokedAt;
  final String createdAt;

  const ReceiptLinkRecord({
    required this.id,
    required this.businessId,
    required this.receiptId,
    required this.tokenHash,
    required this.expiresAt,
    required this.createdAt,
    this.revokedAt,
  });

  bool get isRevoked => revokedAt != null && revokedAt!.isNotEmpty;

  bool isExpiredAt(DateTime utcNow) {
    final expiry = DateTime.parse(expiresAt).toUtc();
    return !utcNow.isBefore(expiry);
  }

  bool isActiveAt(DateTime utcNow) => !isRevoked && !isExpiredAt(utcNow);
}

/// Enriched weighing item with resolved quality name for rendering receipt cards
/// and shareable images (`UC-09-T3`).
class ReceiptWeighingLine {
  final WeighingItem item;
  final String qualityName;

  const ReceiptWeighingLine({
    required this.item,
    required this.qualityName,
  });
}

/// Optional payment summary that may appear on the shared receipt image sent
/// directly to the member (NEVER on the public web link — `UC-09`).
class ReceiptImagePaymentSummary {
  final int paidRupiah;
  final int remainingRupiah;

  const ReceiptImagePaymentSummary({
    required this.paidRupiah,
    required this.remainingRupiah,
  });
}

/// Full read model for Pemeriksaan Nota / Nota Terkunci (`UC-09`).
class ReceiptDetail {
  final Receipt receipt;
  final String businessName;
  final String locationName;
  final String sessionDateYmd;
  final String memberName;
  final String? memberWhatsapp;
  final List<ReceiptWeighingLine> lines;
  final ReceiptFeedback? latestFeedback;
  final ReceiptLinkRecord? latestLink;
  final Receipt? replacedByReceipt;
  final ReceiptImagePaymentSummary? paymentSummary;

  const ReceiptDetail({
    required this.receipt,
    required this.businessName,
    required this.locationName,
    required this.sessionDateYmd,
    required this.memberName,
    required this.lines,
    this.memberWhatsapp,
    this.latestFeedback,
    this.latestLink,
    this.replacedByReceipt,
    this.paymentSummary,
  });

  ReceiptFeedbackStatus get feedbackStatus =>
      resolveFeedbackStatus(latestFeedback);
}

/// Compact receipt summary with feedback status for Beranda Pengepul (`UC-09-T7`).
class ReceiptFeedbackSummary {
  final String receiptId;
  final String number;
  final String memberName;
  final String sessionDateYmd;
  final int totalNettoGram;
  final int? totalValueRupiah;
  final ReceiptStatus status;
  final ReceiptFeedback? latestFeedback;

  const ReceiptFeedbackSummary({
    required this.receiptId,
    required this.number,
    required this.memberName,
    required this.sessionDateYmd,
    required this.totalNettoGram,
    required this.status,
    this.totalValueRupiah,
    this.latestFeedback,
  });

  ReceiptFeedbackStatus get feedbackStatus =>
      resolveFeedbackStatus(latestFeedback);
}

/// Formats `<kode_hp>-<urutan 4 angka>`, e.g. `K7QD-0012` (`docs/skema-data.md`).
///
/// Sequencing is strictly per device (`kode_hp`) so two offline devices never
/// produce colliding receipt numbers.
String formatReceiptNumber(String deviceCode, int sequence) {
  final cleanCode = deviceCode.trim().toUpperCase();
  if (cleanCode.isEmpty) {
    throw ArgumentError.value(deviceCode, 'deviceCode', 'Cannot be empty');
  }
  if (sequence <= 0) {
    throw ArgumentError.value(sequence, 'sequence', 'Must be >= 1');
  }
  final padded = sequence.toString().padLeft(4, '0');
  return '$cleanCode-$padded';
}

/// Parses the integer sequence from a `<kode_hp>-<nnnn>` receipt number for
/// [deviceCode], returning `null` if it does not match.
int? parseReceiptSequence(String number, String deviceCode) {
  final prefix = '${deviceCode.trim().toUpperCase()}-';
  if (!number.toUpperCase().startsWith(prefix)) return null;
  final tail = number.substring(prefix.length);
  return int.tryParse(tail);
}

/// Computes the UI feedback status from the latest [ReceiptFeedback] row.
ReceiptFeedbackStatus resolveFeedbackStatus(ReceiptFeedback? feedback) {
  if (feedback == null) return ReceiptFeedbackStatus.none;
  return switch (feedback.type) {
    ReceiptFeedbackType.matched => ReceiptFeedbackStatus.matched,
    ReceiptFeedbackType.disputed =>
      feedback.hasReply
          ? ReceiptFeedbackStatus.disputedReplied
          : ReceiptFeedbackStatus.disputed,
  };
}

/// Validates allowed `nota.status` transitions per `docs/skema-data.md`:
/// - `draf` -> `harga_menyusul` or `terkunci`
/// - `harga_menyusul` -> `terkunci` or `dibatalkan`
/// - `terkunci` -> `dibatalkan`
bool isValidReceiptStatusTransition(ReceiptStatus from, ReceiptStatus to) {
  return switch (from) {
    ReceiptStatus.draft =>
      to == ReceiptStatus.pricePending || to == ReceiptStatus.locked,
    ReceiptStatus.pricePending =>
      to == ReceiptStatus.locked || to == ReceiptStatus.cancelled,
    ReceiptStatus.locked => to == ReceiptStatus.cancelled,
    ReceiptStatus.cancelled => false,
  };
}

/// Resolves the final active replacement receipt in a correction chain
/// (supports 2+ consecutive corrections, `UC-09-T8`, K4).
///
/// Guards against cycles using a visited set.
Receipt resolveLatestReplacementReceipt({
  required Receipt original,
  required Map<String, Receipt> replacementsByOldId,
}) {
  var current = original;
  final visited = <String>{current.id};
  while (true) {
    final next = replacementsByOldId[current.id];
    if (next == null || visited.contains(next.id)) {
      return current;
    }
    visited.add(next.id);
    current = next;
  }
}
