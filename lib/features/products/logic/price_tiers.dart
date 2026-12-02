// Kademeli fiyat: urune miktar esiklerine gore birim fiyat tanimlanir
// (ornek: 100+ adet 90, 200+ adet 80; urunun para biriminde, KDV haric).
// Satir miktari bir esige ulasinca o esigin birim fiyati liste fiyatinin
// yerine gecer ve urunun kampanya iskontosu (discount_rate) UYGULANMAZ
// (cifte indirim yok); hicbir esige ulasilmazsa liste fiyati + kampanya.
// API'deki kural ile birebir aynidir: hanio-api product/tier_logic.go.

/// Bir kademe: [minQty] ve uzeri adette birim fiyat [unitPrice] (urunun para
/// biriminde, KDV haric).
class PriceTier {
  const PriceTier(this.minQty, this.unitPrice);
  final double minQty;
  final double unitPrice;

  Map<String, dynamic> toJson() => {'min_qty': minQty, 'unit_price': unitPrice};

  @override
  bool operator ==(Object other) =>
      other is PriceTier &&
      other.minQty == minQty &&
      other.unitPrice == unitPrice;

  @override
  int get hashCode => Object.hash(minQty, unitPrice);

  @override
  String toString() => 'PriceTier($minQty, $unitPrice)';
}

/// Urun basina en fazla kademe (API ile ayni).
const maxPriceTiers = 10;

/// Urun JSON'undaki `price_tiers` degerini okur; bozuk/eksik satirlari atlar.
/// Sonuc min_qty artan siralidir.
List<PriceTier> parsePriceTiers(Object? raw) {
  if (raw is! List) return const [];
  final out = <PriceTier>[];
  for (final e in raw) {
    if (e is! Map) continue;
    final q = _num(e['min_qty']);
    final p = _num(e['unit_price']);
    if (q == null || p == null || q <= 0 || p <= 0) continue;
    out.add(PriceTier(q, p));
  }
  out.sort((a, b) => a.minQty.compareTo(b.minQty));
  return out;
}

/// Satirda gecerli kademe: ulasilan en yuksek esik (yoksa null).
PriceTier? activeTier(List<PriceTier> tiers, double qty) {
  PriceTier? hit;
  for (final t in tiers) {
    if (qty >= t.minQty && (hit == null || t.minQty > hit.minQty)) hit = t;
  }
  return hit;
}

/// [qty]'den sonraki (henuz ulasilmamis) en kucuk esik; yoksa null.
PriceTier? nextTier(List<PriceTier> tiers, double qty) {
  PriceTier? next;
  for (final t in tiers) {
    if (t.minQty > qty && (next == null || t.minQty < next.minQty)) next = t;
  }
  return next;
}

/// Zarar etmeden satilabilecek en dusuk birim fiyat: urun kartindaki maliyet
/// (KDV haric) satis para birimine cevrilip kurusa YUKARI yuvarlanir.
/// [rates]: 1 birim doviz = ? TRY (TRY icin gerekmez). Maliyet yoksa ya da
/// farkli para biriminde kur bulunamazsa null.
double? breakEvenUnitPrice({
  required double cost,
  required String costCurrency,
  required String priceCurrency,
  Map<String, double> rates = const {},
}) {
  if (cost <= 0) return null;
  double? toTry(String cur) {
    final c = cur.trim().toUpperCase();
    if (c.isEmpty || c == 'TRY') return 1;
    final r = rates[c];
    return (r == null || r <= 0) ? null : r;
  }

  final from = toTry(costCurrency);
  final to = toTry(priceCurrency);
  if (from == null || to == null) return null;
  final v = cost * from / to;
  // Kayan nokta artigi (52.5000000001) bir kurus yukari itmesin.
  return (v * 100 - 1e-6).ceilToDouble() / 100;
}

/// Formdaki kademe satirlarinin dogrulama hatasi turu.
enum PriceTierIssue { tooMany, badQty, badPrice, duplicateQty }

/// Form satirlarini (adet, fiyat; null = bos/gecersiz sayi) API kuraliyla
/// denetler: en fazla 10 kademe, adet > 0 ve tekil, fiyat > 0.
/// Ilk hatanin satir indeksi ve turu doner; hata yoksa null.
({int index, PriceTierIssue issue})? validatePriceTiers(
    List<({double? minQty, double? price})> rows) {
  if (rows.length > maxPriceTiers) {
    return (index: maxPriceTiers, issue: PriceTierIssue.tooMany);
  }
  final seen = <double>{};
  for (var i = 0; i < rows.length; i++) {
    final q = rows[i].minQty;
    final p = rows[i].price;
    if (q == null || q <= 0) return (index: i, issue: PriceTierIssue.badQty);
    if (p == null || p <= 0) return (index: i, issue: PriceTierIssue.badPrice);
    if (!seen.add(q)) return (index: i, issue: PriceTierIssue.duplicateQty);
  }
  return null;
}

double? _num(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}
