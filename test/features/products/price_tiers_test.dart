import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/products/logic/price_tiers.dart';

// API kurali ile ayni vakalar: hanio-api product/tier_logic_test.go.
void main() {
  const tiers = [PriceTier(100, 10), PriceTier(200, 20)];

  test('esige ulasilinca kademe kampanyanin yerine gecer', () {
    expect(effectiveDiscount(5, tiers, 1), 5);
    expect(effectiveDiscount(5, tiers, 99.99), 5);
    expect(effectiveDiscount(5, tiers, 100), 10);
    expect(effectiveDiscount(0, tiers, 150), 10);
    expect(effectiveDiscount(5, tiers, 200), 20);
    // Kademe kampanyadan dusuk olsa da kademe gecer (cifte indirim yok).
    expect(effectiveDiscount(30, tiers, 1000), 20);
    expect(effectiveDiscount(7, const [], 500), 7);
    expect(
        effectiveDiscount(
            0, const [PriceTier(200, 20), PriceTier(100, 10)], 250),
        20);
  });

  test('aktif ve sonraki kademe', () {
    expect(activeTier(tiers, 50), isNull);
    expect(activeTier(tiers, 150), const PriceTier(100, 10));
    expect(activeTier(tiers, 200), const PriceTier(200, 20));
    expect(nextTier(tiers, 50), const PriceTier(100, 10));
    expect(nextTier(tiers, 100), const PriceTier(200, 20));
    expect(nextTier(tiers, 500), isNull);
  });

  test('JSON okuma siralar, bozuk satirlari atlar', () {
    expect(parsePriceTiers(null), isEmpty);
    expect(parsePriceTiers('x'), isEmpty);
    expect(
        parsePriceTiers([
          {'min_qty': 200, 'discount_rate': 20},
          {'min_qty': '100', 'discount_rate': 10.5},
          {'min_qty': 0, 'discount_rate': 5},
          {'discount_rate': 5},
          'bozuk',
        ]),
        const [PriceTier(100, 10.5), PriceTier(200, 20)]);
    expect(
        const PriceTier(50, 5).toJson(), {'min_qty': 50, 'discount_rate': 5});
  });

  test('form dogrulamasi API kurallariyla ayni', () {
    expect(validatePriceTiers(const []), isNull);
    expect(
        validatePriceTiers(const [
          (minQty: 100, rate: 10),
          (minQty: 200, rate: 100),
        ]),
        isNull);
    expect(validatePriceTiers(const [(minQty: null, rate: 10)])?.issue,
        PriceTierIssue.badQty);
    expect(validatePriceTiers(const [(minQty: 0, rate: 10)])?.issue,
        PriceTierIssue.badQty);
    expect(validatePriceTiers(const [(minQty: 10, rate: 0)])?.issue,
        PriceTierIssue.badRate);
    expect(validatePriceTiers(const [(minQty: 10, rate: 100.5)])?.issue,
        PriceTierIssue.badRate);
    final dup = validatePriceTiers(const [
      (minQty: 10, rate: 5),
      (minQty: 10, rate: 6),
    ]);
    expect(dup?.issue, PriceTierIssue.duplicateQty);
    expect(dup?.index, 1);
    final many = [
      for (var i = 1; i <= 11; i++) (minQty: i.toDouble(), rate: 1.0)
    ];
    expect(validatePriceTiers(many)?.issue, PriceTierIssue.tooMany);
  });
}
