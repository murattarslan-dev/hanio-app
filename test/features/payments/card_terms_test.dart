import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/payments/logic/card_terms.dart';
import 'package:hanio_app/features/payments/logic/payment_rules.dart';
import 'package:hanio_app/features/payments/presentation/payment_form_page.dart';
import 'package:hanio_app/features/payments/presentation/widgets/pos_rates_card.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

const _rates = [
  PosRate(installments: 1, commissionRate: 2.5, maturityDays: 30),
  PosRate(installments: 3, commissionRate: 5.2, maturityDays: 30),
  PosRate(installments: 6, commissionRate: 9.5, maturityDays: 45),
];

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

void main() {
  group('kart taksit kurallari', () {
    test('onizleme: tablodaki oran, bloke ve net', () {
      final pv = cardPreview(
          rates: _rates,
          installments: 6,
          accountRate: 1,
          accountDays: 1,
          amount: 12000,
          date: DateTime(2026, 10, 30, 15));
      expect(pv!.rate, 9.5);
      expect(pv.commission, 1140);
      expect(pv.net, 10860);
      expect(pv.valueDate, DateTime(2026, 12, 14));
      expect(
          cardPreview(
              rates: _rates,
              installments: 9,
              accountRate: 1,
              accountDays: 1,
              amount: 1,
              date: DateTime(2026)),
          isNull);
    });

    test('tablo yoksa yalniz tek cekim, hesabin varsayilani', () {
      expect(cardInstallmentOptions(const []), [1]);
      expect(cardInstallmentOptions(_rates), [1, 3, 6]);
      final pv = cardPreview(
          rates: const [],
          installments: 1,
          accountRate: 3,
          accountDays: 10,
          amount: 1000,
          date: DateTime(2026, 10, 30));
      expect(pv!.commission, 30);
      expect(pv.valueDate, DateTime(2026, 11, 9));
      expect(
          cardPreview(
              rates: const [],
              installments: 3,
              accountRate: 3,
              accountDays: 10,
              amount: 1000,
              date: DateTime(2026, 10, 30)),
          isNull);
    });

    test('tablo dogrulamasi API ile ayni', () {
      expect(validatePosRates(_rates), isNull);
      expect(validatePosRates(const [PosRate(installments: 0)]), isNotNull);
      expect(
          validatePosRates(
              const [PosRate(installments: 2), PosRate(installments: 2)]),
          '2 taksit birden fazla tanımlı');
      expect(
          validatePosRates(
              const [PosRate(installments: 1, commissionRate: 100)]),
          isNotNull);
      expect(
          validatePosRates(const [PosRate(installments: 1, maturityDays: 400)]),
          isNotNull);
      expect(installmentLabel(1), 'Tek çekim');
      expect(installmentLabel(6), '6 taksit');
    });

    test('detay metni', () {
      expect(
          cardTermsText({
            'card_installments': 3,
            'commission_rate': 5.2,
            'commission_amount': 52,
            'value_date': '2026-11-29T00:00:00Z',
          }),
          '3 taksit · komisyon %5,2 (52,00 TRY) · hesaba geçiş 29.11.2026');
      expect(cardTermsText({}), '');
    });
  });

  test('elle vade farki ve vade: verilmeyen tablodan, tablo disi taksit kabul',
      () {
    final d = DateTime(2026, 10, 30, 15);
    final pv = cardPreview(
        rates: _rates,
        installments: 6,
        accountRate: 0,
        accountDays: 0,
        amount: 10000,
        date: d,
        rateOverride: 7);
    expect(pv!.rate, 7);
    expect(pv.commission, 700);
    expect(pv.valueDate, DateTime(2026, 12, 14)); // vade tablodan (45)
    final custom = cardPreview(
        rates: _rates,
        installments: 9,
        accountRate: 0,
        accountDays: 0,
        amount: 1000,
        date: d,
        rateOverride: 11,
        daysOverride: 10);
    expect(custom!.commission, 110);
    expect(custom.valueDate, DateTime(2026, 11, 9));
    expect(
        cardPreview(
            rates: _rates,
            installments: 40,
            accountRate: 0,
            accountDays: 0,
            amount: 1,
            date: d,
            rateOverride: 1),
        isNull);
  });

  testWidgets('form: kendi POS, vade farki ve vade elle degisir',
      (tester) async {
    final repo = MockPaymentRepository(accounts: [
      {'id': 'pos', 'name': 'POS', 'type': 'credit_card'},
    ])
      ..pos['pos'] = _rates.toList();
    await _pump(tester, PaymentFormPage(repository: repo, customerId: 'c1'));
    await tester.enterText(find.byType(TextField).first, '12000');
    final kart = find.text('Kart').last;
    await tester.ensureVisible(kart);
    await tester.tap(kart);
    await tester.pumpAndSettle();
    await tester.tap(find.text('6 taksit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('card-rate')), '150');
    await tester.enterText(find.byKey(const ValueKey('card-days')), '20');
    final save = find.text('Kaydet').last;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Vade farkı 0 ile 100 arasında olmalı'), findsWidgets);
    expect(repo.calls['create'], isNull);

    // Ilk denemenin uyarisi kapanana kadar bekle (dugmenin ustunde kalmasin).
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('card-rate')), '9');
    await tester.pumpAndSettle();
    expect(find.textContaining('Komisyon %9 · 1.080,00 TRY'), findsOneWidget);
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final body = repo.calls['create']!.single as Map<String, dynamic>;
    expect(body['card_installments'], 6);
    expect(body['card_commission_rate'], 9);
    expect(body['card_maturity_days'], 20);
  });

  testWidgets('form: POS hesabinda taksit secilir ve govdeye gider',
      (tester) async {
    final repo = MockPaymentRepository(accounts: [
      {'id': 'k1', 'name': 'Merkez Kasa', 'type': 'cash'},
      {
        'id': 'pos',
        'name': 'POS',
        'type': 'credit_card',
        'commission_rate': 2,
        'maturity_days': 1
      },
    ])
      ..pos['pos'] = _rates.toList();
    await _pump(tester, PaymentFormPage(repository: repo, customerId: 'c1'));
    await tester.enterText(find.byType(TextField).first, '12000');
    final kart = find.text('Kart').last;
    await tester.ensureVisible(kart);
    await tester.tap(kart);
    await tester.pumpAndSettle();
    expect(find.text('Tek çekim'), findsOneWidget);
    await tester.tap(find.text('6 taksit'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Komisyon %9,5'), findsOneWidget);
    final save = find.text('Kaydet').last;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final body = repo.calls['create']!.single as Map<String, dynamic>;
    expect(body['card_installments'], 6);
    expect(body['target_account_id'], 'pos'); // Kart secilince POS hesabi
    expect(body['method'], 'credit_card');
  });

  testWidgets('POS tablosu: liste ve kaydetme', (tester) async {
    final repo = MockPaymentRepository()..pos['pos'] = _rates.toList();
    await _pump(
        tester,
        SingleChildScrollView(
            child: PosRatesCard(accountId: 'pos', repo: repo)));
    expect(find.text('6 taksit'), findsOneWidget);
    expect(find.text('%9,5'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pos-rates-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('pos-rate-1')), '4,8');
    await tester.tap(find.byKey(const ValueKey('pos-rates-save')));
    await tester.pumpAndSettle();
    final saved = repo.calls['savePosRates']![1] as List<PosRate>;
    expect(saved[1].commissionRate, 4.8);
    expect(find.text('%4,8'), findsOneWidget);
  });
}
