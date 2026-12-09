import 'package:flutter_test/flutter_test.dart';
import 'package:food_rescue_mobile/models/request_amount.dart';

void main() {
  test('resource quantity follows unit precision', () {
    expect(resourceQuantityAmount('2', unit: 'pcs'), BigInt.from(2000));
    expect(resourceQuantityAmount('2.000', unit: 'box'), BigInt.from(2000));
    expect(resourceQuantityAmount('2.5', unit: 'kg'), BigInt.from(2500));
    expect(resourceQuantityAmount(' 2,5 ', unit: 'KG'), BigInt.from(2500));
    expect(resourceQuantityAmount('2.5', unit: 'pcs'), isNull);
    expect(resourceQuantityAmount('2.5001', unit: 'kg'), isNull);
    expect(resourceQuantityAmount('0', unit: 'kg'), isNull);
  });
}
