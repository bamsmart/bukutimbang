import 'dart:convert';
import 'dart:typed_data';

import 'package:bukutimbang/features/plots/domain/ed25519_verify.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';

/// Prefix for server-signed BukuTimbang plot QR payloads (`UC-16-T1`).
const String plotQrPrefix = 'BTQR1';

/// Bundled Ed25519 public key (32 bytes hex) used to verify server-signed QR
/// codes offline (`UC-16-T1`). The matching private key lives ONLY in Supabase
/// Edge Function secret `QR_SIGNING_PRIVATE_KEY_HEX`.
const String defaultPlotQrPublicKeyHex = String.fromEnvironment(
  'PLOT_QR_PUBLIC_KEY_HEX',
  defaultValue:
      'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a',
);

/// Decoded contents of a server-signed plot QR (`UC-16`).
///
/// NOTE: `ownerShareBp` is included so the collector's device can calculate the
/// R6 debt-deduction cap and `bagian_pemilik` offline, but UI screens for the
/// collector MUST ONLY show `plotName` and the calculated debt cap — NEVER the
/// percentage or plot history.
class SignedPlotQrPayload {
  final int version;
  final String code;
  final String plotId;
  final String tenancyId;
  final String plotName;
  final PlotCommodity commodity;
  final int ownerShareBp;
  final String? ownerAccountId;
  final String? workerAccountId;
  final String issuedAtIso;

  const SignedPlotQrPayload({
    this.version = 1,
    required this.code,
    required this.plotId,
    required this.tenancyId,
    required this.plotName,
    required this.commodity,
    required this.ownerShareBp,
    this.ownerAccountId,
    this.workerAccountId,
    required this.issuedAtIso,
  });

  /// Canonical JSON map with fixed key order so server & client verify the
  /// exact same bytes.
  Map<String, Object?> toCanonicalJson() => {
    'v': version,
    'kode': code,
    'lahan_id': plotId,
    'garapan_id': tenancyId,
    'nama_lahan': plotName,
    'komoditas': commodity.dbValue,
    'bagian_pemilik_bp': ownerShareBp,
    if (ownerAccountId != null) 'pemilik_akun_id': ownerAccountId,
    if (workerAccountId != null) 'penggarap_akun_id': workerAccountId,
    'diterbitkan_pada': issuedAtIso,
  };

  /// Checks whether [collectorAccountId] is also the owner or worker of this
  /// plot (`pihak_sama` = 1 in `UC-16`).
  bool isSameParty(String collectorAccountId) {
    if (collectorAccountId.isEmpty) return false;
    return collectorAccountId == ownerAccountId ||
        collectorAccountId == workerAccountId;
  }

  static SignedPlotQrPayload? fromJson(Map<String, dynamic> map) {
    final version = map['v'];
    final code = map['kode'];
    final plotId = map['lahan_id'];
    final tenancyId = map['garapan_id'];
    final plotName = map['nama_lahan'];
    final commodityRaw = map['komoditas'];
    final ownerShareBp = map['bagian_pemilik_bp'];
    final issuedAt = map['diterbitkan_pada'];

    if (version != 1 ||
        code is! String ||
        code.trim().isEmpty ||
        plotId is! String ||
        plotId.trim().isEmpty ||
        tenancyId is! String ||
        tenancyId.trim().isEmpty ||
        plotName is! String ||
        plotName.trim().isEmpty ||
        commodityRaw is! String ||
        (commodityRaw != 'karet' && commodityRaw != 'sawit') ||
        ownerShareBp is! int ||
        ownerShareBp < 0 ||
        ownerShareBp > 10000 ||
        issuedAt is! String ||
        issuedAt.trim().isEmpty) {
      return null;
    }

    return SignedPlotQrPayload(
      version: version,
      code: code.trim().toUpperCase(),
      plotId: plotId.trim(),
      tenancyId: tenancyId.trim(),
      plotName: plotName.trim(),
      commodity: PlotCommodity.fromDbValue(commodityRaw),
      ownerShareBp: ownerShareBp,
      ownerAccountId: map['pemilik_akun_id'] as String?,
      workerAccountId: map['penggarap_akun_id'] as String?,
      issuedAtIso: issuedAt.trim(),
    );
  }
}

enum PlotQrRejectionReason {
  malformed,
  invalidSignature,
  commodityMismatch,
}

class PlotQrVerificationResult {
  final SignedPlotQrPayload? payload;
  final PlotQrRejectionReason? rejectionReason;

  const PlotQrVerificationResult.valid(this.payload) : rejectionReason = null;

  const PlotQrVerificationResult.invalid(this.rejectionReason)
    : payload = null;

  bool get isValid => payload != null && rejectionReason == null;
}

/// Encodes and signs a [SignedPlotQrPayload] using an Ed25519 32-byte seed.
///
/// Only intended for unit tests simulating the `terbitkan-kode` Edge Function.
String signPlotQrForTest({
  required SignedPlotQrPayload payload,
  required Uint8List serverPrivateSeed,
}) {
  final payloadBytes = Uint8List.fromList(
    utf8.encode(jsonEncode(payload.toCanonicalJson())),
  );
  final payloadB64 = base64Url.encode(payloadBytes).replaceAll('=', '');
  final signature = ed25519Sign(
    seed: serverPrivateSeed,
    message: Uint8List.fromList(utf8.encode('$plotQrPrefix.$payloadB64')),
  );
  final sigB64 = base64Url.encode(signature).replaceAll('=', '');
  return '$plotQrPrefix.$payloadB64.$sigB64';
}

/// Verifies a server-signed QR string offline (`UC-16-T1`) and optionally
/// validates commodity match against [expectedCommodity] (`UC-16`, K2).
PlotQrVerificationResult verifySignedPlotQr(
  String rawQr, {
  String publicKeyHex = defaultPlotQrPublicKeyHex,
  PlotCommodity? expectedCommodity,
}) {
  final trimmed = rawQr.trim();
  final parts = trimmed.split('.');
  if (parts.length != 3 || parts[0] != plotQrPrefix) {
    return const PlotQrVerificationResult.invalid(
      PlotQrRejectionReason.malformed,
    );
  }

  final publicKey = hexToBytes(publicKeyHex);
  if (publicKey == null || publicKey.length != 32) {
    return const PlotQrVerificationResult.invalid(
      PlotQrRejectionReason.invalidSignature,
    );
  }

  final Uint8List payloadBytes;
  final Uint8List sigBytes;
  try {
    payloadBytes = Uint8List.fromList(
      base64Url.decode(base64Url.normalize(parts[1])),
    );
    sigBytes = Uint8List.fromList(
      base64Url.decode(base64Url.normalize(parts[2])),
    );
  } catch (_) {
    return const PlotQrVerificationResult.invalid(
      PlotQrRejectionReason.malformed,
    );
  }

  final signedMessage = Uint8List.fromList(
    utf8.encode('$plotQrPrefix.${parts[1]}'),
  );
  final verified = ed25519Verify(
    publicKey: publicKey,
    message: signedMessage,
    signature: sigBytes,
  );
  if (!verified) {
    return const PlotQrVerificationResult.invalid(
      PlotQrRejectionReason.invalidSignature,
    );
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(payloadBytes));
  } catch (_) {
    return const PlotQrVerificationResult.invalid(
      PlotQrRejectionReason.malformed,
    );
  }

  if (decoded is! Map<String, dynamic>) {
    return const PlotQrVerificationResult.invalid(
      PlotQrRejectionReason.malformed,
    );
  }

  final payload = SignedPlotQrPayload.fromJson(decoded);
  if (payload == null) {
    return const PlotQrVerificationResult.invalid(
      PlotQrRejectionReason.malformed,
    );
  }

  if (expectedCommodity != null && payload.commodity != expectedCommodity) {
    return const PlotQrVerificationResult.invalid(
      PlotQrRejectionReason.commodityMismatch,
    );
  }

  return PlotQrVerificationResult.valid(payload);
}
