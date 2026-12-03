// Alis sonrasi urun karti maliyeti guncelleme (saf, testli). Oneriyi API
// hesaplar (GET /orders/:id/cost-updates, order/cost_update_logic.go): fatura
// birim fiyati (iskonto sonrasi, KDV haric), gerekirse onay anindaki kurla
// (siparisin dondurulmus kuru + onay gunundeki kur; `rate_date`) kartin maliyet
// para birimine cevrilmis yeni maliyet, fark ve yuzde. App yalniz
// gosterir, varsayilan secimi yapar ve POST /products/costs govdesini kurar.
// Stok ortalama maliyeti (avg_cost) teslimatta API'de guncellenir; buna dokunulmaz.

double _num(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
double? _numOrNull(dynamic v) =>
    v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));

/// Kisayol bu sipariste anlamli mi: onayli ya da teslim alinmis alis siparisi
/// (API ayni kurali `costEligible` ile denetler).
bool offersCostUpdate(Map<String, dynamic> order) {
  final st = (order['status'] ?? '').toString();
  return (order['direction'] ?? '') == 'purchase' &&
      (st == 'confirmed' || st == 'delivered');
}

/// Oneri satiri (urun basina tek satir).
class CostUpdateLine {
  const CostUpdateLine({
    required this.productId,
    required this.productName,
    this.sku = '',
    this.unit = '',
    this.isActive = true,
    required this.quantity,
    required this.unitPrice,
    required this.priceCurrency,
    required this.currentCost,
    required this.currentCurrency,
    required this.newCost,
    required this.newCurrency,
    this.fxRate = 1,
    this.converted = false,
    this.rateDate = '',
    this.rateFallback = false,
    this.diff,
    this.diffPct,
    required this.changed,
  });

  factory CostUpdateLine.fromJson(Map<String, dynamic> j) => CostUpdateLine(
        productId: '${j['product_id']}',
        productName: (j['product_name'] ?? '').toString(),
        sku: (j['sku'] ?? '').toString(),
        unit: (j['unit'] ?? '').toString(),
        isActive: j['is_active'] != false,
        quantity: _num(j['quantity']),
        unitPrice: _num(j['unit_price']),
        priceCurrency: (j['price_currency'] ?? 'TRY').toString(),
        currentCost: _num(j['current_cost']),
        currentCurrency: (j['current_currency'] ?? 'TRY').toString(),
        newCost: _num(j['new_cost']),
        newCurrency: (j['new_currency'] ?? 'TRY').toString(),
        fxRate: _numOrNull(j['fx_rate']) ?? 1,
        converted: j['converted'] == true,
        rateDate: (j['rate_date'] ?? '').toString(),
        rateFallback: j['rate_fallback'] == true,
        diff: _numOrNull(j['diff']),
        diffPct: _numOrNull(j['diff_pct']),
        changed: j['changed'] == true,
      );

  final String productId;
  final String productName;
  final String sku;
  final String unit;
  final bool isActive;
  final double quantity;

  /// Faturadaki birim alis fiyati (KDV haric, iskonto sonrasi).
  final double unitPrice;
  final String priceCurrency;
  final double currentCost;
  final String currentCurrency;
  final double newCost;
  final String newCurrency;
  final double fxRate;
  final bool converted;

  /// Cevrimde kullanilan kurun tarihi (YYYY-MM-DD; onay gunu ya da oncesi).
  /// Bos: eski API ya da cevrim yok.
  final String rateDate;

  /// Onay tarihinde kur yoktu, API en guncel kuru kullandi.
  final bool rateFallback;
  final double? diff;
  final double? diffPct;

  /// API'nin varsayilan secimi: kurus farki ya da para birimi degisimi.
  final bool changed;

  /// Kur yoksa oneri fatura para biriminde kalir: uygulanirsa kartin maliyet
  /// para birimi de degisir (kullaniciya soylenir).
  bool get currencyChanges => newCurrency != currentCurrency;
}

/// Oneri yaniti: siparis bilgisi + satirlar.
class CostUpdatePlan {
  const CostUpdatePlan(
      {required this.orderId, this.code = '', required this.lines});

  factory CostUpdatePlan.fromJson(Map<String, dynamic> j) => CostUpdatePlan(
        orderId: '${j['order_id']}',
        code: (j['code'] ?? '').toString(),
        lines: [
          for (final e in (j['items'] as List?) ?? const [])
            if (e is Map) CostUpdateLine.fromJson(Map<String, dynamic>.from(e)),
        ],
      );

  final String orderId;
  final String code;
  final List<CostUpdateLine> lines;

  /// Farkli en az bir satir var mi (alis sonrasi otomatik oneri icin).
  bool get hasChanges => lines.any((l) => l.changed);
}

/// Varsayilan secim: yalniz farki olan satirlar.
Set<String> defaultCostSelection(List<CostUpdateLine> lines) => {
      for (final l in lines)
        if (l.changed) l.productId
    };

/// POST /products/costs govdesi: secilen satirlarin yeni maliyeti (liste
/// sirasiyla).
Map<String, dynamic> costUpdateBody(
        List<CostUpdateLine> lines, Set<String> selected) =>
    {
      'items': [
        for (final l in lines)
          if (selected.contains(l.productId))
            {
              'product_id': l.productId,
              'cost': l.newCost,
              'cost_currency': l.newCurrency,
            },
      ],
    };

/// Fark yonu: artis (+1), dusus (-1), degisim yok ya da karsilastirilamaz (0).
int costTrend(CostUpdateLine l) {
  final d = l.diff;
  if (d == null || l.currencyChanges) return 0;
  if (d.abs() < 0.005) return 0;
  return d > 0 ? 1 : -1;
}
