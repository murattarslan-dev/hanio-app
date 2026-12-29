import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/payments/presentation/payment_form_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

/// Tahsilat formunda farkli para birimindeki taksitlere dagitim.

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/x', routes: [
    GoRoute(path: '/x', builder: (_, __) => Scaffold(body: page)),
    GoRoute(path: '/home/m/payments', builder: (_, __) => const Text('LISTE')),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// [currency] ipuclu [n]. dagitim alani ("Bu taksite (TRY)").
Finder _alloc(String currency, [int n = 0]) => find
    .byWidgetPredicate((w) =>
        w is TextField && w.decoration?.hintText == 'Bu taksite ($currency)')
    .at(n);

Finder get _fxField => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.hintText == 'Kur');

String _text(WidgetTester tester, Finder f) =>
    tester.widget<TextField>(f).controller!.text;

Map<String, dynamic> _inst(String id, num remaining, String currency,
        {num? fx, String order = 'o1'}) =>
    {
      'id': id,
      'order_id': order,
      'order_code': 'ORD-$id',
      'seq': 1,
      'due_date': '2026-12-01T00:00:00Z',
      'remaining': remaining,
      'currency': currency,
      if (fx != null) 'fx_rate_to_try': fx,
    };

MockPaymentRepository _repo(List<Map<String, dynamic>> insts,
        {List<Map<String, dynamic>>? checks}) =>
    MockPaymentRepository(checkList: checks)
      ..installments = {'c1': insts, 's1': insts};

Map<String, dynamic> _body(MockPaymentRepository repo) =>
    repo.calls['create']!.single as Map<String, dynamic>;

void main() {
  testWidgets('200 USD tahsilat 6.600 TRY taksite cevrilerek dagitilir',
      (tester) async {
    final repo = _repo([_inst('i1', 6600, 'TRY', fx: 1)]);
    await _pump(tester, PaymentFormPage(repository: repo, customerId: 'c1'));
    await tester.enterText(find.byType(TextField).first, '200');
    await _tap(tester, 'USD');
    await tester.enterText(_fxField, '30'); // 200 x 30 = 6.000 < 6.600
    await _tap(tester, 'Tutarı dağıt');
    expect(_text(tester, _alloc('TRY')), '6.000');
    expect(find.text('Dağıtılan: 200,00 USD'), findsOneWidget);

    await tester.enterText(_fxField, '40'); // 8.000 > 6.600: kalan kadar
    await _tap(tester, 'Tutarı dağıt');
    expect(_text(tester, _alloc('TRY')), '6.600');
    expect(find.text('Dağıtılan: 165,00 USD'), findsOneWidget);

    await _tap(tester, 'Kaydet');
    final b = _body(repo);
    expect(b['amount'], 200);
    expect(b['currency'], 'USD');
    expect(b['fx_rate_to_try'], 40);
    expect(b['allocations'], [
      {'installment_id': 'i1', 'amount': 6600.0}
    ]);
  });

  testWidgets('elle yazilan dogru TRY tutari kabul edilir', (tester) async {
    final repo = _repo([_inst('i1', 6600, 'TRY', fx: 1)]);
    await _pump(tester, PaymentFormPage(repository: repo, customerId: 'c1'));
    await tester.enterText(find.byType(TextField).first, '200');
    await _tap(tester, 'USD');
    await tester.enterText(_alloc('TRY'), '6600');
    await _tap(tester, 'Kaydet');
    expect(_body(repo)['allocations'], [
      {'installment_id': 'i1', 'amount': 6600.0}
    ]);
  });

  testWidgets('kur dagitimdan sonra degisirse deger kalir, fazlalik gorunur',
      (tester) async {
    final repo = _repo([_inst('i1', 6600, 'TRY', fx: 1)]);
    await _pump(tester, PaymentFormPage(repository: repo, customerId: 'c1'));
    await tester.enterText(find.byType(TextField).first, '200');
    await _tap(tester, 'USD');
    await _tap(tester, 'Tutarı dağıt');
    expect(find.textContaining('fazla olamaz'), findsNothing);

    await tester.enterText(_fxField, '30');
    await tester.pumpAndSettle();
    expect(_text(tester, _alloc('TRY')), '6.600');
    expect(
        find.text(
            'Dağıtım toplamı (220,00 USD) tutardan (200,00 USD) fazla olamaz'),
        findsOneWidget);
    await _tap(tester, 'Kaydet');
    expect(repo.countOf('create'), 0);

    // Tutar buyuyunce uyari kendiliginden kalkar.
    await tester.enterText(find.byType(TextField).first, '220');
    await tester.pumpAndSettle();
    expect(find.textContaining('fazla olamaz'), findsNothing);

    // Para birimi TRY olunca tutar ayni taksit tutarina yetmez.
    await _tap(tester, 'TRY');
    expect(
        find.textContaining('Dağıtım toplamı (6.600,00 TRY)'), findsOneWidget);
  });

  testWidgets('dovizde kur bossa dagitilmaz, kur hatasi gorunur',
      (tester) async {
    final repo = _repo([_inst('i1', 6600, 'TRY', fx: 1)]);
    await _pump(tester, PaymentFormPage(repository: repo, customerId: 'c1'));
    await tester.enterText(find.byType(TextField).first, '200');
    await _tap(tester, 'USD');
    await tester.enterText(_fxField, '');
    await _tap(tester, 'Tutarı dağıt');
    expect(_text(tester, _alloc('TRY')), '');
    expect(find.text('Kur gir'), findsOneWidget);
    expect(find.text('Dağıtılan: 0,00 USD'), findsOneWidget);
  });

  testWidgets('eski API: kuru bilinmeyen doviz taksitine yazilmaz',
      (tester) async {
    final repo = _repo([
      _inst('i1', 1000, 'TRY'),
      _inst('i2', 50, 'USD'),
      _inst('i3', 500, 'TRY'),
    ]);
    await _pump(tester, PaymentFormPage(repository: repo, customerId: 'c1'));
    await tester.enterText(find.byType(TextField).first, '1600');
    await _tap(tester, 'Tutarı dağıt');
    expect(_text(tester, _alloc('TRY')), '1.000');
    expect(_text(tester, _alloc('USD')), '');
    // Vade sirasi bozulmasin: sonraki taksit de API'ye birakilir.
    expect(_text(tester, _alloc('TRY', 1)), '');
    expect(find.byKey(const ValueKey('alloc-unknown-rate')), findsOneWidget);
    expect(find.text('Dağıtılan: 1.000,00 TRY'), findsOneWidget);

    // Elle yazilirsa toplam bilinemez; denetim API'de.
    await tester.enterText(_alloc('USD'), '10');
    await tester.pumpAndSettle();
    expect(find.text('Dağıtılan: —'), findsOneWidget);
    await _tap(tester, 'Kaydet');
    expect(_body(repo)['allocations'], [
      {'installment_id': 'i1', 'amount': 1000.0},
      {'installment_id': 'i2', 'amount': 10.0},
    ]);
  });

  group('ciro', () {
    Future<void> open(WidgetTester tester, MockPaymentRepository repo) async {
      await _pump(
          tester,
          PaymentFormPage(
              repository: repo, customerId: 's1', direction: 'out'));
      await _tap(tester, 'Senet');
    }

    testWidgets('dovizli senette senedin alindigi kur kullanilir',
        (tester) async {
      final repo = _repo([
        _inst('i1', 6600, 'TRY', fx: 1)
      ], checks: [
        {
          ...sampleNote('n1', amount: 100, no: 'S-1', currency: 'USD'),
          'fx_rate_to_try': 35
        },
      ]);
      await open(tester, repo);
      await _tap(tester, 'S-1');
      await _tap(tester, 'Tutarı dağıt');
      // Gunun kuru (40) degil, senedin kuru.
      expect(_text(tester, _alloc('TRY')), '3.500');
      expect(find.text('Dağıtılan: 100,00 USD'), findsOneWidget);
    });

    testWidgets('TRY senet USD taksite siparisin kuruyla dagitilir',
        (tester) async {
      final repo = _repo([_inst('i1', 500, 'USD', fx: 40)],
          checks: [sampleNote('n1', amount: 1000, no: 'S-1')]);
      await open(tester, repo);
      await _tap(tester, 'S-1');
      await _tap(tester, 'Tutarı dağıt');
      expect(_text(tester, _alloc('USD')), '25');
    });

    testWidgets('kurlari farkli senetlerde tutar agirlikli kurla dagitilir',
        (tester) async {
      final repo = _repo([
        _inst('i1', 6600, 'TRY', fx: 1)
      ], checks: [
        for (final (id, fx) in [('n1', 35), ('n2', 36)])
          {
            ...sampleNote(id, amount: 100, no: id, currency: 'USD'),
            'fx_rate_to_try': fx
          },
      ]);
      await open(tester, repo);
      await _tap(tester, 'n1');
      await _tap(tester, 'n2');
      await _tap(tester, 'Tutarı dağıt');
      // 100 x 35 + 100 x 36 = 7.100 TRY (kur 35,5, API ile ayni); taksit 6.600.
      expect(_text(tester, _alloc('TRY')), '6.600');
      expect(find.byKey(const ValueKey('alloc-unknown-rate')), findsNothing);
    });
  });

  testWidgets('siparisten acilan doviz formu: taksit dolu ve kaydedilir',
      (tester) async {
    final repo = _repo([
      _inst('i0', 300, 'TRY', fx: 1, order: 'o0'),
      _inst('i1', 120.5, 'USD', fx: 38),
    ])
      ..orders = {
        'o1': {
          'id': 'o1',
          'customer_id': 'c1',
          'direction': 'sale',
          'currency': 'USD'
        }
      };
    await _pump(tester, PaymentFormPage(repository: repo, orderId: 'o1'));
    expect(_text(tester, _alloc('USD')), '120,5');
    expect(find.text('Dağıtılan: 120,50 USD'), findsOneWidget);
    await _tap(tester, 'Kaydet');
    expect(_body(repo)['amount'], 120.5);
    expect(_body(repo)['allocations'], [
      {'installment_id': 'i1', 'amount': 120.5}
    ]);
  });
}
