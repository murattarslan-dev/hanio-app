import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/bundles/bundles_module.dart';
import 'package:hanio_app/features/entitlements/entitlements_module.dart';

void main() {
  group('SerialEntryController', () {
    test('takipsiz urunde dogrulama ve govde bos', () {
      final c = SerialEntryController()..reset('none', 3);
      expect(c.active, isFalse);
      expect(c.validate(3), isNull);
      expect(c.toJson(), isEmpty);
    });

    test('seri: adet kadar tekil numara', () {
      final c = SerialEntryController()..reset('serial', 2);
      expect(c.validate(2), isNotNull); // bos
      c.serialsC.text = 'IMP-1\nIMP-1';
      expect(c.validate(2), contains('iki kez'));
      c.serialsC.text = ' IMP-1 , IMP-2 ';
      expect(c.validate(2), isNull);
      expect(c.toJson(), [
        {'serial_no': 'IMP-1'},
        {'serial_no': 'IMP-2'},
      ]);
      expect(c.validate(1.5), contains('tam sayı'));
    });

    test('seri: alista (zorunlu degil) bos kabul', () {
      final c = SerialEntryController()..reset('serial', 4);
      expect(c.validate(4, required: false), isNull);
    });

    const box = '010880616912709911250116173001151024C1559A';

    test('lot: DataMatrix okutulunca parti no ve SKT dolar', () {
      final c = SerialEntryController()
        ..reset('lot', 3, barcode: '8806169127099');
      expect(c.applyScan(box, 3), 'Lot eklendi: 24C1559A');
      expect(c.lots.single.lot, '24C1559A');
      expect(c.lots.single.qty, '3');
      expect(c.lots.single.expiry, DateTime(2030, 1, 15));
      expect(c.validate(3), isNull);
      expect(c.toJson(), [
        {'lot_no': '24C1559A', 'quantity': 3, 'expiry_date': '2030-01-15'},
      ]);
      // ayni parti tekrar eklenmez
      expect(c.applyScan(box, 3), 'Lot zaten ekli: 24C1559A');
      expect(c.lots, hasLength(1));
    });

    test('lot: ikinci parti yeni satira kalan miktarla eklenir', () {
      final c = SerialEntryController()..reset('lot', 5);
      c.applyScan(box, 5);
      c.applyScan('(01)08806169127099(17)310101(10)25A0001', 5);
      expect(c.lots.map((l) => l.lot), ['24C1559A', '25A0001']);
      expect(c.lots[1].qty, ''); // ilk satir tum miktari tutuyor
    });

    test('lot: baska urunun kutusu reddedilir', () {
      final c = SerialEntryController()
        ..reset('lot', 1, barcode: '8690000000000');
      expect(c.applyScan(box, 1), contains('bu ürüne ait değil'));
      expect(c.lots.single.lot, '');
    });

    test('lot: GS1 olmayan kod oldugu gibi parti no olur', () {
      final c = SerialEntryController()..reset('lot', 1);
      expect(c.applyScan(' L-77 ', 1), 'Lot eklendi: L-77');
      expect(c.lots.single.lot, 'L-77');
    });

    test('seri: DataMatrix (21) seri no alinir, partisiz kodda uyari', () {
      final c = SerialEntryController()..reset('serial', 2);
      expect(c.applyScan('(01)08806169127099(21)SN-1', 2),
          'Seri no eklendi: SN-1');
      expect(c.applyScan('(01)08806169127099(21)SN-1', 2),
          'Seri no zaten ekli: SN-1');
      expect(c.applyScan(box, 2), 'Kodda seri numarası yok');
      expect(c.applyScan('SN-2', 2), 'Seri no eklendi: SN-2');
      expect(c.serials, ['SN-1', 'SN-2']);
    });

    test('lot: varsayilan satir teslim miktariyla gelir, lot no zorunlu', () {
      final c = SerialEntryController()..reset('lot', 10);
      expect(c.validate(10), 'Lot no zorunlu');
      expect(c.lotTotal, 10);
    });
  });

  test('bundleLinesOf kategori bilesenini ortalama fiyatla okur', () {
    final lines = bundleLinesOf({
      'items': [
        {
          'category': 'Abutment',
          'quantity': 50,
          'category_info': {
            'avg_price': 1000,
            'currency': 'TRY',
            'unit': 'adet',
            'tax_rate': 10,
            'product_count': 3
          },
        },
        {
          'product_id': 'p1',
          'quantity': 2,
          'product': {
            'id': 'p1',
            'name': 'Implant',
            'price': 3000,
            'currency': 'TRY'
          },
        },
      ],
    });
    expect(lines, hasLength(2));
    expect(lines[0].category, 'Abutment');
    expect(lines[0].listPrice, 1000);
    expect(lines[0].quantity, 50);
    expect(lines[1].category, isNull);
    expect(categoryOf(lines[0].product), 'Abutment');
  });
}
