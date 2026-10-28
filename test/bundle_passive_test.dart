import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/bundles/data/bundle_repository.dart';

void main() {
  test('passiveProductsOf yalniz pasif URUN bilesenlerini dondurur', () {
    final b = {
      'items': [
        {
          'product_id': 'p1',
          'quantity': 1,
          'product': {'id': 'p1', 'name': 'Eski Model', 'is_active': false}
        },
        {
          'product_id': 'p2',
          'quantity': 1,
          'product': {'id': 'p2', 'name': 'Implant', 'is_active': true}
        },
        {
          'category': 'Abutment',
          'quantity': 5,
          'category_info': {'avg_price': 1000}
        },
      ],
    };
    expect(passiveProductsOf(b), ['Eski Model']);
    expect(passiveProductsOf({'items': []}), isEmpty);
  });
}
