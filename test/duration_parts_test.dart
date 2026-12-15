import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/utils/duration_format.dart';

void main() {
  test('a duration splits into numbers and units, seconds kept', () {
    expect(Duration.zero.parts, [('0', 'min')]);
    expect(const Duration(seconds: 45).parts, [('45', 's')]);
    expect(const Duration(minutes: 1).parts, [('1', 'min')]);
    expect(const Duration(minutes: 12, seconds: 5).parts, [
      ('12', 'min'),
      ('5', 's'),
    ]);
    expect(const Duration(hours: 1, minutes: 5, seconds: 9).parts, [
      ('1', 'h'),
      ('5', 'min'),
    ]);
  });
}
