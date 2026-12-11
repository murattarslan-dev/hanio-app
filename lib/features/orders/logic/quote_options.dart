// Opsiyonlu teklif kurallari (saf). API order/option_logic.go ile ayni kural:
// 2-4 opsiyon, etiket bossa harf (A-D), en fazla bir "onerilen"; siparisin
// gercek satirlari ve tutari taslakta TRY karsiligi en dusuk opsiyondur.
import '../../../core/utils/format.dart' show parseNum;

/// Bir teklifteki en fazla opsiyon sayisi.
const maxQuoteOptions = 4;

/// Opsiyon adi en fazla bu kadar karakter.
const maxOptionLabelLength = 40;

/// Etiketi bos opsiyonun varsayilan adi (A, B, C, D).
String optionLetter(int i) =>
    i >= 0 && i < 26 ? String.fromCharCode(65 + i) : '';

/// Gorunen ad: kirpilmis etiket, bossa harf.
String optionDisplayLabel(String? label, int i) {
  final s = (label ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
  return s.isEmpty ? optionLetter(i) : s;
}

/// TRY karsiligi en dusuk opsiyonun sirasi (esitlikte ilk); bossa -1.
int lowestOptionIndex(List<double> totalsTry) {
  var best = -1;
  for (var i = 0; i < totalsTry.length; i++) {
    if (best < 0 || totalsTry[i] < totalsTry[best] - 0.00005) best = i;
  }
  return best;
}

/// Siparis yanitindaki opsiyonlar (sirayla). Opsiyonsuz teklifte bos.
List<Map<String, dynamic>> orderOptions(Map<String, dynamic>? order) {
  final raw = order?['options'];
  if (raw is! List) return const [];
  final out = [
    for (final o in raw)
      if (o is Map) Map<String, dynamic>.from(o),
  ];
  out.sort((a, b) => (parseNum(a['sort_order']) ?? 0)
      .compareTo(parseNum(b['sort_order']) ?? 0));
  return out;
}

/// Teklif opsiyonlu mu (2+ opsiyon)?
bool hasQuoteOptions(Map<String, dynamic>? order) =>
    orderOptions(order).length > 1;

/// Opsiyonu siparis biciminde verir: ortak alanlar siparisten, para birimi,
/// toplamlar ve kalem/paket/taksit opsiyonun `lines` gorunumunden. Siparis
/// ekranlarinin ayristiricilari (orderLineBlocks vb.) aynen kullanilir.
Map<String, dynamic> optionAsOrder(
    Map<String, dynamic> order, Map<String, dynamic> option) {
  final lines = option['lines'] is Map
      ? Map<String, dynamic>.from(option['lines'] as Map)
      : const <String, dynamic>{};
  return {
    ...order,
    'currency': option['currency'] ?? order['currency'],
    'fx_rate_to_try': option['fx_rate_to_try'],
    'subtotal': option['subtotal'],
    'tax_total': option['tax_total'],
    'grand_total': option['grand_total'],
    // Opsiyonun kendi ozel toplami / genel iskontosu (yoksa siparisinki
    // degil: opsiyonsuz gorunum).
    'discount_total': option['discount_total'] ?? 0,
    'custom_total': option['custom_total'],
    'custom_total_includes_vat': option['custom_total_includes_vat'],
    'items': lines['items'] ?? const [],
    'groups': lines['groups'] ?? const [],
    'installments': lines['installments'] ?? const [],
  };
}

/// Opsiyonun TRY karsiligi (kur yoksa kendi tutari).
double optionTotalTry(Map<String, dynamic> option) {
  final g = parseNum(option['grand_total']) ?? 0;
  final fx = parseNum(option['fx_rate_to_try']) ?? 0;
  return fx > 0 ? g * fx : g;
}

/// Onayli teklifte musterinin secmedigi opsiyonlar.
List<Map<String, dynamic>> declinedOptions(Map<String, dynamic>? order) => [
      for (final o in orderOptions(order))
        if ((o['status'] ?? '') == 'declined') o,
    ];

/// Musterinin sectigi opsiyon (onayli teklif), yoksa null.
Map<String, dynamic>? selectedOption(Map<String, dynamic>? order) {
  final id = (order?['selected_option_id'] ?? '').toString();
  if (id.isEmpty) return null;
  for (final o in orderOptions(order)) {
    if ('${o['id']}' == id) return o;
  }
  return null;
}

/// Kalem sayisi (opsiyon karti ozeti).
int optionItemCount(Map<String, dynamic> option) {
  final lines = option['lines'];
  if (lines is! Map) return 0;
  final items = lines['items'];
  return items is List ? items.length : 0;
}

/// Taksit sayisi (opsiyon karti ozeti: 1 = tek cekim).
int optionInstallmentCount(Map<String, dynamic> option) {
  final lines = option['lines'];
  if (lines is! Map) return 0;
  final insts = lines['installments'];
  return insts is List ? insts.length : 0;
}
