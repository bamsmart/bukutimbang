import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Maximum number of days a staff device may stay offline before it must
/// reconnect to verify that access has not been revoked (`UC-26`, K2).
const int staffMaxOfflineDays = 7;

/// Result of checking whether a staff device may open weighing offline.
class StaffOfflineCheckResult {
  final bool allowed;
  final int? daysSinceLastSync;

  const StaffOfflineCheckResult({
    required this.allowed,
    this.daysSinceLastSync,
  });
}

/// Pure domain guard for the 7-day offline sync limit on staff devices.
///
/// Rules (`docs/usecase/UC-26-petugas-timbang.md`, K2):
/// - Day 0 through exactly 7 days (`elapsed <= Duration(days: 7)`): allowed.
/// - Past 7 days (e.g. day 8, or `elapsed > Duration(days: 7)`): blocked;
///   staff must connect to the internet first.
/// - Missing `lastSyncedUtc`: blocked (never verified online).
class StaffOfflineGuard {
  final int maxOfflineDays;

  const StaffOfflineGuard({this.maxOfflineDays = staffMaxOfflineDays});

  StaffOfflineCheckResult evaluate({
    required DateTime? lastSyncedUtc,
    required DateTime nowUtc,
  }) {
    if (lastSyncedUtc == null) {
      return const StaffOfflineCheckResult(allowed: false);
    }

    final synced = lastSyncedUtc.toUtc();
    final now = nowUtc.toUtc();
    final elapsed = now.difference(synced);

    // If device clock moved backward before lastSyncedUtc, treat elapsed as 0
    // (separate clock-skew check handles tampered clocks).
    if (elapsed.isNegative) {
      return const StaffOfflineCheckResult(
        allowed: true,
        daysSinceLastSync: 0,
      );
    }

    final limit = Duration(days: maxOfflineDays);
    final allowed = elapsed <= limit;
    return StaffOfflineCheckResult(
      allowed: allowed,
      daysSinceLastSync: elapsed.inDays,
    );
  }
}

/// Validation result for a per-user PIN on a shared weighing device.
class PinValidationResult {
  final bool isValid;
  final String? errorCode;

  const PinValidationResult._(this.isValid, this.errorCode);

  static const PinValidationResult valid = PinValidationResult._(true, null);

  factory PinValidationResult.invalid(String code) =>
      PinValidationResult._(false, code);
}

/// Validates a 4–6 digit numeric PIN.
PinValidationResult validatePinFormat(String pin) {
  final trimmed = pin.trim();
  if (trimmed.length < 4 || trimmed.length > 6) {
    return PinValidationResult.invalid('length');
  }
  if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
    return PinValidationResult.invalid('digits_only');
  }
  return PinValidationResult.valid;
}

/// Stored salted SHA-256 hash of a user's local device PIN.
///
/// Raw PINs are NEVER persisted or synced to the server.
class StoredUserPin {
  final String accountId;
  final String displayName;
  final String saltHex;
  final String hashHex;
  final String updatedAtIso;

  const StoredUserPin({
    required this.accountId,
    required this.displayName,
    required this.saltHex,
    required this.hashHex,
    required this.updatedAtIso,
  });

  Map<String, Object?> toJson() => {
    'account_id': accountId,
    'display_name': displayName,
    'salt_hex': saltHex,
    'hash_hex': hashHex,
    'updated_at_iso': updatedAtIso,
  };

  factory StoredUserPin.fromJson(Map<String, Object?> map) {
    return StoredUserPin(
      accountId: map['account_id'] as String,
      displayName: map['display_name'] as String,
      saltHex: map['salt_hex'] as String,
      hashHex: map['hash_hex'] as String,
      updatedAtIso: map['updated_at_iso'] as String,
    );
  }
}

/// Cryptographic hashing helper for per-user shared-device PINs.
class PinHashHelper {
  PinHashHelper._();

  static String generateSaltHex({Random? random}) {
    final rng = random ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String computeHashHex({
    required String accountId,
    required String pin,
    required String saltHex,
  }) {
    final input = '$saltHex:$accountId:${pin.trim()}';
    return sha256.convert(utf8.encode(input)).toString();
  }

  static StoredUserPin createRecord({
    required String accountId,
    required String displayName,
    required String pin,
    required String updatedAtIso,
    Random? random,
  }) {
    final check = validatePinFormat(pin);
    if (!check.isValid) {
      throw ArgumentError.value(pin, 'pin', 'PIN must be 4-6 digits');
    }
    final salt = generateSaltHex(random: random);
    final hash = computeHashHex(
      accountId: accountId,
      pin: pin,
      saltHex: salt,
    );
    return StoredUserPin(
      accountId: accountId,
      displayName: displayName,
      saltHex: salt,
      hashHex: hash,
      updatedAtIso: updatedAtIso,
    );
  }

  static bool verify(StoredUserPin record, String candidatePin) {
    final computed = computeHashHex(
      accountId: record.accountId,
      pin: candidatePin,
      saltHex: record.saltHex,
    );
    return _constantTimeEquals(record.hashHex, computed);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

/// Device-local storage for per-user PINs (never synced to server).
abstract class DevicePinStore {
  Future<List<StoredUserPin>> listAll();
  Future<StoredUserPin?> getForAccount(String accountId);
  Future<void> save(StoredUserPin record);
  Future<void> remove(String accountId);
}

class InMemoryDevicePinStore implements DevicePinStore {
  final Map<String, StoredUserPin> _records = {};

  @override
  Future<List<StoredUserPin>> listAll() async =>
      _records.values.toList()
        ..sort((a, b) => a.displayName.compareTo(b.displayName));

  @override
  Future<StoredUserPin?> getForAccount(String accountId) async =>
      _records[accountId];

  @override
  Future<void> save(StoredUserPin record) async {
    _records[record.accountId] = record;
  }

  @override
  Future<void> remove(String accountId) async {
    _records.remove(accountId);
  }
}

class FileDevicePinStore implements DevicePinStore {
  final Future<File> Function() _resolveFile;

  const FileDevicePinStore(this._resolveFile);

  Future<Map<String, StoredUserPin>> _readMap() async {
    final file = await _resolveFile();
    if (!await file.exists()) return {};
    final content = await file.readAsString();
    if (content.trim().isEmpty) return {};
    final decoded = jsonDecode(content) as List<dynamic>;
    final map = <String, StoredUserPin>{};
    for (final item in decoded) {
      final rec = StoredUserPin.fromJson(
        Map<String, Object?>.from(item as Map),
      );
      map[rec.accountId] = rec;
    }
    return map;
  }

  Future<void> _writeMap(Map<String, StoredUserPin> map) async {
    final file = await _resolveFile();
    await file.parent.create(recursive: true);
    final payload = map.values.map((r) => r.toJson()).toList();
    await file.writeAsString(jsonEncode(payload));
  }

  @override
  Future<List<StoredUserPin>> listAll() async {
    final map = await _readMap();
    return map.values.toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
  }

  @override
  Future<StoredUserPin?> getForAccount(String accountId) async {
    final map = await _readMap();
    return map[accountId];
  }

  @override
  Future<void> save(StoredUserPin record) async {
    final map = await _readMap();
    map[record.accountId] = record;
    await _writeMap(map);
  }

  @override
  Future<void> remove(String accountId) async {
    final map = await _readMap();
    map.remove(accountId);
    await _writeMap(map);
  }
}
