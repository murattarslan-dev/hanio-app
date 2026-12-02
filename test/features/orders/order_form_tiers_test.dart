import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/orders/presentation/order_form_page.dart';

import '../../support/l10n_app.dart';

import 'mock_order_repository.dart';

/// Kademeli fiyat: Seramik Karo liste 100 TRY, kampanya %5, 10+ adet 90,
/// 50+ adet 80. Kademe fiyati liste fiyatinin yerine gecer, kampanya
/// uygulanmaz.
const _tieredProduct = {
  'id': 'p1',
  'name': 'Seramik Karo',
  'unit': 'adet',
  'price': 100,
  'currency': 'TRY',
  'tax_rate': 20,
  'discount_rate': 5,
  'price_tiers': [
    {'min_qty': 50, 'unit_price': 80},
    {'min_qty': 10, 'unit_price': 90},
  ],
};

/// 20 adet x 90 (kademe) = 1800 (KDV haric), satir iskontosu yok.
Map<String, dynamic> _draft() => {
      'direction': 'sale',
      'status': 'draft',
      'customer_id': 'c1',
      'order_date': '2026-10-11T00:00:00Z',
      'currency': 'TRY',
      'items': [
        {
          'product_id': 'p1',
          'name_snapshot': 'Seramik Karo',
          'quantity': 20,
          'unit_price': 90,
          'discount': 0,
          'tax_rate': 20,
          'line_total': 1800,
          'sort_order': 0
        },
      ],
    };
Future<void> _pumpForm(WidgetTester tester, MockOrderRepository repo) async {
  tester.view.physicalSize = const Size(700, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/form', routes: [
    GoRoute(
        path: '/form',
        builder: (_, __) => OrderFormPage(id: 'o1', repository: repo)),
    GoRoute(
      path: '/home/m/orders',
      builder: (_, __) => const Text('SIPARIS LISTESI'),
      routes: [
        GoRoute(
            path: ':id',
            builder: (_, s) => Text('DETAY ${s.pathParameters['id']}'))
      ],
    ),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

Finder _qtyField() => find
    .byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'Miktar')
    .first;

void main() {
  testWidgets(
      'miktar kademeye ulasinca kademe fiyati liste fiyatinin yerine gecer',
      (tester) async {
    final repo = MockOrderRepository(
        order: _draft(), products: [Map.of(_tieredProduct)]);
    await _pumpForm(tester, repo);

    // 20 adet: 10+ kademe (90), kampanya yok, liste fiyati ustu cizili.
    expect(find.text('10+ kademe'), findsOneWidget);
    expect(find.text('%5 kampanya'), findsNothing);
    expect(find.text('90,00 TRY'), findsOneWidget);
    expect(find.text('100,00 TRY'), findsOneWidget);
    expect(find.text('2.160,00 TRY'), findsWidgets); // 1800 + %20 KDV
    expect(find.text('50 ve üzeri: 80,00 TRY'), findsOneWidget);

    // 50 adet: 50+ kademe, ipucu kalmaz.
    await tester.enterText(_qtyField(), '50');
    await tester.pump();
    expect(find.text('50+ kademe'), findsOneWidget);
    expect(find.text('4.800,00 TRY'), findsWidgets); // 50*80 + %20 KDV
    expect(find.byKey(const ValueKey('next-tier')), findsNothing);

    // 5 adet: esik yok, liste fiyati + kampanya.
    await tester.enterText(_qtyField(), '5');
    await tester.pump();
    expect(find.text('%5 kampanya'), findsOneWidget);
    expect(find.text('570,00 TRY'), findsWidgets); // 5*95 + %20 KDV
    expect(find.text('10 ve üzeri: 90,00 TRY'), findsOneWidget);

    // 20 adete donup kaydet: birim fiyat kademe fiyati, iskonto yok.
    await tester.enterText(_qtyField(), '20');
    await tester.pump();
    final btn = find.text('Kaydet').last;
    await tester.ensureVisible(btn);
    await tester.tap(btn);
    await tester.pumpAndSettle();
    final body = repo.calls['update']!.last as Map<String, dynamic>;
    final item = (body['items'] as List).first as Map<String, dynamic>;
    expect(item['unit_price'], 90);
    expect(item['discount'], 0);
  });
}
