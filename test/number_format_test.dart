import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/utils/number_format.dart';

void main() {
  test('groups thousands with commas', () {
    expect(groupThousands(0), '0');
    expect(groupThousands(999), '999');
    expect(groupThousands(1000), '1,000');
    expect(groupThousands(25000), '25,000');
    expect(groupThousands(1234567), '1,234,567');
    expect(groupThousands(-4200), '-4,200');
  });
}
