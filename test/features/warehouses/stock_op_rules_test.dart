import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/warehouses/logic/stock_op_rules.dart';

void main() {
  final stocks = [
    {'product_id': 'p1', 'quantity': 10, 'reserved': 4},
    {'product_id': 'p2', 'quantity': 3, 'reserved': 0, 'available': 2},
  ];

  test('bakiye: rezerve dusulur, API available verirse o kullanilir', () {
    final b = stockBalanceOf(stocks, 'p1');
    expect(b.quantity, 10);
    expect(b.available, 6);
    expect(stockBalanceOf(stocks, 'p2').available, 2);
    expect(stockBalanceOf(stocks, 'yok').quantity, 0);
  });

  test('uyari: depodaki ya da kullanilabilir miktari asinca', () {
    final b = stockBalanceOf(stocks, 'p1');
    expect(stockOpWarning(b, 5), isNull);
    expect(stockOpWarning(b, 0), isNull);
    expect(stockOpWarning(b, 7), contains('Rezerve'));
    expect(stockOpWarning(b, 11), contains('aşıyor'));
  });
}
