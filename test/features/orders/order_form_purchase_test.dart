import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/barcode_scanner.dart';
import 'package:hanio_app/features/orders/presentation/order_form_page.dart';

import '../../support/l10n_app.dart';

import 'mock_order_repository.dart';

/// Satis fiyati (price) ile alis maliyeti (cost) bilerek farkli: alis formuna
/// satis fiyati sizarsa testler yakalar.
const _products = [
  {
    'id': 'p1',
    'name': 'Seramik Karo',
    'unit': 'adet',
    'price': 100,
    'currency': 'TRY',
    'cost': 60,
    'cost_currency': 'TRY',
    'tax_rate': 20,
    'discount_rate': 10,
    'price_tiers': [
      {'min_qty': 5, 'unit_price': 80}
    ],
    'barcode': '8690001',
  },
  {
    'id': 'p2',
    'name': 'Derz Dolgu',
    'unit': 'adet',
    'price': 250,
    'currency': 'TRY',
    'cost': 3,
    'cost_currency': 'USD',
    'tax_rate': 20,
    'barcode': '8690002',
  },
];

const _supplier = {
  'id': 's1',
  'name': 'Tedarik AS',
  'is_customer': false,
  'is_supplier': true
};

/// Kayitli alis taslagi: Seramik 10 x 62,5 (kart maliyeti 60, satis 100) ve
/// eski formdan kalma iskontolu satir (Derz 4 x 250 - 50).
Map<String, dynamic> _purchase() => {
      'direction': 'purchase',
      'status': 'draft',
      'customer_id': 's1',
      'order_date': '2026-12-01T00:00:00Z',
      'currency': 'TRY',
      'items': [
        {
          'product_id': 'p1',
          'name_snapshot': 'Seramik Karo',
          'quantity': 10,
          'unit_price': 62.5,
          'discount': 0,
          'tax_rate': 10,
          'line_total': 625,
          'sort_order': 0
        },
        {
          'product_id': 'p2',
          'name_snapshot': 'Derz Dolgu',
          'quantity': 4,
          'unit_price': 250,
          'discount': 50,
          'tax_rate': 20,
          'line_total': 950,
          'sort_order': 1
        },
      ],
    };

Future<void> _pumpForm(WidgetTester tester, MockOrderRepository repo,
    {String? id}) async {
  tester.view.physicalSize = const Size(700, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/form', routes: [
    GoRoute(
        path: '/form',
        builder: (_, __) => OrderFormPage(id: id, repository: repo)),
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

Finder _priceFields() => find.descendant(
    of: find.byKey(const ValueKey('purchase-price')),
    matching: find.byType(TextField));

String _text(WidgetTester tester, Finder f) =>
    tester.widget<TextField>(f).controller!.text;

Future<void> _save(WidgetTester tester) async {
  final btn = find.text('Kaydet').last;
  await tester.ensureVisible(btn);
  await tester.tap(btn);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _body(MockOrderRepository repo, String m) =>
    repo.calls[m]!.last as Map<String, dynamic>;

List<Map<String, dynamic>> _items(MockOrderRepository repo, String m) =>
    (_body(repo, m)['items'] as List).cast<Map<String, dynamic>>();

Future<void> _pickSupplier(WidgetTester tester) async {
  await tester.tap(find.text('Seçin…'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Tedarik AS').last);
  await tester.pumpAndSettle();
}

Future<void> _scan(WidgetTester tester, String code) async {
  debugBarcodeScanner = (_) async => code;
  await tester.tap(find.byTooltip('Barkod ile ekle'));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => debugBarcodeScanner = null);

  group('Alis duzenleme', () {
    testWidgets('kalemin kayitli birim fiyati gorunur, satis fiyati degil',
        (tester) async {
      final repo = MockOrderRepository(
          products: _products, partners: [_supplier], order: _purchase());
      await _pumpForm(tester, repo, id: 'o1');

      expect(_text(tester, _priceFields().at(0)), '62,5');
      expect(_text(tester, _priceFields().at(1)), '250');
      // Satis kalabaligi (kampanya, kademe, satir iskontosu, paket) yok.
      expect(find.text('İskonto (%)'), findsNothing);
      expect(find.textContaining('kademe'), findsNothing);
      expect(find.text('Paket ekle'), findsNothing);
      expect(find.text('Opsiyon ekle'), findsNothing);
      expect(find.byKey(const ValueKey('legacy-discount')), findsOneWidget);

      await _save(tester);
      final items = _items(repo, 'update');
      expect(items[0]['unit_price'], 62.5);
      expect(items[0]['discount'], 0);
      expect(items[0]['tax_rate'], 10); // kayittaki KDV korunur
      // Eski satir iskontosu sessizce dusmez.
      expect(items[1]['unit_price'], 250);
      expect(items[1]['discount'], 50);
      final body = _body(repo, 'update');
      expect(body['direction'], 'purchase');
      expect(body['custom_total'], isNull);
      expect(body['custom_total_includes_vat'], isTrue);
    });

    testWidgets('miktar degisince birim fiyat satis fiyatina donmez',
        (tester) async {
      final repo = MockOrderRepository(
          products: _products, partners: [_supplier], order: _purchase());
      await _pumpForm(tester, repo, id: 'o1');
      // Miktar degisse de birim fiyat satis fiyatina donmez.
      final qty = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.hintText == 'Miktar');
      await tester.enterText(qty.first, '20');
      await tester.pump();
      expect(_text(tester, _priceFields().at(0)), '62,5');
      await _save(tester);
      expect(_items(repo, 'update')[0]['unit_price'], 62.5);
      expect(_items(repo, 'update')[0]['quantity'], 20);
    });

    testWidgets('fatura toplami hesaplanandan buyukse fatura farki gorunur',
        (tester) async {
      // Hesaplanan: 625*1.1 + 950*1.2 = 1827,5
      final repo = MockOrderRepository(
          products: _products, partners: [_supplier], order: _purchase());
      await _pumpForm(tester, repo, id: 'o1');
      final inv = find.descendant(
          of: find.byKey(const ValueKey('invoice-total')),
          matching: find.byType(TextField));
      await tester.ensureVisible(inv);
      await tester.enterText(inv, '2000');
      await tester.pumpAndSettle();
      expect(find.text('Fatura farkı'), findsOneWidget);
      expect(find.textContaining('Fatura farkı: +'), findsOneWidget);

      await _save(tester);
      expect(repo.countOf('update'), 1);
      expect(_body(repo, 'update')['custom_total'], 2000);
      expect(_body(repo, 'update')['custom_total_includes_vat'], isTrue);
    });

    testWidgets('kayitli alisin yonu degistirilemez', (tester) async {
      final repo = MockOrderRepository(
          products: _products, partners: [_supplier], order: _purchase());
      await _pumpForm(tester, repo, id: 'o1');
      await tester.tap(find.text('Satış').first);
      await tester.pumpAndSettle();
      expect(_priceFields(), findsNWidgets(2));
    });
  });

  group('Yeni alis', () {
    testWidgets('barkodla eklenen urun kartin alis maliyetiyle fiyatlanir',
        (tester) async {
      final repo =
          MockOrderRepository(products: _products, partners: [_supplier]);
      await _pumpForm(tester, repo);
      await tester.tap(find.text('Alış').first);
      await tester.pumpAndSettle();
      await _pickSupplier(tester);
      await _scan(tester, '8690001');

      expect(_text(tester, _priceFields().first), '60');
      // Kademe esigi (5) ustunde de alis fiyati kademe/kampanya almaz.
      final qty = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.hintText == 'Miktar');
      await tester.enterText(qty.first, '6');
      await tester.pump();
      expect(_text(tester, _priceFields().first), '60');

      await _save(tester);
      final it = _items(repo, 'create').single;
      expect(it['unit_price'], 60);
      expect(it['discount'], 0);
      expect(it['tax_rate'], 20);
    });

    testWidgets('doviz maliyeti form para birimine cevrilir', (tester) async {
      final repo =
          MockOrderRepository(products: _products, partners: [_supplier]);
      await _pumpForm(tester, repo);
      await tester.tap(find.text('Alış').first);
      await tester.pumpAndSettle();
      await _pickSupplier(tester);
      await _scan(tester, '8690002'); // 3 USD x 40 = 120 TRY
      expect(_text(tester, _priceFields().first), '120');

      // Para birimi USD'ye gecince yazili fiyat cevrilir (satis fiyatina donmez).
      await tester.tap(find.text('USD').first);
      await tester.pumpAndSettle();
      expect(_text(tester, _priceFields().first), '3');

      await _save(tester);
      expect(_items(repo, 'create').single['unit_price'], 3);
      expect(_body(repo, 'create')['currency'], 'USD');
    });
  });
}
