// Teklif temizligi kurallari (saf, testli). Musteri 3-4 tekliften birini
// secince digerleri toplu iptal edilir; iptal edilmis, hic onaylanmamis teklif
// silinebilir. Kesin denetim API'de (order/quote_cleanup_logic.go): app yalniz
// dugmeyi gosterip gostermeyecegine karar verir.

bool _isSale(Map<String, dynamic> o) => (o['direction'] ?? '') == 'sale';
String _status(Map<String, dynamic> o) => (o['status'] ?? '').toString();

/// Onayli siparisin imza ani (API detayda `signed_at`); yoksa null.
DateTime? _signedAt(Map<String, dynamic> o) =>
    DateTime.tryParse('${o['signed_at'] ?? ''}');

/// Bu sipariste "diger acik teklifler" onerisi anlamli mi: satis teklifi taslaksa
/// (paralel alternatifler) ya da imzayla onaylanmissa (musteri bunu secti).
/// Imza ani bilinmeyen onayli/teslim siparis (eski kayit) oneri gostermez.
bool offersQuoteCleanup(Map<String, dynamic> current) {
  if (!_isSale(current)) return false;
  final status = _status(current);
  if (status == 'draft') return true;
  return (status == 'confirmed' || status == 'delivered') &&
      _signedAt(current) != null;
}

/// Ayni musterinin, [currentId] disindaki acik (taslak) satis teklifleri.
/// Onayli sipariste yalniz imza anindan once acilmis taslaklar alternatif
/// sayilir: imzadan sonra acilan teklif yeni bir istir, iptal onerisine girmez.
List<Map<String, dynamic>> otherOpenQuotes(
    Map<String, dynamic> current, List<Map<String, dynamic>> orders) {
  if (!offersQuoteCleanup(current)) return const [];
  final id = '${current['id']}';
  final cust = '${current['customer_id']}';
  final signedAt = _status(current) == 'draft' ? null : _signedAt(current);
  bool openedBeforeSigning(Map<String, dynamic> o) {
    if (signedAt == null) return true;
    final created = DateTime.tryParse('${o['created_at'] ?? ''}');
    return created != null && !created.isAfter(signedAt);
  }

  return [
    for (final o in orders)
      if ('${o['id']}' != id &&
          '${o['customer_id']}' == cust &&
          _isSale(o) &&
          _status(o) == 'draft' &&
          openedBeforeSigning(o))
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
