import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/bundles/data/bundle_pricing.dart';

double _baseSum(List<({double qty, double unitPrice})> lines,
    List<({double unitPrice, double discount})> out) {
  var s = 0.0;
  for (var i = 0; i < lines.length; i++) {
    s += lines[i].qty * out[i].unitPrice - out[i].discount;
  }
  return s;
}

void main() {
  // hanio-api order/bundle_pricing_test.go ile ayni senaryolar.
  final cases = <String, (List<({double qty, double unitPrice})>, double)>{
    'indirimli': ([(qty: 2, unitPrice: 100), (qty: 1, unitPrice: 50)], 200),
    'liste fiyati': ([(qty: 1, unitPrice: 10), (qty: 3, unitPrice: 5)], 25),
    'yuvarlama': (
      [
        (qty: 3, unitPrice: 33.33),
        (qty: 7, unitPrice: 1.11),
        (qty: 1, unitPrice: 0.01)
      ],
      99.99
    ),
    'listeden yuksek': ([(qty: 2, unitPrice: 10), (qty: 1, unitPrice: 30)], 80),
    'liste sifir': ([(qty: 2, unitPrice: 0), (qty: 1, unitPrice: 0)], 90),
    'sifir hedef': ([(qty: 1, unitPrice: 40)], 0),
  };

  cases.forEach((name, c) {
    test('allocateBundle: $name', () {
      final out = allocateBundle(c.$1, c.$2);
      expect(_baseSum(c.$1, out), closeTo(c.$2, 0.0001));
      expect(out.every((o) => o.unitPrice >= 0), isTrue);
    });
  });

  test('allocateBundle: indirim orantili, birim fiyat liste fiyati kalir', () {
    final out = allocateBundle(
        [(qty: 2, unitPrice: 100), (qty: 1, unitPrice: 50)], 200);
    expect(out[0], (unitPrice: 100.0, discount: 40.0));
    expect(out[1], (unitPrice: 50.0, discount: 10.0));
  });

  test('FxTable: doviz cevirimi ve kur yoksa ham deger', () {
    const fx = FxTable({'USD': 40, 'EUR': 50});
    expect(fx.convert(10, 'USD', 'TRY'), 400);
    expect(fx.convert(500, 'TRY', 'EUR'), 10);
    expect(fx.convert(10, 'USD', 'EUR'), 8);
    expect(fx.convert(7, 'GBP', 'TRY'), 7);
    expect(fx.canConvert('GBP', 'TRY'), isFalse);
  });

  test('bundleListTotal + bundleSavingPct', () {
    const fx = FxTable({'USD': 40});
    final lines = [
      BundleLine({'id': 'a', 'price': 100, 'currency': 'TRY'}, 2),
      BundleLine({'id': 'b', 'price': 5, 'currency': 'USD'}, 1),
    ];
    final total = bundleListTotal(lines, 'TRY', fx);
    expect(total, 400);
    expect(bundleSavingPct(total, 360), closeTo(10, 1e-9));
  });
}
