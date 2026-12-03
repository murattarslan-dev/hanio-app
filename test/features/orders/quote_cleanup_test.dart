import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/logic/quote_cleanup.dart';

Map<String, dynamic> _o(String id,
        {String cust = 'c1',
        String dir = 'sale',
        String status = 'draft',
        String? created,
        String? signed,
        List<Map<String, dynamic>> items = const []}) =>
    {
      'id': id,
      'customer_id': cust,
      'direction': dir,
      'status': status,
      'items': items,
      if (created != null) 'created_at': created,
      if (signed != null) 'signed_at': signed,
    };

void main() {
  test('otherOpenQuotes ayni musterinin diger taslak satis tekliflerini verir',
      () {
    final current =
        _o('a', status: 'confirmed', signed: '2026-09-01T10:00:00Z');
    final all = [
      current,
      _o('b', created: '2026-08-28T09:00:00Z'),
      _o('c', created: '2026-09-01T10:00:00Z'),
      _o('d', status: 'cancelled'),
      _o('e', cust: 'c2'),
      _o('f', dir: 'purchase'),
    ];
    expect(otherOpenQuotes(current, all).map((o) => o['id']), ['b', 'c']);
  });

  test('onayli sipariste imzadan sonra acilan teklif oneriye girmez', () {
    final old = _o('a', status: 'delivered', signed: '2026-06-10T08:00:00Z');
    final all = [
      _o('b', created: '2026-06-09T12:00:00+03:00'), // alternatifti
      _o('today', created: '2026-12-03T09:00:00Z'), // yeni is
      _o('nodate'), // olusturma ani bilinmiyor: guvenli taraf, dahil degil
    ];
    expect(otherOpenQuotes(old, all).map((o) => o['id']), ['b']);
    // Imza ani bilinmeyen (eski) onayli sipariste oneri hic yok.
    expect(offersQuoteCleanup(_o('x', status: 'confirmed')), isFalse);
    expect(otherOpenQuotes(_o('x', status: 'confirmed'), all), isEmpty);
  });

  test('taslak teklifte tum diger taslaklar alternatiftir', () {
    final current = _o('a', created: '2026-12-01T10:00:00Z');
    final all = [
      _o('b', created: '2026-11-20T10:00:00Z'),
      _o('c', created: '2026-12-03T10:00:00Z'),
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
