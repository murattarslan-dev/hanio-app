import 'dart:math' as math;

import '../../../core/utils/format.dart';

/// Kur tablosu: 1 birim doviz = ? TRY (`/exchange-rates/latest`).
class FxTable {
  const FxTable(this.toTry) : error = null;
  const FxTable.empty()
      : toTry = const {},
        error = null;

  /// Kurlar yuklenemedi: tablo bos, [error] ekranda gosterilir (kur yok
  /// sanilmasin).
  const FxTable.failed(String this.error) : toTry = const {};

  final Map<String, double> toTry;

  /// Kur istegi basarisizsa hata metni.
  final String? error;

  double rate(String cur) {
    final c = cur.trim().toUpperCase();
    if (c.isEmpty || c == 'TRY') return 1;
    return toTry[c] ?? 0;
  }

  /// [v] tutarini [from] biriminden [to] birimine cevirir. Kur yoksa ham deger.
  double convert(double v, String from, String to) {
    final a = rate(from), b = rate(to);
    if (a <= 0 || b <= 0) return v;
    return v * a / b;
  }

  /// Iki birim arasinda kur var mi (yoksa convert ham deger dondurur).
  bool canConvert(String from, String to) => rate(from) > 0 && rate(to) > 0;
}

/// Kategori bileseni ("50 Abutment") icin urun yerine gecen harita. Fiyat
/// onizlemesi kategorinin ortalama liste fiyatiyla (API `category_info` /
/// `/products/categories`) yapilir; hangi urunun verilecegi teslimatta secilir.
/// `_category` anahtari kalemin kategori oldugunu belirtir.
Map<String, dynamic> categoryProduct(String name, [Map? info]) => {
      'id': 'category:$name',
      '_category': name,
      'name': name,
      'price': info?['avg_price'] ?? 0,
      'currency': info?['currency'] ?? 'TRY',
      'unit': info?['unit'] ?? 'adet',
      'tax_rate': info?['tax_rate'] ?? 0,
      'product_count': info?['product_count'] ?? 0,
    };

/// Haritanin kategori bileseni olup olmadigi; oyleyse kategori adi.
String? categoryOf(Map p) {
  final c = p['_category'];
  return c is String && c.isNotEmpty ? c : null;
}

/// Paket bileseni: urun Map'i (API'den gelen) ya da kategori haritasi
/// ([categoryProduct]) + paket basina miktar.
class BundleLine {
  BundleLine(this.product, this.quantity);
  final Map<String, dynamic> product;
  double quantity;

  /// Kategori bileseniyse kategori adi, urunse null.
  String? get category => categoryOf(product);

  /// Pasif urun bileseni: paket bu urun cikarilana kadar aktiflesemez.
  bool get isPassive => category == null && product['is_active'] == false;

  String get productId => '${product['id']}';
  String get name => (product['name'] ?? '').toString();
  String get unit => (product['unit'] ?? '').toString();
  String get currency => (product['currency'] ?? 'TRY').toString();

  /// Urunun liste fiyati (kendi para biriminde, KDV haric). Paket fiyati
  /// kampanyalarin yerine gectiginden urunun discount_rate'i burada uygulanmaz.
  double get listPrice => parseNum(product['price']) ?? 0;

  /// Liste fiyati [cur] birimine cevrilmis.
  double unitIn(String cur, FxTable fx) => fx.convert(listPrice, currency, cur);

  /// Bilesenin KDV orani (%); kategori bileseninde kategorinin en sik orani.
  double get taxRate => parseNum(product['tax_rate']) ?? 0;
}

/// Paketin efektif KDV orani: bilesenlerin liste tutarlariyla agirlikli
/// ortalama. Sunucu paket fiyatini kalemlere liste tutariyla orantili
/// dagittigindan, KDV dahil fiyat / (1 + bu oran) kalemlerin KDV dahil
/// toplamini girilen tutara esitler. Liste toplami 0 ise miktarla agirliklanir.
double bundleVatRate(Iterable<BundleLine> lines, String cur, FxTable fx) {
  var w = 0.0, wt = 0.0, q = 0.0, qt = 0.0;
  for (final l in lines) {
    final v = l.unitIn(cur, fx) * l.quantity;
    w += v;
    wt += v * l.taxRate;
    q += l.quantity;
    qt += l.quantity * l.taxRate;
  }
  if (w > 0) return wt / w;
  return q > 0 ? qt / q : 0;
}

/// Bilesenlerin liste toplami, paket para biriminde (paket basina).
double bundleListTotal(Iterable<BundleLine> lines, String cur, FxTable fx) =>
    lines.fold(0.0, (s, l) => s + l.unitIn(cur, fx) * l.quantity);

/// Paket fiyatinin liste toplamina gore indirim yuzdesi (negatifse zam).
double bundleSavingPct(double listTotal, double price) =>
    listTotal <= 0 ? 0 : (1 - price / listTotal) * 100;

/// API'deki `allocateBundle`in (hanio-api order/bundle_pricing.go) birebir
/// karsiligi — teklif formunda onizleme icin. Sunucu kaydederken ayni
/// hesabi kendisi yapar; buradaki sonuc yalnizca gosterim amaclidir.
///
/// [qty] ve [unitPrice] kalem basina; donus her kalem icin (unitPrice, discount).
/// sum(qty*unitPrice - discount) == target olur.
List<({double unitPrice, double discount})> allocateBundle(
  List<({double qty, double unitPrice})> lines,
  double target,
) {
  if (lines.isEmpty) return const [];
  target = _r2(target);
  final listTotal = lines.fold(0.0, (s, l) => s + l.qty * l.unitPrice);
  final qtyTotal = lines.fold(0.0, (s, l) => s + l.qty);

  final out = <({double unitPrice, double discount})>[];
  if (listTotal > 0 && target <= listTotal) {
    final ratio = target / listTotal;
    for (final l in lines) {
      out.add((
        unitPrice: l.unitPrice,
        discount: _r2(l.qty * l.unitPrice * (1 - ratio))
      ));
    }
  } else {
    for (final l in lines) {
      final w = listTotal > 0
          ? l.qty * l.unitPrice / listTotal
          : (qtyTotal > 0 ? l.qty / qtyTotal : 0.0);
      out.add((
        unitPrice: l.qty > 0 ? _r4(target * w / l.qty) : l.unitPrice,
        discount: 0
      ));
    }
  }

  // Yuvarlama farkini en buyuk kaleme yaz.
  double base(int i) => lines[i].qty * out[i].unitPrice - out[i].discount;
  var sum = 0.0;
  var big = 0;
  for (var i = 0; i < out.length; i++) {
    sum += base(i);
    if (base(i) > base(big)) big = i;
  }
  final diff = sum - target;
  if (diff.abs() >= 0.00005) {
    out[big] = (
      unitPrice: out[big].unitPrice,
      discount: _r4(out[big].discount + diff)
    );
  }
  return out;
}

double _r2(double v) => (v * 100).roundToDouble() / 100;
double _r4(double v) => (v * 10000).roundToDouble() / 10000;

/// Yuzde gosterimi: 12.345 -> "12,3". Tam sayiysa ondaliksiz.
String pctLabel(double v) {
  final r = (v * 10).roundToDouble() / 10;
  return qty(math.max(-999, math.min(999, r)));
}
