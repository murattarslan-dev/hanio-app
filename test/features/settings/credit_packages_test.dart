import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/settings/logic/credit_packages.dart';

CreditCatalog _catalog({bool billing = true, bool owner = true}) =>
    CreditCatalog.fromJson({
      'packages': [
        {
          'product_id': 'credits_50',
          'credits': 50,
          'price': 199.99,
          'currency': 'TRY'
        },
        {
          'product_id': 'credits_200',
          'credits': 200,
          'price': 499.99,
          'currency': 'TRY',
          'highlight': true
        },
        {
          'product_id': 'credits_1500',
          'credits': 1500,
          'price': 2499.99,
          'currency': 'TRY'
        },
        {'product_id': '', 'credits': 10, 'price': 1},
      ],
      'billing_enabled': billing,
      'can_purchase': owner,
      'store_url': 'https://play.google.com/store/apps/details?id=x',
    });

void main() {
  test('katalog gecersiz paketi atar, en kucuk paketi bulur', () {
    final c = _catalog();
    expect(c.packages.length, 3);
    expect(c.smallest!.productId, 'credits_50');
    expect(c.packages[1].highlight, isTrue);
  });

  test('taban: en az hakli paket; fiyatsizsa kiyas yok', () {
    final c = _catalog();
    expect(comparisonBase(c.packages)!.productId, 'credits_50');
    expect(comparisonBase(const []), isNull);
    final noPrice = CreditCatalog.fromJson({
      'packages': [
        {'product_id': 'credits_200', 'credits': 200, 'price': 499.99},
        {'product_id': 'credits_50', 'credits': 50, 'price': 0},
      ],
    });
    expect(noPrice.smallest, isNull);
    final v = creditPriceView(noPrice.packages[0], noPrice.smallest);
    expect(v.reference, isNull);
    expect(v.showsComparison, isFalse);
    expect(v.price, 499.99);
    expect(v.unitPrice, 2.5);
  });

  test('katalog fiyatiyla referans, hak basi, taban paket', () {
    final c = _catalog();
    final base = c.smallest;
    final p200 = creditPriceView(c.packages[1], base);
    expect(p200.price, 499.99);
    expect(p200.currency, 'TRY');
    expect(p200.reference, 799.96); // 199,99 / 50 x 200
    expect(p200.unitPrice, 2.5);
    expect(p200.baseCredits, 50);
    final p1500 = creditPriceView(c.packages[2], base);
    expect(p1500.reference, 5999.7); // 3,9998 x 1500
    expect(p1500.unitPrice, 1.67); // 1,66666 -> 1,67
    final p50 = creditPriceView(c.packages[0], base);
    expect(p50.reference, isNull);
    expect(p50.baseCredits, isNull);
    expect(p50.unitPrice, 4.0); // 3,9998 -> 4,00
  });

  test('Play fiyati: tutar ve para birimi Play\'den', () {
    final c = _catalog().withStorePrices({
      'credits_50': const StorePrice(amount: 4.99, currency: 'USD'),
      'credits_200': const StorePrice(amount: 12.99, currency: 'USD'),
    });
    final v = creditPriceView(c.packages[1], c.smallest);
    expect(v.currency, 'USD');
    expect(v.price, 12.99);
    expect(v.reference, 19.96);
    expect(v.unitPrice, 0.06); // 0,06495 -> 0,06
    // Play fiyati olmayan paket katalogda (TRY) kalir; farkli para birimi kiyaslanmaz.
    final mixed = creditPriceView(c.packages[2], c.smallest);
    expect(mixed.currency, 'TRY');
    expect(mixed.reference, isNull);
    expect(mixed.unitPrice, 1.67);
  });

  test('referans fiyattan buyuk degilse ustu cizili yok', () {
    final c = CreditCatalog.fromJson({
      'packages': [
        {'product_id': 'a', 'credits': 50, 'price': 100},
        {'product_id': 'b', 'credits': 100, 'price': 200}, // ayni birim
        {'product_id': 'c', 'credits': 200, 'price': 500}, // daha pahali
      ],
    });
    expect(creditPriceView(c.packages[1], c.smallest).reference, isNull);
    expect(creditPriceView(c.packages[2], c.smallest).reference, isNull);
    expect(referencePrice(c.packages[1], c.smallest), 200);
  });

  test('yuvarlama 2 ondalik', () {
    expect(roundMoney2(799.9599999), 799.96);
    expect(
        perCreditPrice(const CreditPackage(
            productId: 'x', credits: 3, price: 10, currency: 'TRY')),
        3.33);
    expect(
        perCreditPrice(const CreditPackage(
            productId: 'x', credits: 0, price: 10, currency: 'TRY')),
        isNull);
  });

  test('-lik eki unlu uyumu', () {
    expect(likSuffixHarmony(50), 'front'); // 50'lik
    expect(likSuffixHarmony(10), 'backRound'); // 10'luk
    expect(likSuffixHarmony(40), 'back'); // 40'lik (kalin)
    expect(likSuffixHarmony(100), 'frontRound'); // 100'luk (ince)
    expect(likSuffixHarmony(1000), 'front');
    expect(likSuffixHarmony(25), 'front');
    expect(likSuffixHarmony(3), 'frontRound');
    expect(likSuffixHarmony(9), 'backRound');
    expect(likSuffixHarmony(90), 'back');
  });

  test('satin alma modu', () {
    CreditBuyMode m(CreditCatalog c,
            {bool web = false, bool android = true, bool ready = true}) =>
        creditBuyMode(
            catalog: c, isWeb: web, isAndroid: android, storeReady: ready);
    expect(m(_catalog()), CreditBuyMode.buy);
    expect(m(_catalog(), web: true, android: false), CreditBuyMode.web);
    expect(m(_catalog(owner: false)), CreditBuyMode.notOwner);
    expect(m(_catalog(owner: false), web: true), CreditBuyMode.notOwner);
    expect(m(_catalog(billing: false)), CreditBuyMode.unavailable);
    expect(m(_catalog(), ready: false), CreditBuyMode.unavailable);
    expect(m(_catalog(), android: false), CreditBuyMode.unavailable);
  });

  test('Play islemi ne zaman tamamlanir', () {
    const granted = CreditVerifyResult(status: 'granted', credits: 200);
    const pending = CreditVerifyResult(status: 'pending');
    expect(shouldCompletePurchase(result: granted), isTrue);
    expect(shouldCompletePurchase(result: pending), isFalse);
    expect(shouldCompletePurchase(errorStatus: 400), isTrue);
    expect(shouldCompletePurchase(errorStatus: 409), isTrue);
    // Gecici hata: Play tekrar teslim etsin.
    expect(shouldCompletePurchase(errorStatus: 502), isFalse);
    expect(shouldCompletePurchase(errorStatus: 503), isFalse);
    expect(shouldCompletePurchase(), isFalse);
    expect(
        CreditVerifyResult.fromJson(
            {'status': 'granted', 'credits': 50, 'balance': 60}).balance,
        60);
  });
}
