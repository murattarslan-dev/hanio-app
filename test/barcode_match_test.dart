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

  group('GS1 DataMatrix', () {
    const hri = '(01)08806169127099(11)250116(17)300115(10)24C1559A';
    const raw = '0108806169127099112501161730011510\u001d24C1559A';

    test('GTIN cikarilir (insan okunur, ham ve on ekli yazim)', () {
      expect(gs1Gtin(hri), '08806169127099');
      expect(gs1Gtin(raw), '08806169127099');
      expect(gs1Gtin(']d2$raw'), '08806169127099');
      expect(gs1Gtin('8690000000000'), isNull);
    });

    test('urun barkodu GTIN olur, eslesmede parti/SKT yok sayilir', () {
      expect(productBarcodeOf(raw), '08806169127099');
      expect(productBarcodeOf(' 8690000000000 '), '8690000000000');
      expect(sameBarcode('8806169127099', raw), isTrue);
      expect(sameBarcode('08806169127099', hri), isTrue);
      expect(sameBarcode(hri, '0108806169127099112601011730011510XX'), isTrue);
      expect(sameBarcode('8806169127098', raw), isFalse);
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
