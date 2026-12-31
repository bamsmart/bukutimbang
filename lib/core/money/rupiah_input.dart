import 'package:bukutimbang/core/money/money.dart';
import 'package:flutter/services.dart';

/// Reads whole rupiah typed as `14000` or `14.000`. Returns null when [raw]
/// holds no digits.
int? parseRupiahInput(String raw) =>
    int.tryParse(raw.replaceAll(RegExp('[^0-9]'), ''));

/// Accepts digits only and groups thousands while typing (`14000` becomes
/// `14.000`), so a missing or extra zero is easy to notice.
class RupiahInputFormatter extends TextInputFormatter {
  const RupiahInputFormatter();

  /// Twelve digits keep every amount far inside 64-bit integer math.
  static const int _maxDigits = 12;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp('[^0-9]'), '');
    if (digits.length > _maxDigits) return oldValue;
    final amount = int.tryParse(digits);
    final text = amount == null
        ? ''
        : formatRupiah(amount).replaceFirst('Rp', '');
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
