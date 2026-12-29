/// Integer half-up division without floating-point arithmetic.
///
/// Matches `bulat(a, b)` in `docs/skema-data.md`:
/// - For `a >= 0` and `b > 0`, halves round up: `(2 * a + b) ~/ (2 * b)`.
/// - Uses quotient/remainder arithmetic so large 64-bit integers do not overflow.
/// - For `a < 0`, rounds symmetrically half away from zero: `-roundHalfUp(-a, b)`.
int roundHalfUp(int a, int b) {
  if (b <= 0) {
    throw ArgumentError.value(b, 'b', 'Denominator must be greater than zero');
  }
  if (a == 0) return 0;
  if (a < 0) return -roundHalfUp(-a, b);

  final quotient = a ~/ b;
  final remainder = a % b;
  // Equivalent to `2 * remainder >= b` without risking 2 * remainder overflow.
  return remainder >= b - remainder ? quotient + 1 : quotient;
}

/// Formats an integer Rupiah amount in Indonesian style without using `double`.
///
/// Examples:
/// - `0` -> `'Rp0'`
/// - `150000` -> `'Rp150.000'`
/// - `-19000` -> `'-Rp19.000'`
String formatRupiah(int amount) {
  final isNegative = amount < 0;
  final digits = (isNegative ? -amount : amount).toString();
  final grouped = _groupThousands(digits);
  return isNegative ? '-Rp$grouped' : 'Rp$grouped';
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
