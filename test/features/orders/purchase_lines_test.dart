import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/documents/documents_module.dart'
    show GeneralDiffKind, generalDiffKind;
import 'package:hanio_app/features/orders/logic/purchase_lines.dart';

double _rate(String c) => const {'TRY': 1.0, 'USD': 40.0, 'EUR': 50.0}[c] ?? 0;

void main() {
  group('purchaseUnitCost', () {
    test('kartin alis maliyeti kullanilir, satis fiyati asla', () {
      final p = {'price': 100, 'currency': 'TRY', 'cost': 60};
      expect(purchaseUnitCost(p, rateToTry: _rate, formRate: 1), 60);
    });
    test('doviz maliyeti form para birimine cevrilir', () {
      final p = {'price': 999, 'cost': 3, 'cost_currency': 'USD'};
      expect(purchaseUnitCost(p, rateToTry: _rate, formRate: 1), 120);
      expect(purchaseUnitCost(p, rateToTry: _rate, formRate: 50), 2.4);
      expect(purchaseUnitCost(p, rateToTry: _rate, formRate: 40), 3);
    });
    test('maliyet yoksa 0 (satis fiyatina dusmez)', () {
      expect(
          purchaseUnitCost({'price': 100}, rateToTry: _rate, formRate: 1), 0);
      expect(
          purchaseUnitCost({'price': 100, 'cost': 0},
              rateToTry: _rate, formRate: 1),
          0);
    });
    test('kur bilinmiyorsa ham maliyet', () {
      final p = {'cost': 7, 'cost_currency': 'GBP'};
      expect(purchaseUnitCost(p, rateToTry: _rate, formRate: 1), 7);
    });
  });

  test('convertAmount kur yoksa tutari korur', () {
    expect(convertAmount(120, 1, 40), 3);
    expect(convertAmount(3, 40, 1), 120);
    expect(convertAmount(5, 0, 40), 5);
    expect(convertAmount(0, 1, 40), 0);
  });

  group('purchaseLinesFromOrder', () {
    test('kayittaki birim fiyat, KDV ve eski iskonto aynen alinir', () {
      final r = purchaseLinesFromOrder({
        'items': [
          {
            'product_id': 'p2',
            'name_snapshot': 'Derz',
            'quantity': 4,
            'unit_price': 250,
            'discount': 50,
            'discount_qty': 2,
            'tax_rate': 20,
            'sort_order': 1
          },
          {
            'product_id': 'p1',
            'name_snapshot': 'Karo',
            'quantity': 10,
            'unit_price': 62.5,
            'discount': 0,
            'discount_qty': 3,
            'tax_rate': 10,
            'sort_order': 0
          },
          {'name_snapshot': 'Nakliye', 'quantity': 1, 'unit_price': 5},
        ],
      });
      expect(r.skipped, 1);
      expect(r.lines.map((e) => e.productId), ['p1', 'p2']);
      final a = r.lines[0], b = r.lines[1];
      expect(a.unitPrice, 62.5);
      expect(a.taxRate, 10);
      expect(a.discount, 0);
      expect(a.discountQty, isNull); // iskonto yoksa adet anlamsiz
      expect(b.discount, 50);
      expect(b.discountQty, 2);
    });
    test('paket bilesenleri tekli kalem olur, paylari korunur', () {
      final r = purchaseLinesFromOrder({
        'items': [
          {
            'product_id': 'p1',
            'quantity': 2,
            'unit_price': 100,
            'discount': 20,
            'tax_rate': 20,
            'group_id': 'g1'
          },
        ],
        'groups': [
          {'id': 'g1', 'quantity': 1}
        ],
      });
      expect(r.lines.single.discount, 20);
      expect(
          purchaseLineBase(
              quantity: r.lines.single.quantity,
              unitPrice: r.lines.single.unitPrice,
              discount: r.lines.single.discount),
          180);
    });
  });

  test('purchaseItemBody eski iskontoyu ve adedini tasir', () {
    final b = purchaseItemBody(
        productId: 'p',
        name: 'X',
        quantity: 4,
        unitPrice: 250,
        taxRate: 20,
        discount: 50,
        discountQty: 2);
    expect(b, {
      'product_id': 'p',
      'name_snapshot': 'X',
      'quantity': 4.0,
      'unit_price': 250.0,
      'discount': 50.0,
      'discount_qty': 2.0,
      'tax_rate': 20.0,
    });
    final plain = purchaseItemBody(
        productId: 'p', name: 'X', quantity: 1, unitPrice: 60, taxRate: 20);
    expect(plain['discount'], 0);
    expect(plain.containsKey('discount_qty'), isFalse);
  });

  test('purchaseInvoiceTotalOf KDV haric eski kaydi KDV dahil toplama cevirir',
      () {
    expect(purchaseInvoiceTotalOf({'custom_total': null}), isNull);
    expect(
        purchaseInvoiceTotalOf(
            {'custom_total': 2000, 'custom_total_includes_vat': true}),
        2000);
    expect(
        purchaseInvoiceTotalOf({
          'custom_total': 1500,
          'custom_total_includes_vat': false,
          'grand_total': 1760
        }),
        1760);
  });

  test('generalDiffKind', () {
    expect(generalDiffKind(10), GeneralDiffKind.discount);
    expect(generalDiffKind(-10), GeneralDiffKind.surcharge);
    expect(generalDiffKind(0.00001), GeneralDiffKind.none);
  });
}
