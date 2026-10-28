import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/widgets/vat_mode.dart';
import 'package:hanio_app/features/bundles/data/bundle_pricing.dart';

void main() {
  test('KDV dahil -> haric (4 hane) ve geri', () {
    expect(vatExclusive(1500, 10), 1363.6364);
    expect(vatExclusive(120, 20), 100);
    expect(vatExclusive(50, 0), 50);
    expect(vatInclusive(1363.6364, 10), 1500);
  });

  test('paket KDV orani liste tutarlariyla agirlikli', () {
    BundleLine l(double price, double tax, double q) => BundleLine(
        {'id': 'x', 'price': price, 'currency': 'TRY', 'tax_rate': tax}, q);
    // 100 TL x1 %10 + 300 TL x1 %20 -> (10 + 60) / 400 = %17,5
    expect(
        bundleVatRate(
            [l(100, 10, 1), l(300, 20, 1)], 'TRY', const FxTable.empty()),
        17.5);
    // Liste 0 ise miktarla
    expect(
        bundleVatRate([l(0, 10, 1), l(0, 20, 3)], 'TRY', const FxTable.empty()),
        17.5);
  });
}
