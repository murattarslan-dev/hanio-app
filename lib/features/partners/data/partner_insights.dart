/// Partner detayindaki ciro / odeme / urun / siparis kartlarinin veri modelleri.
///
/// Kaynaklar ([PartnerRepository.insights] icinde):
///   - Son Siparisler, Siparis Adedi, 12 Ay Ciro
///       -> GET /orders?customer_id=...   (created_at DESC)
///   - Bize Odemeler (7 aylik cubuk + son odemeler)
///       -> GET /payments?customer_id=... (received_at DESC, direction=in)
///   - En Cok Aldigi Urunler
///       -> GET /customers/:id/top-products (iptal disi satis kalemleri, miktar DESC)
///   - Ort. Tahsilat
///       -> GET /customers/:id/stats (avg_collection_days)
library;

class PartnerInsights {
  const PartnerInsights({
    required this.revenue12m,
    required this.orderCount,
    this.avgCollectionDays,
    this.avgCollectionError,
    required this.payments,
    required this.topProducts,
    this.topProductsError,
    required this.recentOrders,
  });

  /// KPI: son 12 ayin cirosu (siparislerden).
  final double revenue12m;

  /// KPI: toplam siparis adedi.
  final int orderCount;

  /// KPI: ortalama tahsilat suresi (gun). Tahsilat verisi yoksa null.
  final int? avgCollectionDays;

  /// Ort. tahsilat yuklenemediyse hata metni ("—" kayit yok gibi gorunmesin).
  final String? avgCollectionError;

  final PartnerPayments payments;

  /// En cok alinan urunler (GET /customers/:id/top-products).
  final List<PartnerTopProduct> topProducts;

  /// En cok alinan urunler yuklenemediyse hata metni (kart "Tekrar dene" gosterir).
  final String? topProductsError;
  final List<PartnerRecentOrder> recentOrders;

  static const empty = PartnerInsights(
    revenue12m: 0,
    orderCount: 0,
    payments: PartnerPayments.empty,
    topProducts: [],
    recentOrders: [],
  );
}

/// "Bize Odemeler" karti: toplam + degisim + aylik cubuklar + son hareketler.
class PartnerPayments {
  const PartnerPayments({
    required this.total,
    required this.deltaPercent,
    required this.months,
    required this.recent,
  });

  final double total;

  /// Onceki doneme gore yuzde degisim (+8 => "+%8").
  final double deltaPercent;
  final List<PartnerMonthBar> months;
  final List<PartnerPaymentEntry> recent;

  static const empty =
      PartnerPayments(total: 0, deltaPercent: 0, months: [], recent: []);
}

/// Cubuk grafik verisi. [tone] cubugun rengini secer.
enum BarTone { soft, mid, strong }

class PartnerMonthBar {
  const PartnerMonthBar(
      {required this.label, required this.value, this.tone = BarTone.soft});

  final String label; // Oca, Sub, ...
  final double value;
  final BarTone tone;
}

class PartnerPaymentEntry {
  const PartnerPaymentEntry({required this.date, required this.amount});
  final DateTime date;
  final double amount;
}

class PartnerTopProduct {
  const PartnerTopProduct({required this.name, required this.quantity});
  final String name;
  final double quantity;
}

/// Prototipteki "Son Siparisler" satiri. [tone] durum cipinin rengini secer.
enum OrderTone { teal, amber, danger, neutral }

class PartnerRecentOrder {
  const PartnerRecentOrder({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.status,
    required this.tone,
  });

  final String id;
  final String title;
  final String subtitle;
  final double amount;
  final String status;
  final OrderTone tone;
}

/// Liste ekranindaki filtre ciplerinin sayaclari (Tumu / Musteri / Tedarikci / Borclu).
class PartnerFilterCounts {
  const PartnerFilterCounts(
      {this.all = 0, this.customer = 0, this.supplier = 0, this.debtor = 0});

  final int all;
  final int customer;
  final int supplier;
  final int debtor;

  int of(String filter) => switch (filter) {
        'customer' => customer,
        'supplier' => supplier,
        'debtor' => debtor,
        _ => all,
      };

  /// `GET /customers/stats` yaniti: `{all, customer, supplier, overdue}`.
  /// "Borclu" cipi API'deki `overdue` sayacidir. Eksik alan 0 sayilir.
  factory PartnerFilterCounts.fromJson(Map<String, dynamic> json) {
    int n(String key) => (json[key] as num?)?.toInt() ?? 0;
    return PartnerFilterCounts(
      all: n('all'),
      customer: n('customer'),
      supplier: n('supplier'),
      debtor: n('overdue'),
    );
  }

  static const empty = PartnerFilterCounts();
}
