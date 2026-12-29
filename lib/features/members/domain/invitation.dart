import 'dart:convert';
import 'dart:math';

import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Default base URL for the static web confirmation page (`web_nota/`).
const String defaultWebNotaBaseUrl = String.fromEnvironment(
  'WEB_NOTA_URL',
  defaultValue: 'https://nota.bukutimbang.id',
);

/// Invitations remain valid for 7 days and are single-use (`UC-05`).
const Duration invitationValidityDuration = Duration(days: 7);

/// 24 random bytes = 192 bits of entropy (exceeds 128-bit minimum).
const int invitationTokenByteLength = 24;

/// Allowed `undangan.jenis` values from `docs/skema-data.md` (+ Phase 2 staff).
enum InvitationKind {
  member('anggota'),
  worker('penggarap'),
  staff('petugas');

  final String dbValue;
  const InvitationKind(this.dbValue);

  static InvitationKind fromDbValue(String value) {
    return InvitationKind.values.firstWhere(
      (k) => k.dbValue == value,
      orElse: () => throw ArgumentError.value(value, 'value', 'Unknown jenis'),
    );
  }
}

/// Persisted representation of a row in `undangan`.
///
/// Notice that this record only holds [tokenHash], never the raw token.
class InvitationRecord {
  final String id;
  final InvitationKind kind;
  final String targetId;
  final String tokenHash;
  final String expiresAt;
  final String? acceptedAt;

  const InvitationRecord({
    required this.id,
    required this.kind,
    required this.targetId,
    required this.tokenHash,
    required this.expiresAt,
    this.acceptedAt,
  });

  bool get isAccepted => acceptedAt != null && acceptedAt!.isNotEmpty;

  bool isExpiredAt(DateTime utcNow) {
    final expiry = DateTime.parse(expiresAt).toUtc();
    return !utcNow.isBefore(expiry);
  }
}

/// Transient result returned immediately after creating an invitation so the
/// caller can share [inviteUrl] via WhatsApp. [rawToken] is never persisted.
class CreatedInvitation {
  final InvitationRecord record;
  final String rawToken;
  final Uri inviteUrl;

  const CreatedInvitation({
    required this.record,
    required this.rawToken,
    required this.inviteUrl,
  });
}

/// Generates a cryptographically secure random URL-safe token (>= 128 bits).
String generateInvitationToken({Random? random}) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(
    invitationTokenByteLength,
    (_) => rng.nextInt(256),
  );
  return base64UrlEncode(bytes).replaceAll('=', '');
}

/// Computes the lowercase SHA-256 hex digest of [rawToken].
///
/// Only this digest is stored in `undangan.token_hash` (both in local SQLite
/// and in Supabase Postgres).
String hashInvitationToken(String rawToken) {
  final digest = sha256.convert(utf8.encode(rawToken));
  return digest.toString();
}

/// Builds the web confirmation link pointing to `web_nota/undangan.html`.
Uri buildInvitationUrl({
  String baseWebUrl = defaultWebNotaBaseUrl,
  required String rawToken,
}) {
  final normalizedBase = baseWebUrl.endsWith('/')
      ? baseWebUrl.substring(0, baseWebUrl.length - 1)
      : baseWebUrl;
  return Uri.parse('$normalizedBase/undangan.html').replace(
    queryParameters: {'token': rawToken},
  );
}

/// Converts an Indonesian phone number to digits-only international format for
/// `https://wa.me/<digits>` (e.g. `0812-3456-7890` -> `6281234567890`).
String? formatWhatsappE164Digits(String? phoneNumber) {
  final digits = extractPhoneDigits(phoneNumber);
  if (digits.isEmpty) return null;
  if (digits.startsWith('0')) {
    return '62${digits.substring(1)}';
  }
  if (digits.startsWith('8')) {
    return '62$digits';
  }
  return digits;
}

/// Builds a `https://wa.me/` URI with prefilled message text.
Uri buildWhatsappInviteUri({
  String? whatsappNumber,
  required String message,
}) {
  final e164 = formatWhatsappE164Digits(whatsappNumber);
  final path = e164 != null ? '/$e164' : '/';
  return Uri(
    scheme: 'https',
    host: 'wa.me',
    path: path,
    queryParameters: {'text': message},
  );
}

/// Platform abstraction for opening WhatsApp (or fallback share/browser URL).
abstract class WhatsappLauncher {
  Future<bool> openInvite({
    String? whatsappNumber,
    required String message,
  });
}

class UrlLauncherWhatsappLauncher implements WhatsappLauncher {
  const UrlLauncherWhatsappLauncher();

  @override
  Future<bool> openInvite({
    String? whatsappNumber,
    required String message,
  }) async {
    final uri = buildWhatsappInviteUri(
      whatsappNumber: whatsappNumber,
      message: message,
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

final whatsappLauncherProvider = Provider<WhatsappLauncher>((ref) {
  return const UrlLauncherWhatsappLauncher();
});
