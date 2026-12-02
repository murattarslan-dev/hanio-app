import '../../../core/utils/format.dart';

/// Teklif hakki paketi (API `GET /credits/packages`; product_id = Play urun
/// kimligi). [storePrice] Play'in yerel fiyat metni (varsa o gosterilir).
class CreditPackage {
  const CreditPackage({
    required this.productId,
    required this.credits,
    required this.price,
    required this.currency,
    this.highlight = false,
    this.storePrice,
  });

  final String productId;
  final int credits;
  final double price;
  final String currency;
  final bool highlight;
  final String? storePrice;

  factory CreditPackage.fromJson(Map<String, dynamic> j) => CreditPackage(
        productId: '${j['product_id'] ?? ''}',
        credits: (j['credits'] as num?)?.toInt() ?? 0,
        price: (j['price'] as num?)?.toDouble() ?? 0,
        currency: '${j['currency'] ?? 'TRY'}',
        highlight: j['highlight'] == true,
      );

  CreditPackage withStorePrice(String? p) => CreditPackage(
        productId: productId,
        credits: credits,
        price: price,
        currency: currency,
        highlight: highlight,
        storePrice: p,
      );

  /// Gosterilecek fiyat: Play'in metni, yoksa katalog fiyati ("499,99 TRY").
  String get priceText => storePrice ?? money(price, currency: currency);

  /// Hak basina fiyat (katalogdan; "2,50 TRY").
  String get unitPriceText =>
      credits <= 0 ? '' : money(price / credits, currency: currency);

  /// En kucuk pakete gore indirim yuzdesi (0 = yok).
  int savingPercent(CreditPackage base) {
    if (base.credits <= 0 || credits <= 0 || base.price <= 0) return 0;
    final unit = price / credits;
    final baseUnit = base.price / base.credits;
    final pct = ((1 - unit / baseUnit) * 100).round();
    return pct > 0 ? pct : 0;
  }
}

/// API katalogu: paketler + satin alma acik mi + web'de Play linki.
class CreditCatalog {
  const CreditCatalog({
    required this.packages,
    required this.billingEnabled,
    required this.canPurchase,
    required this.storeUrl,
  });

  final List<CreditPackage> packages;
  final bool billingEnabled;
  final bool canPurchase; // yalniz owner
  final String storeUrl;

  factory CreditCatalog.fromJson(Map<String, dynamic> j) => CreditCatalog(
        packages: ((j['packages'] as List?) ?? const [])
            .map((e) => CreditPackage.fromJson(Map<String, dynamic>.from(e)))
            .where((p) => p.productId.isNotEmpty && p.credits > 0)
            .toList(),
        billingEnabled: j['billing_enabled'] == true,
        canPurchase: j['can_purchase'] == true,
        storeUrl: '${j['store_url'] ?? ''}',
      );

  /// Play fiyatlarini isler (urun kimligi -> yerel fiyat metni).
  CreditCatalog withStorePrices(Map<String, String> prices) => CreditCatalog(
        packages: [
          for (final p in packages) p.withStorePrice(prices[p.productId])
        ],
        billingEnabled: billingEnabled,
        canPurchase: canPurchase,
        storeUrl: storeUrl,
      );

  CreditPackage? get smallest {
    if (packages.isEmpty) return null;
    return packages.reduce((a, b) => a.credits <= b.credits ? a : b);
  }
}

/// Sayfanin satin alma durumu (hangi bilgi/eylem gosterilir).
enum CreditBuyMode {
  /// Android + owner + API ve Play hazir: paketler satin alinabilir.
  buy,

  /// Web: satin alma Android uygulamasinda; Play Store linki.
  web,

  /// Owner degil: sirket sahibine sor.
  notOwner,

  /// API ya da Play kapali / hazir degil.
  unavailable,
}

CreditBuyMode creditBuyMode({
  required CreditCatalog catalog,
  required bool isWeb,
  required bool isAndroid,
  required bool storeReady,
}) {
  if (!catalog.canPurchase) return CreditBuyMode.notOwner;
  if (isWeb) return CreditBuyMode.web;
  if (!isAndroid || !catalog.billingEnabled || !storeReady) {
    return CreditBuyMode.unavailable;
  }
  return CreditBuyMode.buy;
}

/// `POST /credits/play/verify` yaniti.
class CreditVerifyResult {
  const CreditVerifyResult(
      {required this.status, this.credits = 0, this.balance = 0});

  final String status; // granted | pending | voided
  final int credits;
  final int balance;

  bool get granted => status == 'granted';
  bool get pending => status == 'pending';

  factory CreditVerifyResult.fromJson(Map<String, dynamic> j) =>
      CreditVerifyResult(
        status: '${j['status'] ?? ''}',
        credits: (j['credits'] as num?)?.toInt() ?? 0,
        balance: (j['balance'] as num?)?.toInt() ?? 0,
      );
}

/// Satin alma tamamlanip Play'e "bitti" denebilir mi: hak yazildiysa ya da
/// kalici olarak reddedildiyse (tekrar denemek bir sey degistirmez).
/// Bekleyen odeme ve gecici hatalarda (baglanti, 5xx) tamamlanmaz; Play
/// satin almayi tekrar teslim eder, API idempotent oldugu icin hak cift yazilmaz.
bool shouldCompletePurchase({CreditVerifyResult? result, int? errorStatus}) {
  if (result != null) return !result.pending;
  final s = errorStatus ?? 0;
  return s == 400 || s == 409;
}
