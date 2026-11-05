import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/stock/logic/count_math.dart';
import 'package:hanio_app/features/stock/logic/receipt_lines.dart';
import 'package:hanio_app/features/stock/logic/stock_lots.dart';

void main() {
  test('hareket etiketi: Turkce tur adi, sayimdan gelen duzeltme Sayim', () {
    expect(stockMoveLabel({'type': 'in'}), 'Giriş');
    expect(stockMoveLabel({'type': 'out'}), 'Çıkış');
    expect(stockMoveLabel({'type': 'adjustment'}), 'Düzeltme');
    expect(
        stockMoveLabel({'type': 'adjustment', 'ref_type': 'count'}), 'Sayım');
    expect(stockMoveLabel({'type': 'x'}), 'x');
  });

  test('sayim: farki olup nedeni secilmemis satirlar', () {
    final lines = [
      {'id': 'a', 'expected': 5, 'counted': 4},
      {'id': 'b', 'expected': 5, 'counted': 3, 'reason': 'fire'},
      {'id': 'c', 'expected': 5, 'counted': 5},
      {'id': 'd', 'expected': 5},
      {'id': 'e', 'expected': 1, 'counted': 2, 'reason': ''},
    ];
    expect(
        [for (final l in countLinesMissingReason(lines)) l['id']], ['a', 'e']);
  });

  test('sayim okutma: barkod ve GS1 partisiyle satir bulunur', () {
    final lines = [
      {'id': 'l1', 'barcode': '8806169127099', 'lot_no': 'L1', 'counted': 2},
      {'id': 'l2', 'barcode': '8806169127099', 'lot_no': 'L2'},
      {'id': 'x', 'barcode': '111', 'lot_no': null},
    ];
    // Partisiz kod: urunun tum satirlari (kullaniciya sorulur).
    expect(countScanTargets(lines, '8806169127099').length, 2);
    // GS1 parti: yalniz o partinin satiri.
    final t = countScanTargets(lines, '(01)08806169127099(10)L2');
    expect([for (final l in t) l['id']], ['l2']);
    // Sayimda olmayan parti / urun.
    expect(countScanTargets(lines, '(01)08806169127099(10)L9'), isEmpty);
    expect(countScanTargets(lines, '999'), isEmpty);
    expect(countScanIncrement(lines[0]), 3);
    expect(countScanIncrement(lines[1]), 1);
  });

  test('giris okutma: ayni seri ikinci kez hata sayilir', () {
    expect(isReceiptScanError('${receiptScanDuplicate}SN-1'), isTrue);
    expect(isReceiptScanError('Vida +1'), isFalse);
  });
}
