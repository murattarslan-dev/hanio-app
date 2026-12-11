/// Alis siparisi formunun saf kurallari ("Fatura toplamini gir, gerisi otomatik").
///
/// Alista teklif yok: kalem = urun + miktar + birim fiyat (KDV haric; varsayilan
/// urun kartinin ALIS maliyeti `products.cost` / `cost_currency`, form para birimine
/// cevrilmis) + KDV %. Satis fiyati (`price`), kampanya iskontosu, kademe fiyati,
/// paket ve opsiyon alista KULLANILMAZ. Kayitli alis duzenlenirken kalemin
/// kayittaki `unit_price`'i aynen gosterilir; eski kayitlarda satir iskontosu
/// (`discount`, mutlak) varsa korunur ve oldugu gibi geri gonderilir.
library;

import '../../../core/utils/format.dart';

/// 4 haneye yuvarlar (API numeric(18,4)).
double _r4(double v) => (v * 10000).roundToDouble() / 10000;

/// [amount] tutarini [fromRate] (1 birim kaynak = ? TRY) para biriminden
/// [toRate] para birimine cevirir. Kurlardan biri bilinmiyorsa (<= 0) tutar
/// degismez.
double convertAmount(double amount, double fromRate, double toRate) {
  if (amount == 0 || fromRate <= 0 || toRate <= 0) return amount;
  return _r4(amount * fromRate / toRate);
}

/// Urun kartindaki alis maliyeti, form para biriminde (KDV haric, 4 hane).
/// [rateToTry]: para birimi kodu -> 1 birim = ? TRY (TRY icin 1, bilinmiyorsa 0);
/// [formRate]: form para biriminin TRY kuru. Maliyet yoksa 0 (kullanici yazar);
/// kur yoksa ham tutar. Satis fiyati ASLA kullanilmaz.
double purchaseUnitCost(
  Map<String, dynamic> product, {
  required double Function(String currency) rateToTry,
  required double formRate,
}) {
  final cost = parseNum(product['cost']) ?? 0;
  if (cost <= 0) return 0;
  final cur = (product['cost_currency'] ?? 'TRY').toString();
  return convertAmount(_r4(cost), rateToTry(cur), formRate);
}

/// Kayitli alis kaleminin formdaki karsiligi.
class PurchaseLineSeed {
  const PurchaseLineSeed({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.taxRate,
    this.discount = 0,
    this.discountQty,
  });

  final String productId;
  final String name;
  final double quantity;

  /// Kayittaki birim fiyat (KDV haric, siparis para biriminde).
  final double unitPrice;
  final double taxRate;

  /// Eski kayittaki satir iskontosu (mutlak, KDV haric; paket kaleminde paket
  /// indirimi payi). 0 = yok. Formda salt okunur gosterilir, aynen gider.
  final double discount;
  final double? discountQty;
}

/// Kayitli alis siparisinin kalemleri: her urunlu kalem (paket bileseni dahil)
/// kendi satiri olur, birim fiyat / iskonto / KDV kayittan aynen alinir (urun
/// kartinin bugunku fiyati ya da maliyeti kullanilmaz). Urunsuz (serbest)
/// kalemler formda duzenlenemez: [skipped] sayisinda doner.
({List<PurchaseLineSeed> lines, int skipped}) purchaseLinesFromOrder(
    Map<String, dynamic> order) {
  final out = <PurchaseLineSeed>[];
  var skipped = 0;
  final raw = [
    for (final e in (order['items'] as List?) ?? const [])
      if (e is Map) Map<String, dynamic>.from(e),
  ];
  // Detay/PDF ile ayni sira: sort_order (esitse gelis sirasi).
  final indexed = raw.asMap().entries.toList()
    ..sort((a, b) {
      final c = (parseNum(a.value['sort_order']) ?? 0)
          .compareTo(parseNum(b.value['sort_order']) ?? 0);
      return c != 0 ? c : a.key.compareTo(b.key);
    });
  for (final e in indexed) {
    final it = e.value;
    final pid = (it['product_id'] ?? '').toString();
    if (pid.isEmpty) {
      skipped++;
      continue;
    }
    final q = parseNum(it['quantity']) ?? 0;
    final disc = parseNum(it['discount']) ?? 0;
    final dq = parseNum(it['discount_qty']);
    out.add(PurchaseLineSeed(
      productId: pid,
      name: (it['name_snapshot'] ?? '').toString(),
      quantity: q,
      unitPrice: parseNum(it['unit_price']) ?? 0,
      taxRate: parseNum(it['tax_rate']) ?? 0,
      discount: disc.abs() < 0.00005 ? 0 : disc,
      discountQty: disc.abs() < 0.00005 || dq == null || dq >= q ? null : dq,
    ));
  }
  return (lines: out, skipped: skipped);
}

/// Alis kaleminin KDV haric matrahi (genel iskonto / fatura farki oncesi).
double purchaseLineBase(
        {required double quantity,
        required double unitPrice,
        double discount = 0}) =>
    quantity * unitPrice - discount;

/// Alis kaleminin API govdesi. Eski satir iskontosu varsa aynen gider.
Map<String, dynamic> purchaseItemBody({
  required String productId,
  required String name,
  required double quantity,
  required double unitPrice,
  required double taxRate,
  double discount = 0,
  double? discountQty,
}) =>
    {
      'product_id': productId,
      'name_snapshot': name,
      'quantity': quantity,
      'unit_price': unitPrice,
      'discount': discount,
      if (discount != 0 && discountQty != null && discountQty < quantity)
        'discount_qty': discountQty,
      'tax_rate': taxRate,
    };

/// Alista "Fatura genel toplami" her zaman KDV dahildir. Kayitli alista ozel
/// toplam KDV haric yazilmissa (0.1.22 formu) ayni tutari veren KDV dahil
/// karsiligi kayittaki genel toplamdir.
double? purchaseInvoiceTotalOf(Map<String, dynamic> order) {
  final ct = parseNum(order['custom_total']);
  if (ct == null) return null;
  if (order['custom_total_includes_vat'] == false) {
    return parseNum(order['grand_total']) ?? ct;
  }
  return ct;
}
