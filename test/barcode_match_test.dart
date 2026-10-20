import 'package:flutter_test/flutter_test.dart';

import 'package:hanio_app/core/utils/barcode.dart';

void main() {
  group('normalizeBarcode', () {
    test('bosluk, tire ve kontrol karakterlerini atar', () {
      expect(normalizeBarcode(' 869 0000-000000\n'), '8690000000000');
      expect(normalizeBarcode('\u001d8690000000000'), '8690000000000');
    });

    test('bastaki sifirlari atar, harfleri buyutur', () {
      expect(normalizeBarcode('012345678905'), '12345678905');
      expect(normalizeBarcode('00012345678905'), '12345678905');
      expect(normalizeBarcode('abc-123'), 'ABC123');
      expect(normalizeBarcode('0000'), '');
    });
  });

  group('sameBarcode', () {
    test('bicim farkina ragmen esler', () {
      expect(sameBarcode('869 0000 000000', '8690000000000'), isTrue);
      expect(sameBarcode('0012345678905', '012345678905'), isTrue);
    });

    test('farkli kod, bos kod ya da barkodsuz urun eslesmez', () {
      expect(sameBarcode('8690000000001', '8690000000000'), isFalse);
      expect(sameBarcode(null, '8690000000000'), isFalse);
      expect(sameBarcode('', ''), isFalse);
      expect(sameBarcode(null, ''), isFalse);
    });
  });
}
