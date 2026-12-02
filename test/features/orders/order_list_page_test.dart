import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/orders/presentation/orders_list_page.dart';

import '../../support/l10n_app.dart';

import 'mock_order_repository.dart';

/// Siparis listesi: arama kutusu, aramali musteri filtresi ve bos durum.
Future<void> _pump(WidgetTester tester, MockOrderRepository repo,
    {String? customerId, bool wide = false}) async {
  tester.view.physicalSize =
      wide ? const Size(1300, 900) : const Size(700, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = GoRouter(initialLocation: '/home/m/orders', routes: [
    GoRoute(
      path: '/home/m/orders',
      // Kabuk gibi: sayfa bir Scaffold govdesinde (Material) durur.
      builder: (_, __) => Scaffold(
          body: OrdersListPage(customerId: customerId, repository: repo)),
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

List<Map<String, dynamic>> _orders() => [
      {
        'id': 'o1',
        'code': 'SIP-0001',
        'customer_id': 'c7',
        'customer_name': 'Kaya Insaat',
        'status': 'draft',
        'grand_total': 100,
        'currency': 'TRY',
        'order_date': '2026-10-01T00:00:00Z',
      },
    ];

void main() {
  testWidgets('satirda musteri adi API yanitindan (customer_name) gelir',
      (tester) async {
    final repo = MockOrderRepository(orders: _orders())
      ..failOn.add('partnerNames');
    await _pump(tester, repo);
    expect(find.text('Kaya Insaat'), findsOneWidget);
    expect(find.text('Sipariş yok'), findsNothing);
  });

  testWidgets('arama kutusu gecikmeli olarak q ile sunucuda arar',
      (tester) async {
    final repo = MockOrderRepository(orders: _orders());
    await _pump(tester, repo);
    final before = repo.countOf('list');

    await tester.enterText(find.byKey(const ValueKey('order-search')), 'kay');
    await tester.pump(const Duration(milliseconds: 100));
    expect(repo.countOf('list'), before); // henuz degil (debounce)
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(repo.countOf('list'), before + 1);
    expect(repo.calls['list']![10], 'kay');
    expect(repo.calls['list']![8], 1); // sayfa 1

    // Temizle dugmesi: bos arama ile yeniden yukler.
    await tester.tap(find.byTooltip('Temizle'));
    await tester.pumpAndSettle();
    expect(repo.calls['list']![10], '');
  });

  testWidgets('filtre panelinde musteri sunucuda aranarak secilir',
      (tester) async {
    final repo = MockOrderRepository(orders: _orders(), partners: [
      {'id': 'c1', 'name': 'Yildiz Yapi'},
      {'id': 'c2', 'name': 'Acme Ltd'},
    ]);
    await _pump(tester, repo);

    await tester.tap(find.text('Filtre'));
    await tester.pumpAndSettle();
    expect(find.text('Filtrele'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filter-customer')));
    await tester.pumpAndSettle();
    expect(repo.calls['searchPartners'], ['']);
    await tester.enterText(find.byKey(const ValueKey('partner-search')), 'yil');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repo.calls['searchPartners'], ['yil']);
    await tester.tap(find.text('Yildiz Yapi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uygula'));
    await tester.pumpAndSettle();

    expect(repo.calls['list']![3], 'c1');
    // Cip secili musterinin adini gosterir, kaldirilinca filtre duser.
    final chip = find.widgetWithText(InputChip, 'Yildiz Yapi');
    expect(chip, findsOneWidget);
    // Cip yatay seritte sagda kalabilir: once gorunur yap.
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: chip, matching: find.byType(Icon)));
    await tester.pumpAndSettle();
    expect(repo.calls['list']![3], isNull);
    expect(find.byType(InputChip), findsNothing);
  });

  testWidgets('rota ile musteri verilince filtreli acilir ve cip adi gosterir',
      (tester) async {
    final repo = MockOrderRepository(orders: _orders());
    await _pump(tester, repo, customerId: 'c7');
    expect(repo.calls['list']![3], 'c7');
    expect(find.widgetWithText(InputChip, 'Kaya Insaat'), findsOneWidget);
  });

  testWidgets('filtreli bos liste "Filtreleri temizle" sunar', (tester) async {
    final repo = MockOrderRepository(orders: []);
    await _pump(tester, repo, customerId: 'c7');
    expect(find.text('Bu filtrelere uyan sipariş yok'), findsOneWidget);
    await tester.tap(find.text('Filtreleri temizle'));
    await tester.pumpAndSettle();
    expect(repo.calls['list']![3], isNull);
    expect(find.byType(InputChip), findsNothing);
    expect(find.text('Sipariş yok'), findsOneWidget);
  });

  testWidgets('genis ekranda arama kutusu basliktadir', (tester) async {
    final repo = MockOrderRepository(orders: _orders());
    await _pump(tester, repo, wide: true);
    expect(find.byKey(const ValueKey('order-search')), findsOneWidget);
    expect(find.text('Kaya Insaat'), findsOneWidget);
  });
}
