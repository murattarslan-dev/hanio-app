/// Barkod karsilastirma anahtari (API'deki NormalizeBarcode ile ayni kural):
/// yalniz harf/rakam, buyuk harf, bastaki sifirlar atilir. Boylece elle
/// girilen bosluk/tire, okuyucunun ekledigi kontrol karakterleri ve ayni
/// urunun UPC-A / EAN-13 / GTIN-14 yazimlari (bastaki 0) eslesir.
String normalizeBarcode(String s) =>
    s.replaceAll(RegExp('[^0-9A-Za-z]'), '').toUpperCase().replaceFirst(RegExp('^0+'), '');

/// Urunun barkodu okutulan kodla ayni mi (bos kod hicbir seyle eslesmez).
bool sameBarcode(Object? productBarcode, String code) {
  final c = normalizeBarcode(code);
  return c.isNotEmpty && normalizeBarcode('${productBarcode ?? ''}') == c;
}
