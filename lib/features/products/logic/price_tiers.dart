// Kademeli iskonto: urune miktar esiklerine gore iskonto yuzdesi tanimlanir
// (ornek: 100+ adet %10, 200+ adet %20). Satir miktari bir esige ulasinca o
// esigin orani urunun kampanya iskontosunun (discount_rate) YERINE gecer;
// hicbir esige ulasilmazsa kampanya gecerlidir (cifte indirim yok).
// API'deki kural ile birebir aynidir: hanio-api product/tier_logic.go.

/// Bir kademe: [minQty] ve uzeri adette [discountRate] % iskonto.
class PriceTier {
  const PriceTier(this.minQty, this.discountRate);
  final double minQty;
  final double discountRate;

  Map<String, dynamic> toJson() =>
      {'min_qty': minQty, 'discount_rate': discountRate};

  @override
  bool operator ==(Object other) =>
      other is PriceTier &&
      other.minQty == minQty &&
      other.discountRate == discountRate;

  @override
  int get hashCode => Object.hash(minQty, discountRate);

  @override
  String toString() => 'PriceTier($minQty, $discountRate)';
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
    final r = _num(e['discount_rate']);
    if (q == null || r == null || q <= 0 || r <= 0) continue;
    out.add(PriceTier(q, r));
  }
  out.sort((a, b) => a.minQty.compareTo(b.minQty));
  return out;
}

/// [qty] adetlik satirda uygulanacak iskonto yuzdesi: ulasilan en yuksek
/// esigin orani; esik yoksa [campaign].
double effectiveDiscount(double campaign, List<PriceTier> tiers, double qty) {
  var rate = campaign;
  var best = -1.0;
  for (final t in tiers) {
    if (qty >= t.minQty && t.minQty > best) {
      best = t.minQty;
      rate = t.discountRate;
    }
  }
  return rate;
}

/// Satirda gecerli kademe (yoksa null).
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

/// Formdaki kademe satirlarinin dogrulama hatasi turu (null = gecerli).
enum PriceTierIssue { tooMany, badQty, badRate, duplicateQty }

/// Form satirlarini (adet, oran; null = bos/gecersiz sayi) API kuraliyla
/// denetler: en fazla 10 kademe, adet > 0 ve tekil, 0 < oran <= 100.
/// Ilk hatanin satir indeksi ve turu doner; hata yoksa null.
({int index, PriceTierIssue issue})? validatePriceTiers(
    List<({double? minQty, double? rate})> rows) {
  if (rows.length > maxPriceTiers) {
    return (index: maxPriceTiers, issue: PriceTierIssue.tooMany);
  }
  final seen = <double>{};
  for (var i = 0; i < rows.length; i++) {
    final q = rows[i].minQty;
    final r = rows[i].rate;
    if (q == null || q <= 0) return (index: i, issue: PriceTierIssue.badQty);
    if (r == null || r <= 0 || r > 100) {
      return (index: i, issue: PriceTierIssue.badRate);
    }
    if (!seen.add(q)) return (index: i, issue: PriceTierIssue.duplicateQty);
  }
  return null;
}

double? _num(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}
