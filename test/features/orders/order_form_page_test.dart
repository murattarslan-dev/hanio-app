import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/barcode_scanner.dart';
import 'package:hanio_app/features/orders/presentation/order_form_page.dart';

import '../../support/l10n_app.dart';

import 'mock_order_repository.dart';

/// Kayitli taslak: 20 adetin 3'une %10 (17*100 + 3*90 = 1970) ve
/// tum miktara %10 iskontolu 4 adet (4*250*0.9 = 900).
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
          'discount': 30,
          'discount_qty': 3,
          'tax_rate': 20,
          'line_total': 1970,
          'sort_order': 0
        },
        {
          'product_id': 'p2',
          'name_snapshot': 'Derz Dolgu',
          'quantity': 4,
          'unit_price': 250,
          'discount': 100,
          'tax_rate': 20,
          'line_total': 900,
          'sort_order': 1
        },
      ],
    };

Future<void> _pumpForm(WidgetTester tester, MockOrderRepository repo,
    {String? id}) async {
  // Test fontu (Ahem) genis oldugundan mobil yerlesimin ust sinirina yakin genislik.
  tester.view.physicalSize = const Size(700, 2400);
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

/// [label] etiketli kucuk alanlarin [index]'inci satirdaki TextField'i.
/// Etiket metni alanin hint'inde de gectiginden alan hint'inden bulunur.
const _hints = {
  'Miktar': 'Miktar',
  'İskonto (%)': '0',
  'İskontolu adet': 'Tümü'
};
Finder _field(String label, {int index = 0}) => find
    .byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == _hints[label])
    .at(index);

String _text(WidgetTester tester, Finder f) =>
    tester.widget<TextField>(f).controller!.text;

Future<void> _save(WidgetTester tester) async {
  final btn = find.text('Kaydet').last;
  await tester.ensureVisible(btn);
  await tester.tap(btn);
  await tester.pumpAndSettle();
}

List<Map<String, dynamic>> _sentItems(MockOrderRepository repo, String method) {
  final body = repo.calls[method]!.last as Map<String, dynamic>;
  return (body['items'] as List).cast<Map<String, dynamic>>();
}

void main() {
  group('OrderFormPage (mock repository)', () {
    testWidgets(
        'yeni sipariste musteri, urun ve kurlar repository\'den yuklenir',
        (tester) async {
      final repo = MockOrderRepository();
      await _pumpForm(tester, repo);

      expect(repo.countOf('products'), 1);
      expect(repo.countOf('latestRates'), 1);
      expect(repo.countOf('detail'), 0);
      expect(find.text('İskontolu adet'), findsOneWidget);
    });

    testWidgets('kur alinamasa da form acilir', (tester) async {
      final repo = MockOrderRepository()..failOn.add('latestRates');
      await _pumpForm(tester, repo);

      expect(find.text('Kaydet'), findsWidgets);
    });

    testWidgets('taslak acilinca kismi iskonto (adet + %) geri yuklenir',
        (tester) async {
      final repo = MockOrderRepository(order: _draft());
      await _pumpForm(tester, repo, id: 'o1');

      expect(repo.calls['detail'], ['o1']);
      expect(_text(tester, _field('Miktar')), '20');
      expect(_text(tester, _field('İskonto (%)')), '10');
      expect(_text(tester, _field('İskontolu adet')), '3');
      expect(find.text('20 adetin 3 tanesine %10 iskonto'), findsOneWidget);
    });

    testWidgets('discount_qty olmayan kalemde iskontolu adet bos (tumu) kalir',
        (tester) async {
      final repo = MockOrderRepository(order: _draft());
      await _pumpForm(tester, repo, id: 'o1');

      expect(_text(tester, _field('Miktar', index: 1)), '4');
      expect(_text(tester, _field('İskonto (%)', index: 1)), '10');
      expect(_text(tester, _field('İskontolu adet', index: 1)), '');
    });

    testWidgets(
        'ara toplam, KDV ve satir tutari kismi iskontoya gore hesaplanir',
        (tester) async {
      final repo = MockOrderRepository(order: _draft());
      await _pumpForm(tester, repo, id: 'o1');

      expect(find.text('2.364,00 TRY'), findsOneWidget); // 1970 + %20 KDV
      expect(find.text('1.080,00 TRY'), findsOneWidget); // 900 + %20 KDV
      expect(find.text('2.870,00 TRY'), findsWidgets); // ara toplam
      expect(find.text('574,00 TRY'), findsWidgets); // KDV
    });

    testWidgets(
        'kaydet: kismi iskontoda discount_qty gonderilir, tumu iskontoda gonderilmez',
        (tester) async {
      final repo = MockOrderRepository(order: _draft());
      await _pumpForm(tester, repo, id: 'o1');
      await _save(tester);

      final items = _sentItems(repo, 'update');
      expect(items[0]['discount'], 30);
      expect(items[0]['discount_qty'], 3);
      expect(items[1]['discount'], 100);
      expect(items[1].containsKey('discount_qty'), isFalse);
      expect(find.text('DETAY o1'), findsOneWidget);
    });

    testWidgets('iskontolu adet degisince satir yeniden hesaplanir',
        (tester) async {
      final repo = MockOrderRepository(order: _draft());
      await _pumpForm(tester, repo, id: 'o1');

      await tester.enterText(_field('İskontolu adet'), '5');
      await tester.pump();
      // 15*100 + 5*90 = 1950 -> KDV dahil 2340
      expect(find.text('20 adetin 5 tanesine %10 iskonto'), findsOneWidget);
      expect(find.text('2.340,00 TRY'), findsOneWidget);

      await _save(tester);
      expect(_sentItems(repo, 'update')[0]['discount'], 50);
      expect(_sentItems(repo, 'update')[0]['discount_qty'], 5);
    });

    testWidgets('iskontolu adet miktara esit/ustundeyse tum miktar sayilir',
        (tester) async {
      final repo = MockOrderRepository(order: _draft());
      await _pumpForm(tester, repo, id: 'o1');

      await tester.enterText(_field('İskontolu adet'), '25');
      await tester.pump();
      expect(find.textContaining('tanesine'), findsNothing);
      expect(find.text('2.160,00 TRY'), findsOneWidget); // 20*90 + %20 KDV

      await _save(tester);
      final it = _sentItems(repo, 'update')[0];
      expect(it['discount'], 200);
      expect(it.containsKey('discount_qty'), isFalse);
    });

    testWidgets('iskonto yuzdesi silinince iskontolu adet etkisiz kalir',
        (tester) async {
      final repo = MockOrderRepository(order: _draft());
      await _pumpForm(tester, repo, id: 'o1');

      await tester.enterText(_field('İskonto (%)'), '');
      await tester.pump();
      expect(find.textContaining('tanesine'), findsNothing);

      await _save(tester);
      final it = _sentItems(repo, 'update')[0];
      expect(it['discount'], 0);
      expect(it.containsKey('discount_qty'), isFalse);
    });

    testWidgets(
        'miktar artinca iskontolu adet sabit kalir, yalniz o adet iskontolu',
        (tester) async {
      final repo = MockOrderRepository(order: _draft());
      await _pumpForm(tester, repo, id: 'o1');

      await tester.enterText(_field('Miktar'), '30');
      await tester.pump();
      expect(find.text('30 adetin 3 tanesine %10 iskonto'), findsOneWidget);

      await _save(tester);
      final it = _sentItems(repo, 'update')[0];
      expect(it['quantity'], 30);
      expect(it['discount'], 30);
      expect(it['discount_qty'], 3);
    });

    testWidgets('musteri secilmeden kaydedilmez', (tester) async {
      final repo = MockOrderRepository();
      await _pumpForm(tester, repo);
      await _save(tester);

      expect(find.text('Müşteri seç'), findsOneWidget);
      expect(repo.countOf('create'), 0);
    });

    testWidgets('kayit hatasi mesaj olarak gosterilir, sayfada kalinir',
        (tester) async {
      final repo = MockOrderRepository(order: _draft())..failOn.add('update');
      await _pumpForm(tester, repo, id: 'o1');
      await _save(tester);

      expect(repo.countOf('update'), 1);
      expect(find.text('Bir şeyler ters gitti. Tekrar dene.'), findsOneWidget);
      expect(find.textContaining('DETAY'), findsNothing);
    });

    testWidgets('iskonto yuzdesi 0-100 disindaysa alan hatasi, kayit yok',
        (tester) async {
      final repo = MockOrderRepository(order: _draft());
      await _pumpForm(tester, repo, id: 'o1');

      await tester.enterText(_field('İskonto (%)'), '150');
      await tester.pump();
      await _save(tester);
      expect(find.text('0 ile 100 arasında olmalı'), findsOneWidget);
      expect(repo.countOf('update'), 0);
    });

    testWidgets(
        'yeni teklif: musteri aramali secicide yone gore aranir, kayit sonrasi detaya gidilir',
        (tester) async {
      final repo = MockOrderRepository();
      await _pumpForm(tester, repo);

      await tester.tap(find.text('Seçin…'));
      await tester.pumpAndSettle();
      expect(repo.lastPartnerRole, 'customer');
      await tester.tap(find.text('Yildiz Yapi').last);
      await tester.pumpAndSettle();

      repo.barcodeProducts = [
        {...MockOrderRepository.defaultProducts.first, 'barcode': '8690001'}
      ];
      debugBarcodeScanner = (_) async => '8690001';
      addTearDown(() => debugBarcodeScanner = null);
      await tester.tap(find.byTooltip('Barkod ile ekle'));
      await tester.pumpAndSettle();

      await _save(tester);
      expect(repo.countOf('create'), 1);
      final body = repo.calls['create']!.last as Map<String, dynamic>;
      expect(body['customer_id'], 'c1');
      expect(body.containsKey('contact_id'), isFalse);
      expect(find.text('DETAY new'), findsOneWidget);
    });

    testWidgets('taslak yuklenemezse kayit yapilmaz', (tester) async {
      final repo = MockOrderRepository()..failOn.add('detail');
      await _pumpForm(tester, repo, id: 'o1');

      expect(repo.countOf('update'), 0);
      expect(find.textContaining('20 adetin'), findsNothing);
      expect(find.text('Tekrar dene'), findsOneWidget);
      expect(find.text('Kaydet'), findsNothing);
    });
  });

  group('opsiyonlu teklif', () {
    testWidgets(
        'opsiyon kopyalanir, adlandirilir ve options govdesiyle kaydedilir',
        (tester) async {
      final repo = MockOrderRepository(order: _draft());
      await _pumpForm(tester, repo, id: 'o1');

      await tester.tap(find.text('Opsiyon ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bu opsiyonu kopyala').last);
      await tester.pumpAndSettle();

      // B aktif: miktari degistir, adlandir, onerilen yap.
      await tester.enterText(_field('Miktar'), '10');
      await tester.enterText(
          find.widgetWithText(TextField, 'Opsiyon adı'), 'Ekonomik');
      await tester.pump();
      expect(find.text('Ekonomik'), findsWidgets);
      await tester.tap(find.text('Önerilen'));
      await tester.pump();

      await _save(tester);
      final body = repo.calls['update']!.last as Map<String, dynamic>;
      expect(body.containsKey('items'), isFalse);
      final opts = (body['options'] as List).cast<Map<String, dynamic>>();
      expect(opts, hasLength(2));
      expect(opts[0]['label'], '');
      expect(opts[0]['is_recommended'], false);
      expect((opts[0]['items'] as List).first['quantity'], 20);
      expect(opts[1]['label'], 'Ekonomik');
      expect(opts[1]['is_recommended'], true);
      expect((opts[1]['items'] as List).first['quantity'], 10);
      expect(opts[1]['currency'], 'TRY');
    });

    testWidgets(
        'opsiyonlu taslak sekmeleriyle yuklenir; kaldirinca opsiyonsuz kalir',
        (tester) async {
      final d = _draft();
      final base = {
        'items': d['items'],
        'installments': [
          {'seq': 1, 'due_date': '2026-10-11T00:00:00Z', 'amount': 3444}
        ],
      };
      final repo = MockOrderRepository(order: {
        ...d,
        'options': [
          {
            'id': 'a',
            'sort_order': 0,
            'label': 'Premium',
            'currency': 'TRY',
            'grand_total': 3444,
            'is_recommended': true,
            'lines': base
          },
          {
            'id': 'b',
            'sort_order': 1,
            'label': 'B',
            'currency': 'TRY',
            'grand_total': 3444,
            'lines': base
          },
        ],
      });
      await _pumpForm(tester, repo, id: 'o1');
      expect(find.text('Premium'), findsWidgets);
      expect(find.widgetWithText(TextField, 'Opsiyon adı'), findsOneWidget);

      await tester.tap(find.text('B').first);
      await tester.pumpAndSettle();
      final remove = find.text('Opsiyonu kaldır');
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Opsiyonu kaldır').last);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Opsiyon adı'), findsNothing);

      await _save(tester);
      final body = repo.calls['update']!.last as Map<String, dynamic>;
      expect(body.containsKey('options'), isFalse);
      expect((body['items'] as List), hasLength(2));
    });
  });
}
