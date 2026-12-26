import 'package:flutter/services.dart';

/// Keeps a number field at or under [max]: a keystroke that would take it past
/// is refused, so the field never shows a value the app would throw away.
class MaxValueFormatter extends TextInputFormatter {
  const MaxValueFormatter(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    final value = int.tryParse(newValue.text);
    if (value == null || value > max) return oldValue;
    return newValue;
  }
}
