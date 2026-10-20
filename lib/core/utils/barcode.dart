final _symbologyId = RegExp(r'^\][A-Za-z][0-9]');
final _nonAlnum = RegExp('[^0-9A-Za-z]');
final _gs1Gtin = RegExp(r'^01([0-9]{14})');

/// GS1 DataMatrix / GS1-128 kodundaki GTIN (AI 01), or.
/// `(01)08806169127099(11)250116(10)24C1559A` -> `08806169127099`.
/// GS1 degilse null.
String? gs1Gtin(String raw) {
  final s = raw.replaceFirst(_symbologyId, '').replaceAll(_nonAlnum, '');
  return _gs1Gtin.firstMatch(s)?.group(1);
}

/// Okutulan koddan urun barkodu: GS1 ise GTIN, degilse kodun kendisi.
String productBarcodeOf(String raw) => gs1Gtin(raw) ?? raw.trim();

/// Barkod karsilastirma anahtari (API'deki NormalizeBarcode ile ayni kural):
/// sembol on eki (]d2) ve harf/rakam disi karakterler (bosluk, tire, GS)
/// atilir, buyuk harfe cevrilir, GS1 kodunda yalniz GTIN alinir (parti/SKT
/// eslesmeyi etkilemez), bastaki sifirlar atilir (UPC-A / EAN-13 / GTIN-14).
String normalizeBarcode(String s) =>
    productBarcodeOf(s).replaceAll(_nonAlnum, '').toUpperCase().replaceFirst(RegExp('^0+'), '');

/// Urunun barkodu okutulan kodla ayni mi (bos kod hicbir seyle eslesmez).
bool sameBarcode(Object? productBarcode, String code) {
  final c = normalizeBarcode(code);
  return c.isNotEmpty && normalizeBarcode('${productBarcode ?? ''}') == c;
}
