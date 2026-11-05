/// Urun kar marji (satis fiyati uzerinden, %).
///
/// Alis ve satis fiyati farkli para birimindeyse kur olmadan karsilastirmak
/// yanlis sonuc verir: bu durumda (ve satis fiyati 0 iken) null doner, ekran
/// "—" gosterir. Fiyatlar KDV harictir (urun karti boyle saklar).
double? productMarginPercent({
  required double price,
  required String priceCurrency,
  required double cost,
  required String costCurrency,
}) {
  if (price <= 0) return null;
  final a = priceCurrency.trim().isEmpty ? 'TRY' : priceCurrency.trim();
  final b = costCurrency.trim().isEmpty ? 'TRY' : costCurrency.trim();
  if (a.toUpperCase() != b.toUpperCase()) return null;
  return (price - cost) / price * 100;
}
