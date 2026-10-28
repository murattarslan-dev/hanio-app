/// Partner detayindaki "12 Ay Ciro" kurali (saf; test: partner_revenue_test.dart).
///
/// Ciroya yalniz GECERLI SATISLAR girer: yon `sale`, durum `confirmed` ya da
/// `delivered`. Taslak teklif (henuz satis degil), iptal edilen siparis ve
/// alis siparisleri sayilmaz. API'deki `validSale` (dashboard ciro) ile aynidir.
library;

bool countsTowardRevenue(Map<String, dynamic> order) {
  final direction = (order['direction'] ?? 'sale').toString();
  final status = (order['status'] ?? '').toString();
  return direction == 'sale' &&
      (status == 'confirmed' || status == 'delivered');
}

/// Verilen siparislerden [since] sonrasindaki gecerli satislarin TRY toplami.
/// [toTry]: siparis tutarini TRY'ye ceviren fonksiyon (fx_rate_to_try ile).
double revenueSince(
  List<Map<String, dynamic>> orders,
  DateTime since,
  double Function(Map<String, dynamic> order) toTry,
) {
  var total = 0.0;
  for (final o in orders) {
    if (!countsTowardRevenue(o)) continue;
    final d = DateTime.tryParse((o['order_date'] ?? '').toString());
    if (d == null || !d.isAfter(since)) continue;
    total += toTry(o);
  }
  return total;
}
