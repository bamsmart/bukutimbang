import 'dart:convert';
import 'dart:io';

/// Loads formula test fixtures from `docs/contoh-hitungan.json`.
class CalculationExamples {
  final Map<String, dynamic> _data;

  CalculationExamples._(this._data);

  /// Loads `docs/contoh-hitungan.json` from the repository root.
  factory CalculationExamples.load({
    String path = 'docs/contoh-hitungan.json',
  }) {
    final raw = File(path).readAsStringSync();
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return CalculationExamples._(decoded);
  }

  /// All available formula group keys (excluding metadata `keterangan`).
  Set<String> get groupKeys =>
      _data.keys.where((k) => k != 'keterangan').toSet();

  /// Returns all test cases for a formula group key, e.g. `R4_bagi_hasil`.
  List<Map<String, dynamic>> group(String key) {
    final value = _data[key];
    if (value is! List) {
      throw ArgumentError.value(
        key,
        'key',
        'Formula group not found in docs/contoh-hitungan.json',
      );
    }
    return value
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList(growable: false);
  }
}
