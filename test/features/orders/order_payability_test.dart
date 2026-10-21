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
}
