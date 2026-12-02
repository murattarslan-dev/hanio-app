import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/orders/presentation/order_form_page.dart';

import '../../support/l10n_app.dart';

import 'mock_order_repository.dart';

/// Kademeli iskonto: Seramik Karo 100 TRY, kampanya %5, 10+ adet %10,
/// 50+ adet %20. Kademe kampanyanin yerine gecer.
const _tieredProduct = {
  'id': 'p1',
  'name': 'Seramik Karo',
  'unit': 'adet',
  'price': 100,
  'currency': 'TRY',
  'tax_rate': 20,
  'discount_rate': 5,
  'price_tiers': [
    {'min_qty': 50, 'discount_rate': 20},
    {'min_qty': 10, 'discount_rate': 10},
  ],
};

/// 20 adet, satir iskontosu yok: 20 * 90 = 1800 (KDV haric).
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
          'unit_price': 100,
          'discount': 200,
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
  testWidgets('miktar kademeye ulasinca kademe orani kampanyanin yerine gecer',
      (tester) async {
    final repo = MockOrderRepository(
        order: _draft(), products: [Map.of(_tieredProduct)]);
    await _pumpForm(tester, repo);

    // 20 adet: %10 kademe, satir iskontosu yok, siradaki kademe ipucu.
    expect(find.text('%10 kademe'), findsOneWidget);
    expect(find.text('%5 kampanya'), findsNothing);
    expect(find.text('90,00 TRY'), findsOneWidget);
    expect(find.text('2.160,00 TRY'), findsWidgets); // 1800 + %20 KDV
    expect(find.text('50 ve üzeri: %20 iskonto'), findsOneWidget);

    // 50 adet: %20 kademe, ipucu kalmaz.
    await tester.enterText(_qtyField(), '50');
    await tester.pump();
    expect(find.text('%20 kademe'), findsOneWidget);
    expect(find.text('4.800,00 TRY'), findsWidgets); // 50*80 + %20 KDV
    expect(find.byKey(const ValueKey('next-tier')), findsNothing);

    // 5 adet: esik yok, kampanya gecerli.
    await tester.enterText(_qtyField(), '5');
    await tester.pump();
    expect(find.text('%5 kampanya'), findsOneWidget);
    expect(find.text('570,00 TRY'), findsWidgets); // 5*95 + %20 KDV
    expect(find.text('10 ve üzeri: %10 iskonto'), findsOneWidget);

    final btn = find.text('Kaydet').last;
    await tester.ensureVisible(btn);
    await tester.tap(btn);
    await tester.pumpAndSettle();
    final body = repo.calls['update']!.last as Map<String, dynamic>;
    final item = (body['items'] as List).first as Map<String, dynamic>;
    // Liste fiyati + kampanya mutlak iskonto: 5*100 - 475 = 25.
    expect(item['unit_price'], 100);
    expect(item['discount'], 25);
  });
}
