/// Formats an integer weight in grams as kilograms in Indonesian style
/// without using `double`.
///
/// Examples:
/// - `0` -> `'0 kg'`
/// - `1000` -> `'1 kg'`
/// - `52400` -> `'52,4 kg'`
/// - `49780` -> `'49,78 kg'`
/// - `1140000` -> `'1.140 kg'`
/// - `-2500` -> `'-2,5 kg'`
String formatKg(int grams, {bool withUnit = true}) {
  final isNegative = grams < 0;
  final absGrams = isNegative ? -grams : grams;
  final wholeKg = absGrams ~/ 1000;
  final remGrams = absGrams % 1000;

  final wholeText = _groupThousands(wholeKg.toString());
  final sign = isNegative ? '-' : '';
  final unit = withUnit ? ' kg' : '';

  if (remGrams == 0) {
    return '$sign$wholeText$unit';
  }

  final fracText = remGrams
      .toString()
      .padLeft(3, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '$sign$wholeText,$fracText$unit';
}

/// Parses a user-entered kilogram string into integer grams without using `double`
/// (`UC-08-T1`).
///
/// Rules per `docs/usecase/UC-08-catat-timbang.md`:
/// - Comma `,` is always the decimal separator (`52,4` -> `52400`, `0,05` -> `50`).
/// - Dot `.` followed by exactly 3 digits is a thousands separator (`1.250` -> `1250000`).
/// - Dot `.` followed by 1 or 2 digits is treated as a decimal separator (`52.4` -> `52400`).
/// - Combined Indonesian format works (`1.250,5` -> `1250500`).
/// - Returns `null` for empty, negative, or malformed inputs.
int? parseKgToGram(String raw) {
  final trimmed = raw.trim().replaceAll(' ', '');
  if (trimmed.isEmpty) return null;
  if (trimmed.startsWith('-') || trimmed.startsWith('+')) return null;

  // Only digits, dots, and commas are allowed.
  if (!RegExp(r'^[0-9.,]+$').hasMatch(trimmed)) return null;

  String integerPart;
  String decimalPart = '';

  final commaCount = ','.allMatches(trimmed).length;
  if (commaCount > 1) return null;

  if (commaCount == 1) {
    // Comma is always the decimal separator; any dots before it must be valid
    // thousands separators (groups of 3 digits).
    final parts = trimmed.split(',');
    final rawInt = parts[0];
    decimalPart = parts[1];
    if (decimalPart.contains('.')) return null;
    if (rawInt.isEmpty && decimalPart.isEmpty) return null;

    if (rawInt.contains('.')) {
      if (!_isValidThousandsFormat(rawInt)) return null;
      integerPart = rawInt.replaceAll('.', '');
    } else {
      integerPart = rawInt.isEmpty ? '0' : rawInt;
    }
  } else {
    // No comma present. Check dots.
    final dotCount = '.'.allMatches(trimmed).length;
    if (dotCount == 0) {
      integerPart = trimmed;
    } else if (_isValidThousandsFormat(trimmed)) {
      // Every dot is followed by exactly 3 digits -> thousands separator (K5: 1.250 = 1250 kg).
      integerPart = trimmed.replaceAll('.', '');
    } else if (dotCount == 1) {
      final parts = trimmed.split('.');
      final afterDot = parts[1];
      // Dot followed by 1 or 2 digits (or >3 digits) -> decimal separator (`52.4` = 52.4 kg).
      if (afterDot.isEmpty) return null;
      integerPart = parts[0].isEmpty ? '0' : parts[0];
      decimalPart = afterDot;
    } else {
      return null;
    }
  }

  final wholeKg = int.tryParse(integerPart);
  if (wholeKg == null || wholeKg < 0) return null;

  var extraGrams = 0;
  if (decimalPart.isNotEmpty) {
    if (!RegExp(r'^[0-9]+$').hasMatch(decimalPart)) return null;
    if (decimalPart.length <= 3) {
      extraGrams = int.parse(decimalPart.padRight(3, '0'));
    } else {
      final firstThree = int.parse(decimalPart.substring(0, 3));
      final fourthDigit = int.parse(decimalPart[3]);
      extraGrams = fourthDigit >= 5 ? firstThree + 1 : firstThree;
    }
  }

  return wholeKg * 1000 + extraGrams;
}

bool _isValidThousandsFormat(String s) {
  final parts = s.split('.');
  if (parts.length < 2) return false;
  if (parts[0].isEmpty || parts[0].length > 3 || parts[0].startsWith('0')) {
    return false;
  }
  for (var i = 1; i < parts.length; i++) {
    if (parts[i].length != 3) return false;
  }
  return true;
}

String _groupThousands(String digits) {
  final buffer = StringBuffer();
  final length = digits.length;
  for (var i = 0; i < length; i++) {
    if (i > 0 && (length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
