/// Teklif hakki hareketi (GET /credits/history satiri) icin gorunum yardimcilari.
/// Saf fonksiyonlar; test/features/settings/credit_entry_test.dart.
library;

/// Hareket turunun kullaniciya gorunen adi.
String creditKindLabel(String? kind) => switch (kind) {
      'welcome' => 'Hoş geldin hakkı',
      'purchase' => 'Paket alımı',
      'manual' => 'Hak düzeltmesi',
      'usage' => 'Teklif',
      'refund' => 'İptal iadesi',
      _ => 'Hareket',
    };

/// Teklife bagli hareketler: kullanim (-1) ve iptal iadesi (+1); ikisi de
/// order_id tasir ve satirda teklif kodu / partner adi gosterilir.
bool creditLinksOrder(Map<String, dynamic> m) =>
    m['kind'] == 'usage' || m['kind'] == 'refund';

/// Satir basligi: teklife bagli hareketlerde teklif kodu ya da partner adi,
/// digerlerinde tur adi.
String creditEntryTitle(Map<String, dynamic> m) {
  if (!creditLinksOrder(m)) return creditKindLabel(m['kind'] as String?);
  final code = (m['order_code'] ?? '').toString();
  final customer = (m['customer_name'] ?? '').toString();
  if (code.isNotEmpty && customer.isNotEmpty) return '$code · $customer';
  if (code.isNotEmpty) return 'Teklif $code';
  if (customer.isNotEmpty) return 'Teklif · $customer';
  return m['order_id'] == null ? 'Teklif (silinmiş)' : 'Teklif';
}

/// Isaretli miktar: +200 / -1.
String creditDeltaText(Object? delta) {
  final d = (delta as num?)?.toInt() ?? 0;
  return d > 0 ? '+$d' : '$d';
}

/// Teklife bagli satir ilgili teklife gidebilir mi (teklif hala duruyorsa).
String? creditOrderId(Map<String, dynamic> m) {
  if (!creditLinksOrder(m)) return null;
  final id = (m['order_id'] ?? '').toString();
  return id.isEmpty ? null : id;
}
