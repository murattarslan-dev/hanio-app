import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/payments/logic/cash_totals.dart';

void main() {
  test('farkli para birimleri toplanmaz, TRY once gelir', () {
    final r = cashTotalsByCurrency([
      {'currency': 'USD', 'balance': 100, 'is_liquid': true},
      {'currency': 'TRY', 'balance': '1500.5', 'is_liquid': true},
      {'currency': 'TRY', 'balance': 400, 'is_liquid': false},
      {'currency': 'EUR', 'balance': 50, 'is_liquid': false},
      {'currency': 'usd', 'balance': 20, 'is_liquid': false},
    ]);
    expect(r.map((e) => e.currency), ['TRY', 'EUR', 'USD']);
    expect(r[0].total, 1900.5);
    expect(r[0].liquid, 1500.5);
    expect(r[0].term, 400);
    expect(r[0].count, 2);
    expect(r[2].total, 120);
    expect(r[2].liquid, 100);
    expect(r[2].term, 20);
  });

  test('birimi bos kasa TRY sayilir; bos liste bos doner', () {
    final r = cashTotalsByCurrency([
      {'balance': 10, 'is_liquid': true},
      {'currency': '', 'balance': 5},
    ]);
    expect(r.single.currency, 'TRY');
    expect(r.single.total, 15);
    expect(r.single.term, 5);
    expect(cashTotalsByCurrency(const []), isEmpty);
  });
}
