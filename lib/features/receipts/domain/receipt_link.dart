import 'dart:convert';
import 'dart:math';

import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Receipt share links expire after 30 days per UC-09.
const Duration receiptLinkValidityDuration = Duration(days: 30);

/// Default base URL for the static `web_nota/` receipt page.
const String defaultReceiptWebBaseUrl = 'https://nota.bukutimbang.id';

/// Transient result returned when generating a receipt share link.
/// [rawToken] is NEVER persisted to SQLite or Supabase.
class CreatedReceiptLink {
  final ReceiptLinkRecord record;
  final String rawToken;
  final Uri shareUrl;

  const CreatedReceiptLink({
    required this.record,
    required this.rawToken,
    required this.shareUrl,
  });
}

/// Generates a cryptographically secure 192-bit (>= 128-bit) URL-safe token.
String generateReceiptToken({Random? random}) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(24, (_) => rng.nextInt(256));
  return base64UrlEncode(bytes).replaceAll('=', '');
}

/// Hashes [rawToken] with SHA-256 hex for storage in `tautan_nota.token_hash`.
String hashReceiptToken(String rawToken) {
  return sha256.convert(utf8.encode(rawToken)).toString();
}

/// Builds the public `web_nota/nota.html` URI carrying [rawToken].
Uri buildReceiptShareUrl({
  required String rawToken,
  String baseWebUrl = defaultReceiptWebBaseUrl,
}) {
  final cleanBase = baseWebUrl.endsWith('/')
      ? baseWebUrl.substring(0, baseWebUrl.length - 1)
      : baseWebUrl;
  return Uri.parse('$cleanBase/nota.html').replace(
    queryParameters: {'token': rawToken},
  );
}

/// Builds a concise Indonesian WhatsApp/share message for a locked receipt.
String buildReceiptShareMessage({
  required String businessName,
  required String receiptNumber,
  required String memberName,
  required String totalKgText,
  required String totalRupiahText,
  required Uri shareUrl,
}) {
  return '$businessName\n'
      'Nota $receiptNumber — $memberName\n'
      'Netto: $totalKgText • Total: $totalRupiahText\n'
      'Lihat nota: $shareUrl';
}

/// Normalizes an Indonesian WhatsApp phone number to `62...` digits.
String normalizeWhatsappDigits(String? raw) {
  final digits = (raw ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';
  if (digits.startsWith('0')) return '62${digits.substring(1)}';
  return digits;
}

/// Channel used when sharing a receipt (`UC-09-T4`, `T8`).
enum ReceiptShareChannel { whatsapp, systemFallback, failed }

/// Fallback share menu abstraction when WhatsApp is unavailable (`UC-09-T8`).
abstract interface class SystemShareFallback {
  Future<bool> share({
    required String text,
    String? imagePath,
    String? subject,
  });
}

class DefaultSystemShareFallback implements SystemShareFallback {
  const DefaultSystemShareFallback();

  @override
  Future<bool> share({
    required String text,
    String? imagePath,
    String? subject,
  }) async {
    final fallbackUri = Uri(
      scheme: 'sms',
      queryParameters: {'body': text},
    );
    if (await canLaunchUrl(fallbackUri)) {
      return launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}

/// Dispatches receipt share links via WhatsApp with automatic fallback to the
/// system share menu (`UC-09-T4`, `T8`).
class ReceiptShareLauncher {
  final Future<bool> Function(Uri uri) _launchExternalUri;
  final SystemShareFallback _fallback;

  ReceiptShareLauncher({
    Future<bool> Function(Uri uri)? launchExternalUri,
    SystemShareFallback fallback = const DefaultSystemShareFallback(),
  }) : _launchExternalUri = launchExternalUri ?? _defaultLaunch,
       _fallback = fallback;

  static Future<bool> _defaultLaunch(Uri uri) async {
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }

  Future<ReceiptShareChannel> shareReceipt({
    String? whatsappNumber,
    required String message,
    String? imagePath,
    String? subject,
  }) async {
    final normalized = normalizeWhatsappDigits(whatsappNumber);
    final waUri = normalized.isNotEmpty
        ? Uri.parse(
            'https://wa.me/$normalized?text=${Uri.encodeComponent(message)}',
          )
        : Uri.parse('https://wa.me/?text=${Uri.encodeComponent(message)}');

    final openedWa = await _launchExternalUri(waUri);
    if (openedWa) return ReceiptShareChannel.whatsapp;

    final sharedFallback = await _fallback.share(
      text: message,
      imagePath: imagePath,
      subject: subject,
    );
    return sharedFallback
        ? ReceiptShareChannel.systemFallback
        : ReceiptShareChannel.failed;
  }
}

final receiptShareLauncherProvider = Provider<ReceiptShareLauncher>(
  (ref) => ReceiptShareLauncher(),
);
