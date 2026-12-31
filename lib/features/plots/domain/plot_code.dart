import 'dart:convert';
import 'dart:math';

import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:crypto/crypto.dart';

/// Unambiguous uppercase alphanumeric alphabet (excludes `0`, `O`, `1`, `I`)
/// so plot codes can be read aloud over the phone or written on paper (`UC-15-T5`).
const String _plotCodeAlphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

/// Generates a random alphanumeric plot code of length 8–10 (`UC-15-T5`).
///
/// The code is strictly cryptographically random (never derived from plot name,
/// address, or owner identity) so sharing it with a collector does not leak
/// personal plot details.
String generatePlotCode({
  int length = 8,
  Random? random,
}) {
  if (length < 8 || length > 10) {
    throw RangeError.range(length, 8, 10, 'length');
  }
  final rng = random ?? Random.secure();
  final buf = StringBuffer();
  for (var i = 0; i < length; i++) {
    buf.write(_plotCodeAlphabet[rng.nextInt(_plotCodeAlphabet.length)]);
  }
  return buf.toString();
}

/// Generates a random single-use worker invitation token (24 URL-safe chars).
String generateWorkerInviteToken({Random? random}) {
  final rng = random ?? Random.secure();
  const alphabet =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  final buf = StringBuffer();
  for (var i = 0; i < 24; i++) {
    buf.write(alphabet[rng.nextInt(alphabet.length)]);
  }
  return buf.toString();
}

/// Computes SHA-256 hex digest for storing in `undangan.token_hash`.
String hashWorkerInviteToken(String rawToken) {
  return sha256.convert(utf8.encode(rawToken)).toString();
}

/// Builds the shareable worker invitation link. Members, workers, and staff all
/// confirm on the same page, `web_nota/undangan.html`.
String buildWorkerInviteUrl({
  String baseUrl = defaultWebNotaBaseUrl,
  required String rawToken,
}) {
  return buildInvitationUrl(baseWebUrl: baseUrl, rawToken: rawToken).toString();
}
