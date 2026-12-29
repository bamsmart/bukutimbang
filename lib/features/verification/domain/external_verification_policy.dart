import 'package:bukutimbang/features/members/domain/invitation.dart';

/// Thrown when a non-owner (e.g. a plot worker / penggarap) tries to approve
/// a collector phone number or create/view a verification link (`UC-29-T1`, K2).
class ExternalVerificationUnauthorizedException implements Exception {
  final String message;

  const ExternalVerificationUnauthorizedException(this.message);

  @override
  String toString() => 'ExternalVerificationUnauthorizedException: $message';
}

/// Thrown when a verification request violates preconditions (e.g., phone not
/// yet approved by owner, or `salah` answer missing corrected figures/note).
class ExternalVerificationValidationException implements Exception {
  final String message;

  const ExternalVerificationValidationException(this.message);

  @override
  String toString() => 'ExternalVerificationValidationException: $message';
}

/// Normalizes a WhatsApp / phone string to digits only so matching is consistent.
String normalizeCollectorPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('0') && digits.length >= 9) {
    return '62${digits.substring(1)}';
  }
  return digits;
}

/// A collector phone number approved by the plot owner after calling once.
class ApprovedCollectorPhone {
  final String plotId;
  final String normalizedPhone;
  final String displayPhone;
  final String collectorName;
  final String approvedByAccountId;
  final String approvedAtIso;

  const ApprovedCollectorPhone({
    required this.plotId,
    required this.normalizedPhone,
    required this.displayPhone,
    required this.collectorName,
    required this.approvedByAccountId,
    required this.approvedAtIso,
  });
}

/// Lifecycle state of a single-use, 7-day external verification link.
enum VerificationLinkStatus {
  valid,
  expired,
  revoked,
  used,
}

/// Domain model of an external collector verification link (`tautan_pembenaran`).
class ExternalVerificationLink {
  final String id;
  final String plotId;
  final String plotReceiptId;
  final String collectorPhone;
  final String tokenHash;
  final DateTime createdAtUtc;
  final DateTime expiresAtUtc;
  final DateTime? usedAtUtc;
  final DateTime? revokedAtUtc;

  const ExternalVerificationLink({
    required this.id,
    required this.plotId,
    required this.plotReceiptId,
    required this.collectorPhone,
    required this.tokenHash,
    required this.createdAtUtc,
    required this.expiresAtUtc,
    this.usedAtUtc,
    this.revokedAtUtc,
  });
}

/// Answer submitted by an external collector on the verification web page.
enum VerificationAnswer {
  /// Collector confirms the numbers on the paper receipt match (`benar`).
  correct,

  /// Collector reports a discrepancy (`salah`) with corrected figures/note.
  wrong,
}

/// Input payload from the external collector's verification response.
class VerificationResponseInput {
  final VerificationAnswer answer;
  final int? correctedNettoGram;
  final int? correctedPricePerKg;
  final int? correctedTotalRupiah;
  final String note;

  const VerificationResponseInput({
    required this.answer,
    this.correctedNettoGram,
    this.correctedPricePerKg,
    this.correctedTotalRupiah,
    this.note = '',
  });
}

/// Pure domain outcome of applying an external collector's response (`UC-29-T3`).
class VerificationOutcome {
  /// Resulting `nota_lahan.label_sumber`:
  /// - `'dibenarkan_pengepul'` when collector presses Benar (K1)
  /// - `'dicatat_sendiri'` when collector presses Salah or never responds
  final String resultingSourceLabel;

  /// Whether a `pemeriksaan` flag must be created (true on Salah).
  final bool createInspection;

  /// `pemeriksaan.jenis` when [createInspection] is true.
  final String? inspectionKind;

  /// `pemeriksaan.pesan` when [createInspection] is true.
  final String? inspectionMessage;

  const VerificationOutcome({
    required this.resultingSourceLabel,
    required this.createInspection,
    this.inspectionKind,
    this.inspectionMessage,
  });
}

/// Summary row shown to the plot owner for each external paper receipt.
class ExternalReceiptVerificationItem {
  final String plotReceiptId;
  final String plotId;
  final String tenancyId;
  final String dateYmd;
  final String collectorName;
  final String collectorWhatsapp;
  final int nettoGram;
  final int? pricePerKg;
  final int? totalRupiah;
  final String sourceLabel;
  final bool phoneApprovedByOwner;

  const ExternalReceiptVerificationItem({
    required this.plotReceiptId,
    required this.plotId,
    required this.tenancyId,
    required this.dateYmd,
    required this.collectorName,
    required this.collectorWhatsapp,
    required this.nettoGram,
    required this.pricePerKg,
    required this.totalRupiah,
    required this.sourceLabel,
    required this.phoneApprovedByOwner,
  });

  bool get isConfirmedByCollector => sourceLabel == 'dibenarkan_pengepul';
}

/// Pure-Dart policy engine for UC-29 (`Pembenaran nota oleh pengepul luar`).
class ExternalVerificationPolicy {
  /// Verification links are valid for exactly 7 days and single-use.
  static const Duration linkValidity = Duration(days: 7);

  static const String sourceLabelSelfRecorded = 'dicatat_sendiri';
  static const String sourceLabelConfirmedByCollector = 'dibenarkan_pengepul';
  static const String inspectionKindDisputed = 'sanggahan_pengepul_luar';

  const ExternalVerificationPolicy();

  /// Only the plot owner may approve an external collector's phone number.
  bool canApprovePhone({required bool isPlotOwner}) => isPlotOwner;

  /// Verification link button is enabled ONLY when caller is the plot owner
  /// AND the collector phone has been marked "sudah saya hubungi".
  bool canRequestVerification({
    required bool isPlotOwner,
    required bool phoneIsApproved,
    required String collectorPhone,
  }) {
    if (!isPlotOwner || !phoneIsApproved) return false;
    return normalizeCollectorPhone(collectorPhone).isNotEmpty;
  }

  /// Workers (`penggarap`) NEVER receive or see verification links (K2).
  bool canViewVerificationLink({required bool isPlotOwner}) => isPlotOwner;

  /// Evaluates link validity at [nowUtc]:
  /// - Revoked -> [VerificationLinkStatus.revoked]
  /// - Used -> [VerificationLinkStatus.used] (single-use)
  /// - At or past expiry (7 days) -> [VerificationLinkStatus.expired]
  /// - Otherwise -> [VerificationLinkStatus.valid]
  VerificationLinkStatus evaluateLinkStatus(
    ExternalVerificationLink link, {
    required DateTime nowUtc,
  }) {
    if (link.revokedAtUtc != null) {
      return VerificationLinkStatus.revoked;
    }
    if (link.usedAtUtc != null) {
      return VerificationLinkStatus.used;
    }
    if (!nowUtc.isBefore(link.expiresAtUtc)) {
      return VerificationLinkStatus.expired;
    }
    return VerificationLinkStatus.valid;
  }

  /// Creates a new link token + SHA-256 hash + 7-day expiry.
  ({ExternalVerificationLink link, String rawToken, String verificationUrl})
      issueLink({
    required String linkId,
    required String plotId,
    required String plotReceiptId,
    required String collectorPhone,
    required bool isPlotOwner,
    required bool phoneIsApproved,
    required DateTime nowUtc,
    String? rawTokenOverride,
    String webBaseUrl = 'https://nota.bukutimbang.id/pembenaran.html',
  }) {
    if (!isPlotOwner) {
      throw const ExternalVerificationUnauthorizedException(
        'Penggarap tidak dapat membuat atau melihat tautan pembenaran.',
      );
    }
    if (!phoneIsApproved) {
      throw const ExternalVerificationValidationException(
        'Nomor pengepul harus ditandai sudah dihubungi pemilik terlebih dahulu.',
      );
    }
    final normalized = normalizeCollectorPhone(collectorPhone);
    if (normalized.isEmpty) {
      throw const ExternalVerificationValidationException(
        'Nomor WhatsApp pengepul wajib diisi.',
      );
    }

    final rawToken = rawTokenOverride ?? generateInvitationToken();
    final tokenHash = hashInvitationToken(rawToken);
    final link = ExternalVerificationLink(
      id: linkId,
      plotId: plotId,
      plotReceiptId: plotReceiptId,
      collectorPhone: normalized,
      tokenHash: tokenHash,
      createdAtUtc: nowUtc,
      expiresAtUtc: nowUtc.add(linkValidity),
    );
    final url = buildVerificationUrl(rawToken, webBaseUrl: webBaseUrl);
    return (link: link, rawToken: rawToken, verificationUrl: url);
  }

  String buildVerificationUrl(
    String rawToken, {
    String webBaseUrl = 'https://nota.bukutimbang.id/pembenaran.html',
  }) {
    return '$webBaseUrl?token=${Uri.encodeQueryComponent(rawToken)}';
  }

  /// Evaluates and applies a collector's answer to a verification link (`UC-29-T3`):
  /// - Rejects expired / revoked / already-used links.
  /// - `benar`: label becomes `'dibenarkan_pengepul'`, no inspection (K1).
  /// - `salah`: requires at least one corrected number or note; label stays
  ///   `'dicatat_sendiri'` and returns a `pemeriksaan` flag payload.
  VerificationOutcome applyAnswer({
    required ExternalVerificationLink link,
    required VerificationResponseInput response,
    required DateTime nowUtc,
  }) {
    final status = evaluateLinkStatus(link, nowUtc: nowUtc);
    switch (status) {
      case VerificationLinkStatus.revoked:
        throw const ExternalVerificationValidationException(
          'Tautan pembenaran sudah dimatikan.',
        );
      case VerificationLinkStatus.used:
        throw const ExternalVerificationValidationException(
          'Tautan pembenaran ini sudah pernah dipakai.',
        );
      case VerificationLinkStatus.expired:
        throw const ExternalVerificationValidationException(
          'Tautan pembenaran sudah kedaluwarsa (lewat 7 hari).',
        );
      case VerificationLinkStatus.valid:
        break;
    }

    if (response.answer == VerificationAnswer.correct) {
      return const VerificationOutcome(
        resultingSourceLabel: sourceLabelConfirmedByCollector,
        createInspection: false,
      );
    }

    final trimmedNote = response.note.trim();
    final hasAnyCorrection = response.correctedNettoGram != null ||
        response.correctedPricePerKg != null ||
        response.correctedTotalRupiah != null ||
        trimmedNote.isNotEmpty;
    if (!hasAnyCorrection) {
      throw const ExternalVerificationValidationException(
        'Isi angka yang benar atau keterangan kesalahan terlebih dahulu.',
      );
    }

    final parts = <String>['Pengepul luar menyatakan angka nota berbeda.'];
    if (response.correctedNettoGram != null) {
      parts.add('Netto benar: ${response.correctedNettoGram} gram.');
    }
    if (response.correctedPricePerKg != null) {
      parts.add('Harga benar: Rp${response.correctedPricePerKg}/kg.');
    }
    if (response.correctedTotalRupiah != null) {
      parts.add('Total benar: Rp${response.correctedTotalRupiah}.');
    }
    if (trimmedNote.isNotEmpty) {
      parts.add('Catatan: $trimmedNote');
    }

    return VerificationOutcome(
      resultingSourceLabel: sourceLabelSelfRecorded,
      createInspection: true,
      inspectionKind: inspectionKindDisputed,
      inspectionMessage: parts.join(' '),
    );
  }
}
