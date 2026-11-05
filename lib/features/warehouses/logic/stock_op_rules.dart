import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// Depodaki bir urunun bakiyesi (GET /warehouses/:id/stocks satirindan).
typedef StockBalance = ({double quantity, double reserved, double available});

/// [stocks] icinden urunun bakiyesi; satir yoksa sifir bakiye.
StockBalance stockBalanceOf(
    List<Map<String, dynamic>> stocks, String productId) {
  for (final s in stocks) {
    if ('${s['product_id']}' != productId) continue;
    final q = parseNum(s['quantity']) ?? 0;
    final r = parseNum(s['reserved']) ?? 0;
    return (
      quantity: q,
      reserved: r,
      available: parseNum(s['available']) ?? q - r
    );
  }
  return (quantity: 0, reserved: 0, available: 0);
}

/// Cikis/transfer miktari kullanilabilir stogu asiyorsa uyari metni (API
/// eksi stoga izin verebilir; yalniz bilgi). Asmiyorsa null.
String? stockOpWarning(StockBalance b, double quantity) {
  if (quantity <= 0) return null;
  if (quantity > b.quantity + 0.00005) {
    return l10nCurrent.warehousesOpOverQty(qty(b.quantity));
  }
  if (quantity > b.available + 0.00005) {
    return l10nCurrent.warehousesOpTouchesReserved(qty(b.available));
  }
  return null;
}
