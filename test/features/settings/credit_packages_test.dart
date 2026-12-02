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

  test('fiyat metni: Play fiyati varsa o, yoksa katalog', () {
    final c = _catalog().withStorePrices({'credits_200': 'TRY 499,99'});
    expect(c.packages[1].priceText, 'TRY 499,99');
    expect(c.packages[0].priceText, contains('199,99'));
    expect(c.packages[0].priceText, contains('TRY'));
    expect(c.packages[0].unitPriceText, contains('4,00'));
  });

  test('avantaj yuzdesi en kucuk pakete gore', () {
    final c = _catalog();
    final base = c.smallest!;
    expect(c.packages[0].savingPercent(base), 0);
    expect(c.packages[1].savingPercent(base), 37); // 2,50 vs 4,00
    expect(c.packages[2].savingPercent(base), 58); // 1,67 vs 4,00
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
