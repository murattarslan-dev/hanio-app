import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/logic/quote_cleanup.dart';

Map<String, dynamic> _o(String id,
        {String cust = 'c1',
        String dir = 'sale',
        String status = 'draft',
        List<Map<String, dynamic>> items = const []}) =>
    {
      'id': id,
      'customer_id': cust,
      'direction': dir,
      'status': status,
      'items': items,
    };

void main() {
  test('otherOpenQuotes ayni musterinin diger taslak satis tekliflerini verir',
      () {
    final current = _o('a', status: 'confirmed');
    final all = [
      current,
      _o('b'),
      _o('c'),
      _o('d', status: 'cancelled'),
      _o('e', cust: 'c2'),
      _o('f', dir: 'purchase'),
    ];
    expect(otherOpenQuotes(current, all).map((o) => o['id']), ['b', 'c']);
  });

  test('iptal edilmis ya da alis siparisinde oneri yok', () {
    final all = [_o('b')];
    expect(otherOpenQuotes(_o('a', status: 'cancelled'), all), isEmpty);
    expect(otherOpenQuotes(_o('a', dir: 'purchase'), all), isEmpty);
  });

  test('quoteDeletable yalniz izsiz iptal edilmis satis teklifi', () {
    expect(quoteDeletable(_o('a', status: 'cancelled')), isTrue);
    expect(quoteDeletable(_o('a')), isFalse);
    expect(
        quoteDeletable(_o('a', status: 'cancelled', dir: 'purchase')), isFalse);
    expect(
        quoteDeletable(_o('a', status: 'cancelled', items: [
          {'delivered_quantity': 1}
        ])),
        isFalse);
    expect(
        deletableQuotes([_o('a', status: 'cancelled'), _o('b')])
            .map((o) => o['id']),
        ['a']);
  });
}
