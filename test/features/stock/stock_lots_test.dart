import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/utils/barcode.dart';
import 'package:hanio_app/features/stock/logic/count_math.dart';
import 'package:hanio_app/features/stock/logic/receipt_lines.dart';
import 'package:hanio_app/features/stock/logic/stock_lots.dart';

void main() {
  final today = DateTime(2026, 10, 30);

  test('SKT gun hesabi ve etiketleri', () {
    expect(daysLeft(DateTime(2026, 11, 9), today), 10);
    expect(daysLeft(DateTime(2026, 10, 28, 23), today), -2);
    expect(isExpired(DateTime(2026, 10, 30), today), isFalse);
    expect(isExpired(DateTime(2026, 10, 29), today), isTrue);
    expect(isExpired(null, today), isFalse);
    expect(expiryLevel(-1), ExpiryLevel.expired);
    expect(expiryLevel(30), ExpiryLevel.critical);
    expect(expiryLevel(90), ExpiryLevel.soon);
    expect(expiryLevel(91), ExpiryLevel.ok);
    expect(expiryLabel(-3), 'SKT 3 gün geçti');
    expect(expiryLabel(0), 'SKT bugün');
    expect(expiryLabel(12), '12 gün kaldı');
    expect(dayLabel(DateTime(2027, 1, 5)), '05.01.2027');
    expect(parseDay('2027-01-05T00:00:00Z'), DateTime(2027, 1, 5));
  });

  test('FEFO: SKT en yakin once, gecmis atlanir, SKTsiz sonda', () {
    final lots = [
      const LotBalance(lotNo: 'NIL', quantity: 10),
      LotBalance(lotNo: 'B', quantity: 5, expiry: DateTime(2027, 3, 1)),
      LotBalance(lotNo: 'A', quantity: 3, expiry: DateTime(2026, 12, 1)),
      LotBalance(lotNo: 'X', quantity: 4, expiry: DateTime(2026, 10, 1)),
    ];
    expect(sortFefo(lots).map((l) => l.lotNo), ['X', 'A', 'B', 'NIL']);
    final s = suggestFefo(lots, 7, today: today);
    expect(s.map((e) => (e.lotNo, e.quantity)), [('A', 3.0), ('B', 4.0)]);
    final all = suggestFefo(lots, 2, today: today, skipExpired: false);
    expect(all.single.lotNo, 'X');
    // Yetmeyen miktar onerilmez.
    expect(
        suggestFefo(lots, 100, today: today)
            .fold<double>(0, (a, e) => a + e.quantity),
        18);
  });

  test('giris belgesi: GS1 okutma satirlari doldurur', () {
    final lines = <ReceiptLine>[];
    final serum = {'id': 'p1', 'name': 'Serum', 'tracking': 'lot'};
    final implant = {'id': 'p2', 'name': 'Implant', 'tracking': 'serial'};
    final eldiven = {'id': 'p3', 'name': 'Eldiven', 'tracking': 'none'};
    final g1 = parseGs1('(01)08806169127099(17)270131(10)24C1559A');
    expect(applyReceiptScan(lines, serum, g1), contains('lot 24C1559A'));
    applyReceiptScan(lines, serum, g1);
    applyReceiptScan(
        lines, serum, parseGs1('(01)08806169127099(17)270630(10)LOT2'));
    expect(lines.single.quantity, 3);
    expect(lines.single.lots.map((l) => (l.lotNo, l.quantity)),
        [('24C1559A', 2.0), ('LOT2', 1.0)]);
    expect(lines.single.lots.first.expiry, DateTime(2027, 1, 31));

    final s1 = parseGs1('(01)08806169127099(21)SN-1(10)L9');
    applyReceiptScan(lines, implant, s1);
    expect(
        applyReceiptScan(lines, implant, s1), startsWith('Seri no zaten ekli'));
    applyReceiptScan(lines, implant, parseGs1('(01)08806169127099(21)SN-2'));
    final imp = lines[1];
    expect(imp.quantity, 2);
    expect(imp.lots.map((l) => l.serialNo), ['SN-1', 'SN-2']);
    expect(imp.lots.first.lotNo, 'L9');

    applyReceiptScan(lines, eldiven, null);
    applyReceiptScan(lines, eldiven, null);
    expect(lines[2].quantity, 2);
    expect(lines[2].toJson().containsKey('lots'), isFalse);
    expect(lines[0].toJson()['lots'], [
      {'lot_no': '24C1559A', 'quantity': 2.0, 'expiry_date': '2027-01-31'},
      {'lot_no': 'LOT2', 'quantity': 1.0, 'expiry_date': '2027-06-30'},
    ]);
  });

  test('giris belgesi satir dogrulamasi', () {
    final l = ReceiptLine(product: {
      'id': 'p',
      'name': 'Serum',
      'tracking': 'lot',
      'requires_expiry': true
    }, quantity: 5);
    expect(validateReceiptLine(l), isNull); // lot isteg bagli
    l.lots.add(ReceiptLot(lotNo: 'A', quantity: 3));
    expect(validateReceiptLine(l), contains('SKT zorunlu'));
    l.lots.first.expiry = DateTime(2027);
    expect(validateReceiptLine(l), isNull);
    l.lots.add(ReceiptLot(lotNo: 'B', quantity: 3, expiry: DateTime(2027)));
    expect(validateReceiptLine(l), contains('aşıyor'));
    final s = ReceiptLine(
        product: {'id': 'q', 'name': 'Implant', 'tracking': 'serial'},
        quantity: 1.5);
    expect(validateReceiptLine(s), contains('tam sayı'));
    s.quantity = 2;
    s.lots.addAll([ReceiptLot(serialNo: 'S'), ReceiptLot(serialNo: 'S')]);
    expect(validateReceiptLine(s), contains('tekrar'));
    expect(validateReceiptLine(ReceiptLine(product: {'id': 'z'}, quantity: 0)),
        contains('miktar'));
  });

  test('sayim farki ve ozeti', () {
    final lines = [
      {
        'expected': 10,
        'counted': 8,
        'product_name': 'Eldiven',
        'product_sku': 'STK-00001'
      },
      {'expected': 4, 'counted': 4, 'product_name': 'Serum', 'lot_no': 'A'},
      {'expected': 2, 'product_name': 'Maske'},
      {'expected': 0, 'counted': 3, 'product_name': 'Serum', 'lot_no': 'C'},
    ];
    expect(countDiff(lines[0]), -2);
    expect(countDiff(lines[2]), isNull);
    final s = countSummary(lines);
    expect((s.lines, s.counted, s.diffs, s.net), (4, 3, 2, 1.0));
    expect(countLineMatches(lines[1], 'a'), isTrue);
    expect(countLineMatches(lines[0], 'stk-0'), isTrue);
    expect(countLineMatches(lines[2], 'xyz'), isFalse);
  });
}
