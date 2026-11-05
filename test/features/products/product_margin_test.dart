import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/products/logic/product_margin.dart';

void main() {
  test('ayni para biriminde marj satis fiyati uzerinden hesaplanir', () {
    expect(
        productMarginPercent(
            price: 200, priceCurrency: 'TRY', cost: 150, costCurrency: 'TRY'),
        25);
  });

  test('farkli para biriminde marj hesaplanmaz (kur yok)', () {
    expect(
        productMarginPercent(
            price: 100, priceCurrency: 'USD', cost: 2000, costCurrency: 'TRY'),
        isNull);
  });

  test('bos para birimi TRY sayilir; satis fiyati 0 ise marj yok', () {
    expect(
        productMarginPercent(
            price: 100, priceCurrency: '', cost: 40, costCurrency: 'try'),
        60);
    expect(
        productMarginPercent(
            price: 0, priceCurrency: 'TRY', cost: 10, costCurrency: 'TRY'),
        isNull);
  });
}
