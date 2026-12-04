/// Google Play fiyati: sayisal tutar + para birimi kodu (`ProductDetails.rawPrice`
/// / `currencyCode`) ve Play'in yerel metni. Hesap ve gosterim tutar + koddan
/// yapilir (`money`), metin yalniz bilgi icin tutulur.
class StorePrice {
  const StorePrice(
      {required this.amount, required this.currency, this.text = ''});

  final double amount;
  final String currency;
  final String text;
}

/// Teklif hakki paketi (API `GET /credits/packages`; product_id = Play urun
/// kimligi). [storePrice] Play fiyati (varsa katalog fiyati yerine o kullanilir).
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
  final double price; // katalog (API) fiyati
  final String currency; // katalog para birimi
  final bool highlight;
  final StorePrice? storePrice;

  factory CreditPackage.fromJson(Map<String, dynamic> j) => CreditPackage(
        productId: '${j['product_id'] ?? ''}',
        credits: (j['credits'] as num?)?.toInt() ?? 0,
        price: (j['price'] as num?)?.toDouble() ?? 0,
        currency: '${j['currency'] ?? 'TRY'}',
        highlight: j['highlight'] == true,
      );

  CreditPackage withStorePrice(StorePrice? p) => CreditPackage(
        productId: productId,
        credits: credits,
        price: price,
        currency: currency,
        highlight: highlight,
        storePrice: p,
      );

  /// Kullanilan tutar: Play'in sayisal fiyati, yoksa katalog fiyati.
  double get amount => storePrice?.amount ?? price;

  /// Kullanilan para birimi: Play'in kodu, yoksa katalogunki.
  String get amountCurrency {
    final c = storePrice?.currency ?? '';
    return c.isNotEmpty ? c : currency;
  }
}

/// Kurus hassasiyeti (2 ondalik).
double roundMoney2(double v) => (v * 100).roundToDouble() / 100;

/// Kiyas tabani: en az hakli paket (esitse ilki). Fiyati yoksa (<= 0) null:
/// kiyas yapilmaz, yalniz fiyat gosterilir.
CreditPackage? comparisonBase(List<CreditPackage> packages) {
  if (packages.isEmpty) return null;
  final base = packages.reduce((a, b) => a.credits <= b.credits ? a : b);
  return base.credits > 0 && base.amount > 0 ? base : null;
}

/// Hak basina fiyat, 2 ondaliga yuvarli (499,99 / 200 -> 2,50). Hesaplanamazsa null.
double? perCreditPrice(CreditPackage p) =>
    p.credits > 0 && p.amount > 0 ? roundMoney2(p.amount / p.credits) : null;

/// Referans fiyat: tabanin hak basina fiyati x bu paketin hakki, 2 ondaliga
/// yuvarli (199,99 / 50 x 200 -> 799,96). Hak basi fiyat once yuvarlanmaz.
/// Taban yoksa, paket tabanin kendisiyse ya da para birimleri farkliysa null.
double? referencePrice(CreditPackage p, CreditPackage? base) {
  if (base == null || base.credits <= 0 || base.amount <= 0) return null;
  if (p.credits <= 0 || identical(p, base) || p.productId == base.productId) {
    return null;
  }
  if (p.amountCurrency != base.amountCurrency) return null;
  return roundMoney2(base.amount * p.credits / base.credits);
}

/// Paket kartinin fiyat bilgisi (Variant A): ustu cizili referans + gercek
/// fiyat + "50'lik paketle kiyasla · hak basi 2,50 TRY".
class CreditPriceView {
  const CreditPriceView({
    required this.price,
    required this.currency,
    this.unitPrice,
    this.reference,
    this.baseCredits,
  });

  final double price;
  final String currency;
  final double? unitPrice;

  /// Ustu cizili fiyat; yalniz fiyattan kesin buyukse dolu.
  final double? reference;

  /// Kiyas metnindeki taban hak sayisi; yalniz [reference] doluysa.
  final int? baseCredits;

  bool get showsComparison => reference != null;
}

CreditPriceView creditPriceView(CreditPackage p, CreditPackage? base) {
  final ref = referencePrice(p, base);
  final show = ref != null && ref > roundMoney2(p.amount);
  return CreditPriceView(
    price: p.amount,
    currency: p.amountCurrency,
    unitPrice: perCreditPrice(p),
    reference: show ? ref : null,
    baseCredits: show ? base!.credits : null,
  );
}

/// Sayiya gelen -lik ekinin unlu uyumu sinifi (sayinin okunusundaki son
/// kelimenin son unlusune gore). ARB'deki `select` anahtari: `front` (lik),
/// `back` (lik, kalin), `backRound` (luk), `frontRound` (luk, ince).
/// 50 -> front ("50'lik"), 10 -> backRound ("10'luk"), 100 -> frontRound.
String likSuffixHarmony(int n) {
  n = n.abs();
  if (n == 0) return 'back'; // sifir
  if (n % 1000000000 == 0) return 'back'; // milyar
  if (n % 1000000 == 0) return 'backRound'; // milyon
  if (n % 1000 == 0) return 'front'; // bin
  if (n % 100 == 0) return 'frontRound'; // yuz
  final ones = n % 10;
  if (ones != 0) {
    // bir iki uc dort bes alti yedi sekiz dokuz
    const last = [
      '', 'front', 'front', 'frontRound', 'frontRound', 'front', 'back', //
      'front', 'front', 'backRound',
    ];
    return last[ones];
  }
  // on yirmi otuz kirk elli altmis yetmis seksen doksan
  const tens = [
    '', 'backRound', 'front', 'backRound', 'back', 'front', 'back', //
    'front', 'front', 'back',
  ];
  return tens[(n % 100) ~/ 10];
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

  /// Play fiyatlarini isler (urun kimligi -> Play fiyati).
  CreditCatalog withStorePrices(Map<String, StorePrice> prices) =>
      CreditCatalog(
        packages: [
          for (final p in packages) p.withStorePrice(prices[p.productId])
        ],
        billingEnabled: billingEnabled,
        canPurchase: canPurchase,
        storeUrl: storeUrl,
      );

  /// Kiyas tabani (en az hakli, fiyati olan paket); bkz. [comparisonBase].
  CreditPackage? get smallest => comparisonBase(packages);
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
