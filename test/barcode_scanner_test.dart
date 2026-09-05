import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:hanio_app/core/widgets/barcode_scanner.dart';

void main() {
  group('firstValidBarcode', () {
    test('bos listede null doner', () {
      expect(firstValidBarcode(const []), isNull);
    });

    test('rawValue null/bos olanlari atlar, ilk gecerli degeri doner', () {
      const barcodes = [
        Barcode(rawValue: null),
        Barcode(rawValue: ''),
        Barcode(rawValue: '8690000000000'),
        Barcode(rawValue: '1111111111111'),
      ];
      expect(firstValidBarcode(barcodes), '8690000000000');
    });

    test('hicbir barkod gecerli degilse null doner', () {
      const barcodes = [Barcode(rawValue: null), Barcode(rawValue: '')];
      expect(firstValidBarcode(barcodes), isNull);
    });
  });
}
