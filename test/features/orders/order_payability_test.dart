import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/logic/order_payability.dart';

void main() {
  test('yalniz onayli ve teslim edilmis siparis odeme bekler', () {
    expect(orderOwesPayment('confirmed'), isTrue);
    expect(orderOwesPayment('delivered'), isTrue);
    expect(orderOwesPayment('draft'), isFalse);
    expect(orderOwesPayment('cancelled'), isFalse);
  });

  test('borc dogurmayan sipariste odeme notu', () {
    expect(orderNoPaymentNote('draft'), 'Onaylanınca');
    expect(orderNoPaymentNote('cancelled'), 'İptal edildi');
    expect(orderNoPaymentNote('confirmed'), isNull);
    expect(orderNoPaymentNote('delivered'), isNull);
  });

  test('iade alinabilir: onayli siparis ve teslim edilip geri alinmamis kalem',
      () {
    Map<String, dynamic> o(String st, List<Map<String, dynamic>> items,
            {String dir = 'sale'}) =>
        {'status': st, 'direction': dir, 'items': items};
    expect(
        orderCanReturn(o('confirmed', [
          {'delivered_quantity': 2, 'returned_quantity': 1}
        ])),
        isTrue);
    expect(
        orderCanReturn(o('delivered', [
          {'delivered_quantity': 2, 'returned_quantity': 2}
        ])),
        isFalse);
    expect(
        orderCanReturn(o('confirmed', [
          {'delivered_quantity': 0}
        ])),
        isFalse);
    expect(
        orderCanReturn(o('draft', [
          {'delivered_quantity': 2}
        ])),
        isFalse);
    expect(
        orderCanReturn(o('cancelled', [
          {'delivered_quantity': 2}
        ])),
        isFalse);
    // Alis siparisi de (tedarikciye) iade edilebilir.
    expect(
        orderCanReturn(o(
            'confirmed',
            [
              {'delivered_quantity': 2}
            ],
            dir: 'purchase')),
        isTrue);
  });

  test('iade kaydi olan siparis', () {
    expect(orderHasReturns({'returned_amount': 10}), isTrue);
    expect(
        orderHasReturns({
          'items': [
            {'returned_quantity': 1}
          ]
        }),
        isTrue);
    expect(
        orderHasReturns({
          'returned_amount': 0,
          'items': [
            {'returned_quantity': 0}
          ]
        }),
        isFalse);
  });
}
