import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/products/logic/price_tiers.dart';

// API kurali ile ayni vakalar: hanio-api product/tier_logic_test.go.
void main() {
  const tiers = [PriceTier(100, 90), PriceTier(200, 80)];

  test('aktif kademe: ulasilan en yuksek esik', () {
    expect(activeTier(tiers, 1), isNull);
    expect(activeTier(tiers, 99.99), isNull);
    expect(activeTier(tiers, 100), const PriceTier(100, 90));
    expect(activeTier(tiers, 150), const PriceTier(100, 90));
    expect(activeTier(tiers, 200), const PriceTier(200, 80));
    expect(activeTier(tiers, 1000), const PriceTier(200, 80));
    expect(activeTier(const [], 500), isNull);
    expect(activeTier(const [PriceTier(200, 80), PriceTier(100, 90)], 250),
        const PriceTier(200, 80));
  });

  test('sonraki kademe', () {
    expect(nextTier(tiers, 50), const PriceTier(100, 90));
    expect(nextTier(tiers, 100), const PriceTier(200, 80));
    expect(nextTier(tiers, 500), isNull);
  });

  test('JSON okuma siralar, bozuk satirlari atlar', () {
    expect(parsePriceTiers(null), isEmpty);
    expect(parsePriceTiers('x'), isEmpty);
    expect(
        parsePriceTiers([
          {'min_qty': 200, 'unit_price': 80},
          {'min_qty': '100', 'unit_price': 90.5},
          {'min_qty': 0, 'unit_price': 5},
          {'min_qty': 10, 'unit_price': 0},
          {'unit_price': 5},
          'bozuk',
        ]),
        const [PriceTier(100, 90.5), PriceTier(200, 80)]);
    expect(const PriceTier(50, 95).toJson(), {'min_qty': 50, 'unit_price': 95});
  });

  test('zarar etmeyecegi en dusuk fiyat: maliyet, kur ve yuvarlama', () {
    expect(
        breakEvenUnitPrice(
            cost: 52.5, costCurrency: 'TRY', priceCurrency: 'TRY'),
        52.5);
    expect(breakEvenUnitPrice(cost: 10, costCurrency: '', priceCurrency: 'try'),
        10);
    // USD maliyet, TRY satis: 2 USD x 34,25 = 68,50 TRY.
    expect(
        breakEvenUnitPrice(
            cost: 2,
            costCurrency: 'USD',
            priceCurrency: 'TRY',
            rates: const {'USD': 34.25}),
        68.5);
    // TRY maliyet, EUR satis: 100 / 37 = 2,7027.. -> kurusa yukari 2,71.
    expect(
        breakEvenUnitPrice(
            cost: 100,
            costCurrency: 'TRY',
            priceCurrency: 'EUR',
            rates: const {'EUR': 37}),
        2.71);
    // Kur ya da maliyet yoksa ipucu yok.
    expect(
        breakEvenUnitPrice(cost: 2, costCurrency: 'USD', priceCurrency: 'TRY'),
        isNull);
    expect(
        breakEvenUnitPrice(cost: 0, costCurrency: 'TRY', priceCurrency: 'TRY'),
        isNull);
  });

  test('form dogrulamasi API kurallariyla ayni', () {
    expect(validatePriceTiers(const []), isNull);
    expect(
        validatePriceTiers(const [
          (minQty: 100, price: 90),
          (minQty: 200, price: 80),
        ]),
        isNull);
    expect(validatePriceTiers(const [(minQty: null, price: 10)])?.issue,
        PriceTierIssue.badQty);
    expect(validatePriceTiers(const [(minQty: 0, price: 10)])?.issue,
        PriceTierIssue.badQty);
    expect(validatePriceTiers(const [(minQty: 10, price: 0)])?.issue,
        PriceTierIssue.badPrice);
    expect(validatePriceTiers(const [(minQty: 10, price: null)])?.issue,
        PriceTierIssue.badPrice);
    final dup = validatePriceTiers(const [
      (minQty: 10, price: 5),
      (minQty: 10, price: 6),
    ]);
    expect(dup?.issue, PriceTierIssue.duplicateQty);
    expect(dup?.index, 1);
    final many = [
      for (var i = 1; i <= 11; i++) (minQty: i.toDouble(), price: 1.0)
    ];
    expect(validatePriceTiers(many)?.issue, PriceTierIssue.tooMany);
  });
}
