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
    const raw = '010880616912709911250116173001151024C1559A';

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

  group('parseGs1', () {
    const raw = '010880616912709911250116173001151024C1559A';

    test('fotograftaki kutu: GTIN, uretim, SKT ve parti', () {
      for (final code in [
        raw,
        ']d2$raw',
        '(01)08806169127099(11)250116(17)300115(10)24C1559A'
      ]) {
        final g = parseGs1(code)!;
        expect(g.gtin, '08806169127099', reason: code);
        expect(g.production, DateTime(2025, 1, 16), reason: code);
        expect(g.expiry, DateTime(2030, 1, 15), reason: code);
        expect(g.lot, '24C1559A', reason: code);
        expect(g.serial, isNull, reason: code);
      }
    });

    test('parti ortada, seri sonda (GS ayracli)', () {
      final g = parseGs1('010880616912709910LOT-7\u001d17280200' '21SN0042')!;
      expect(g.lot, 'LOT-7');
      expect(g.expiry, DateTime(2028, 2, 29)); // GG=00 -> ayin son gunu
      expect(g.serial, 'SN0042');
    });

    test('GS1 olmayan kod null', () {
      expect(parseGs1('8690000000000'), isNull);
      expect(parseGs1('IMP-12345'), isNull);
      expect(parseGs1(''), isNull);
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

  group('trackingOf', () {
    test('GS1 seri no varsa seri, yalniz parti no varsa lot takibi', () {
      expect(trackingOf('(01)08806169127099(17)300115(21)SN0042'), 'serial');
      expect(trackingOf('(01)08806169127099(10)L1(21)SN0042'), 'serial');
      expect(trackingOf('010880616912709911250116173001151024C1559A'), 'lot');
      expect(trackingOf('\u001d0108806169127099\u001d10L77\u001d'), 'lot');
    });

    test('bilgi yoksa null: duz barkod ya da yalniz GTIN', () {
      expect(trackingOf('8690000000000'), isNull);
      expect(trackingOf('(01)08806169127099(17)300115'), isNull);
      expect(trackingOf(''), isNull);
    });
  });
}
