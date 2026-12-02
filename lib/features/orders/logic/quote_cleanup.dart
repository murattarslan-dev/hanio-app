// Teklif temizligi kurallari (saf, testli). Musteri 3-4 tekliften birini
// secince digerleri toplu iptal edilir; iptal edilmis, hic onaylanmamis teklif
// silinebilir. Kesin denetim API'de (order/quote_cleanup_logic.go): app yalniz
// dugmeyi gosterip gostermeyecegine karar verir.

bool _isSale(Map<String, dynamic> o) => (o['direction'] ?? '') == 'sale';
String _status(Map<String, dynamic> o) => (o['status'] ?? '').toString();

/// Bu sipariste "diger acik teklifler" onerisi anlamli mi (satis, iptal degil).
bool offersQuoteCleanup(Map<String, dynamic> current) =>
    _isSale(current) && _status(current) != 'cancelled';

/// Ayni musterinin, [currentId] disindaki acik (taslak) satis teklifleri.
/// Mevcut siparis iptal edilmisse ya da alis ise bos (oneri anlamsiz).
List<Map<String, dynamic>> otherOpenQuotes(
    Map<String, dynamic> current, List<Map<String, dynamic>> orders) {
  if (!offersQuoteCleanup(current)) return const [];
  final id = '${current['id']}';
  final cust = '${current['customer_id']}';
  return [
    for (final o in orders)
      if ('${o['id']}' != id &&
          '${o['customer_id']}' == cust &&
          _isSale(o) &&
          _status(o) == 'draft')
        o,
  ];
}

/// Silme dugmesi: iptal edilmis satis teklifi, imzali talep ya da teslimat izi
/// yoksa. Iade/cari/yetki gibi kalan kurallari API denetler.
bool quoteDeletable(Map<String, dynamic> o) {
  if (!_isSale(o) || _status(o) != 'cancelled') return false;
  final items = (o['items'] as List?) ?? const [];
  final delivered =
      items.any((it) => (((it as Map)['delivered_quantity'] as num?) ?? 0) > 0);
  final returned = ((o['returned_amount'] as num?) ?? 0) > 0;
  return !delivered && !returned;
}

/// Listeden toplu silmeye aday iptal edilmis teklifler.
List<Map<String, dynamic>> deletableQuotes(List<Map<String, dynamic>> orders) =>
    [
      for (final o in orders)
        if (quoteDeletable(o)) o
    ];
