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
          'category_info': {'avg_price': 1000, 'currency': 'TRY', 'unit': 'adet', 'tax_rate': 10, 'product_count': 3},
        },
        {
          'product_id': 'p1',
          'quantity': 2,
          'product': {'id': 'p1', 'name': 'Implant', 'price': 3000, 'currency': 'TRY'},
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
