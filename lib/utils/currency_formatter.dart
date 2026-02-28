import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final NumberFormat currencyFormat = NumberFormat.currency(
  locale: 'es_CL',
  symbol: '\$',
  decimalDigits: 0,
  customPattern: '\u00A4 #,###', // Force symbol ($) then space then number
);

/// Strips dot separators and parses a formatted string like "1.500.000" to int.
int parseFormattedInt(String text) {
  final cleaned = text.replaceAll('.', '');
  return int.tryParse(cleaned) ?? 0;
}

/// Formats a numeric string with dots as thousands separators in real-time.
/// Example: typing "2000" shows "2.000", typing "1500000" shows "1.500.000".
class ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Strip everything that's not a digit
    final digitsOnly = newValue.text.replaceAll(RegExp(r'[^\d]'), '');

    if (digitsOnly.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Format with dots as thousands separator
    final formatted = _formatWithDots(digitsOnly);

    // Calculate new cursor position
    // Count how many digits are before the cursor in the new (unformatted) text
    final newCursorPos = newValue.selection.baseOffset;
    int digitsBeforeCursor = 0;
    for (int i = 0; i < newCursorPos && i < newValue.text.length; i++) {
      if (RegExp(r'\d').hasMatch(newValue.text[i])) {
        digitsBeforeCursor++;
      }
    }

    // Find the position in the formatted string that corresponds to this many digits
    int formattedCursorPos = 0;
    int digitsSeen = 0;
    for (int i = 0; i < formatted.length; i++) {
      if (digitsSeen == digitsBeforeCursor) break;
      if (RegExp(r'\d').hasMatch(formatted[i])) {
        digitsSeen++;
      }
      formattedCursorPos = i + 1;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: formattedCursorPos.clamp(0, formatted.length),
      ),
    );
  }

  String _formatWithDots(String digits) {
    final buffer = StringBuffer();
    final length = digits.length;
    for (int i = 0; i < length; i++) {
      if (i > 0 && (length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
