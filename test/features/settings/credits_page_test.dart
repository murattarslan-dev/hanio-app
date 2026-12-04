import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/settings/data/credit_store.dart';
import 'package:hanio_app/features/settings/data/settings_repository.dart';
import 'package:hanio_app/features/settings/logic/credit_packages.dart';
import 'package:hanio_app/features/settings/presentation/credits_page.dart';

import '../../support/l10n_app.dart';

class _FakeRepo implements SettingsRepository {
  _FakeRepo({this.owner = true});
  final bool owner;
  int credits = 3;
  final verified = <String>[];

  @override
  Future<CreditCatalog> creditPackages() async => CreditCatalog.fromJson({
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
        ],
        'billing_enabled': true,
        'can_purchase': owner,
        'store_url': 'https://play.google.com/store/apps/details?id=x',
      });

  @override
  Future<Map<String, dynamic>> me() async => {
        'credits': credits,
        'company': {'id': 'co-1'},
        'user': {'role': owner ? 'owner' : 'employee'},
      };

  @override
  Future<CreditVerifyResult> verifyPlayPurchase(
      String productId, String purchaseToken) async {
    verified.add(purchaseToken);
    credits += 200;
    return CreditVerifyResult(
        status: 'granted', credits: 200, balance: credits);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeStore implements CreditStore {
  final _ctrl = StreamController<List<StorePurchase>>.broadcast();
  final bought = <String>[];
  final completed = <String>[];
  String? account;

  @override
  Stream<List<StorePurchase>> get purchases => _ctrl.stream;
  @override
  Future<bool> available() async => true;
  @override
  Future<Map<String, StorePrice>> prices(Set<String> ids) async => {
        if (ids.contains('credits_50'))
          'credits_50': const StorePrice(amount: 4.99, currency: 'USD'),
        if (ids.contains('credits_200'))
          'credits_200': const StorePrice(amount: 12.99, currency: 'USD'),
      };
  @override
  Future<bool> buy(String productId, String accountId) async {
    bought.add(productId);
    account = accountId;
    return true;
  }

  @override
  Future<void> complete(StorePurchase p) async => completed.add(p.token);
  @override
  Future<void> restore() async {}

  void emit(StorePurchase p) => _ctrl.add([p]);
}

void main() {
  testWidgets('Android owner: paket satin alinir, API dogrular, tamamlanir',
      (tester) async {
    final repo = _FakeRepo();
    final store = _FakeStore();
    await tester.pumpWidget(testApp(CreditsPage(
        store: store, repository: repo, isWeb: false, isAndroid: true)));
    await tester.pumpAndSettle();

    expect(find.text('3 teklif hakkınız var'), findsOneWidget);
    // Play'in para birimiyle: 4,99 / 50 x 200 = 19,96 USD ustu cizili.
    expect(find.text('12,99 USD'), findsOneWidget);
    expect(find.text('19,96 USD'), findsOneWidget);
    expect(find.text("50'lik paketle kıyasla · hak başı 0,06 USD"),
        findsOneWidget);
    expect(find.text('hak başı 0,10 USD'), findsOneWidget);
    expect(find.text('Önerilen'), findsOneWidget);
    expect(find.textContaining('avantaj'), findsNothing);

    await tester.tap(find.text('Satın al').last);
    await tester.pump();
    expect(store.bought, ['credits_200']);
    expect(store.account, 'co-1');

    store.emit(const StorePurchase(
        productId: 'credits_200',
        token: 'tok-1',
        state: StorePurchaseState.purchased));
    await tester.pumpAndSettle();
    expect(repo.verified, ['tok-1']);
    expect(store.completed, ['tok-1']);
    expect(find.text('203 teklif hakkınız var'), findsOneWidget);
    expect(find.text('200 teklif hakkı yüklendi'), findsOneWidget);
  });

  testWidgets('bekleyen odeme bilgisi; dogrulanmaz', (tester) async {
    final repo = _FakeRepo();
    final store = _FakeStore();
    await tester.pumpWidget(testApp(CreditsPage(
        store: store, repository: repo, isWeb: false, isAndroid: true)));
    await tester.pumpAndSettle();
    store.emit(const StorePurchase(
        productId: 'credits_50',
        token: 't',
        state: StorePurchaseState.pending));
    await tester.pumpAndSettle();
    expect(find.textContaining('onay bekliyor'), findsOneWidget);
    expect(repo.verified, isEmpty);
  });

  testWidgets('web: satin alma dugmesi yok, Play linki var', (tester) async {
    await tester.pumpWidget(testApp(
        CreditsPage(repository: _FakeRepo(), isWeb: true, isAndroid: false)));
    await tester.pumpAndSettle();
    expect(find.text('Satın al'), findsNothing);
    expect(find.text("Google Play'de aç"), findsOneWidget);
    // Play fiyati yok: katalog (TRY).
    expect(find.text('200 hak'), findsOneWidget);
    expect(find.text('799,96 TRY'), findsOneWidget);
    expect(find.text('499,99 TRY'), findsOneWidget);
    expect(find.text("50'lik paketle kıyasla · hak başı 2,50 TRY"),
        findsOneWidget);
    expect(find.text('199,99 TRY'), findsOneWidget);
    expect(find.text('hak başı 4,00 TRY'), findsOneWidget);
  });

  testWidgets('owner degil: bilgi, satin alma yok', (tester) async {
    await tester.pumpWidget(testApp(CreditsPage(
        store: _FakeStore(),
        repository: _FakeRepo(owner: false),
        isWeb: false,
        isAndroid: true)));
    await tester.pumpAndSettle();
    expect(find.text('Satın al'), findsNothing);
    expect(find.textContaining('yalnız şirket sahibi'), findsOneWidget);
  });
}
