import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/data/purchase_service.dart';

void main() {
  test('dollars read as \$11.99 whatever the phone region', () {
    expect(displayPrice('11,99 USD', 'USD', 11.99), r'$11.99');
    expect(displayPrice(r'$9.99', 'USD', 9.99), r'$9.99');
  });

  test('other currencies keep the store format', () {
    expect(displayPrice('9,99 €', 'EUR', 9.99), '9,99 €');
  });
}
