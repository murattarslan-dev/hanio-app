import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/returns/logic/return_math.dart';

void main() {
  test('lineGross KDV ekler ve 2 haneye yuvarlar', () {
    expect(lineGross(95, 3, 20), 342);
    expect(lineGross(33.333, 1, 0), 33.33);
  });

  test('returnTotals: net = verilen - alinan', () {
    final t = returnTotals(const [
      ReturnLineValue(out: false, total: 120),
      ReturnLineValue(out: false, total: 30),
      ReturnLineValue(out: true, total: 200),
    ]);
    expect(t.returned, 150);
    expect(t.given, 200);
    expect(t.net, 50);
    expect(returnTotals(const [ReturnLineValue(out: false, total: 99.99)]).net,
        -99.99);
  });

  test('iade once acik borctan duser, nakit kalanla sinirli', () {
    expect(orderCreditPreview(-300, 200), 200);
    expect(maxSettle(-300, 200), 100);
    expect(orderCreditPreview(-300, 1000), 300);
    expect(maxSettle(-300, 300), 0);
    // Musteri oderse (degisim farki) borctan dusulmez, fark tahsil edilir.
    expect(orderCreditPreview(150, 500), 0);
    expect(maxSettle(150, 0), 150);
    expect(orderCreditPreview(-50, -10), 0);
  });

  test('qtyError iade edilebilir miktari asinca hata verir', () {
    expect(qtyError(2, 5), isNull);
    expect(qtyError(5, 5), isNull);
    expect(qtyError(6, 5), 'En fazla 5 iade edilebilir');
    expect(qtyError(1, 0.5), 'En fazla 0.5 iade edilebilir');
    expect(qtyError(-1, 5), isNotNull);
  });

  test('serialsFromText seri ve lot alanlarini ayristirir', () {
    expect(serialsFromText('SN1, SN2\nSN3', 'serial', 3), [
      {'serial_no': 'SN1'},
      {'serial_no': 'SN2'},
      {'serial_no': 'SN3'},
    ]);
    expect(serialsFromText('L24', 'lot', 4), [
      {'lot_no': 'L24', 'quantity': 4.0},
    ]);
    expect(serialsFromText('  ', 'serial', 1), isEmpty);
    expect(serialsFromText('X', 'none', 1), isEmpty);
  });

  test('convertPrice kur ile cevirir, kur yoksa null', () {
    const rates = {'USD': 40.0, 'EUR': 50.0};
    expect(convertPrice(10, 'USD', 'TRY', rates), 400);
    expect(convertPrice(10, 'USD', 'EUR', rates), 8);
    expect(convertPrice(10, 'TRY', 'TRY', rates), 10);
    expect(convertPrice(10, 'GBP', 'TRY', rates), isNull);
  });
}
