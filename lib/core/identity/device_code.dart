import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Generates a 4-character alphanumeric device code (`kode_hp`) once per
/// installation, avoiding visually ambiguous characters (0/O, 1/I/L).
String generateDeviceCode([Random? random]) {
  const alphabet = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
  final rng = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 4; i++) {
    buffer.write(alphabet[rng.nextInt(alphabet.length)]);
  }
  return buffer.toString();
}

/// Validates that a `kode_hp` has exactly 4 uppercase alphanumeric characters.
bool isValidDeviceCode(String code) {
  return RegExp(r'^[A-Z0-9]{4}$').hasMatch(code);
}

/// Provides the current device's `kode_hp`.
///
/// Overridden at app startup with the persisted code or in tests with a fixed
/// value such as `'K7QD'`.
final deviceCodeProvider = Provider<String>((ref) => generateDeviceCode());
