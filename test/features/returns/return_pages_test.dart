import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/barcode_scanner.dart';
import 'package:hanio_app/features/returns/presentation/exchange_form_page.dart';
import 'package:hanio_app/features/returns/presentation/return_detail_page.dart';
import 'package:hanio_app/features/returns/presentation/returns_list_page.dart';
import 'package:hanio_app/features/returns/presentation/return_form_page.dart';
import 'package:hanio_app/features/returns/presentation/scan_page.dart';

import '../../support/l10n_app.dart';
import 'mock_return_repository.dart';

/// Test yonlendiricisindeki sahte urun formu "kaydet"e basilinca cagrilir;
/// donen id taramaya geri verilir.
String? Function()? onProductSaved;

Future<void> _pump(WidgetTester tester, Widget page) async {
  // Telefon genisligi: alt cubuk ve satirlar dar ekranda tasmamali.
  tester.view.physicalSize = const Size(390, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/x', routes: [
    GoRoute(path: '/x', builder: (_, __) => page),
    GoRoute(
      path: '/home/m/returns',
      builder: (_, __) => const Text('IADELER'),
      routes: [
        GoRoute(
          path: 'new',
          builder: (_, s) =>
              Text('IADE FORMU ${s.uri.queryParameters['product_id']}'),
        ),
        GoRoute(
          path: 'exchange',
          builder: (_, s) => Text(
              'DEGISIM ${s.uri.queryParameters['product_id']} ${s.uri.queryParameters['side']}'),
        ),
        GoRoute(
            path: ':id',
            builder: (_, s) => Text('IADE ${s.pathParameters['id']}')),
      ],
    ),
    GoRoute(
        path: '/home/m/orders/:id',
        builder: (_, s) => Text('SIPARIS ${s.pathParameters['id']}')),
    GoRoute(
      path: '/home/m/products/new',
      builder: (ctx, s) {
        final q = s.uri.queryParameters;
        return Column(children: [
          Text('URUN FORMU ${q['barcode']} ${q['tracking']} ${q['ret']}'),
          TextButton(
              onPressed: () => ctx.pop(onProductSaved?.call()),
              child: const Text('KAYDET')),
          TextButton(onPressed: () => ctx.pop(), child: const Text('VAZGEC')),
        ]);
      },
    ),
    GoRoute(
        path: '/home/m/products/:id',
        builder: (_, s) => Text('URUN ${s.pathParameters['id']}')),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  group('ReturnFormPage', () {
    testWidgets(
        'musteri on secili: tek siparis otomatik secilir, miktar dogrulanir, iade kaydedilir',
        (tester) async {
      final repo = MockReturnRepository();
      await _pump(tester, ReturnFormPage(customerId: 'c1', repository: repo));

      expect(repo.calls['returnable'], ['o1']);
      expect(find.text('Vida'), findsOneWidget);
      // Teslim edilmemis kalem iade edilemez.
      expect(find.text('İade edilemez'), findsOneWidget);

      // Teslim edilenden fazla: hata ve kayit yok.
      await tester.enterText(find.byKey(const ValueKey('qty-i1')), '6');
      await tester.pumpAndSettle();
      expect(find.text('En fazla 5 iade edilebilir'), findsWidgets);
      await _tap(tester, find.byKey(const ValueKey('save-return')));
      expect(repo.calls['create'], isNull);
      expect(find.text('Vida: En fazla 5 iade edilebilir'), findsOneWidget);
      // SnackBar alt cubugu ortmesin.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // 2 adet x 120 = 240; acik borc 100 -> 100 borctan, 140 nakit iade edilebilir.
      await tester.enterText(find.byKey(const ValueKey('qty-i1')), '2');
      await tester.pumpAndSettle();
      expect(find.text('240,00 TRY'), findsWidgets);
      expect(find.text('100,00 TRY'), findsOneWidget);
      expect(find.text('140,00 TRY'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('settle-switch')));
      await tester.enterText(
          find.byKey(const ValueKey('settle-amount')), '200');
      await tester.pumpAndSettle();
      expect(find.text('En fazla 140,00 TRY'), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('settle-amount')), '140');
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Hatalı / arızalı'));
      await _tap(tester, find.byKey(const ValueKey('save-return')));

      final body = repo.calls['create']!.single as Map<String, dynamic>;
      expect(body['kind'], 'return');
      expect(body['order_id'], 'o1');
      expect(body['warehouse_id'], 'w1');
      expect(body['reason'], 'Hatalı / arızalı');
      expect(body['lines'], [
        {'direction': 'in', 'order_item_id': 'i1', 'quantity': 2.0},
      ]);
      expect(body['settle_amount'], 140);
      expect(body['settle_account_id'], 'a1');
      expect(body['settle_method'], 'cash');
      expect(find.text('IADE r1'), findsOneWidget);
    });

    testWidgets('barkoddan gelince okutulan urunun kalemine 1 yazilir',
        (tester) async {
      final repo = MockReturnRepository();
      await _pump(tester,
          ReturnFormPage(customerId: 'c1', productId: 'p1', repository: repo));
      expect(repo.calls['returnableOrders'], ['c1', 'p1', 'sale']);
      expect(find.text('120,00 TRY'), findsWidgets);
    });

    testWidgets('girilen satir varken yon degisimi ve cikis onay ister',
        (tester) async {
      final repo = MockReturnRepository();
      await _pump(tester, ReturnFormPage(customerId: 'c1', repository: repo));
      await tester.enterText(find.byKey(const ValueKey('qty-i1')), '2');
      await tester.pumpAndSettle();

      await _tap(tester, find.byKey(const ValueKey('dir-purchase')));
      expect(find.text('Girilen satırlar silinsin mi?'), findsOneWidget);
      await _tap(tester, find.widgetWithText(TextButton, 'Vazgeç'));
      // Vazgecildi: satis iadesi ve girilen miktar korunur.
      expect(find.text('Vida'), findsOneWidget);
      expect(repo.calls['returnableOrders'], ['c1', null, 'sale']);

      await _tap(tester, find.widgetWithText(OutlinedButton, 'Vazgeç'));
      expect(find.text('Değişiklikler kaydedilmedi'), findsOneWidget);
      await _tap(tester, find.text('Çık'));
      expect(find.text('IADELER'), findsOneWidget);
    });

    testWidgets(
        'alis iadesi: tedarikci aranarak secilir, siparis alis yonunde gelir',
        (tester) async {
      final repo = MockReturnRepository();
      await _pump(tester, ReturnFormPage(repository: repo));

      await _tap(tester, find.byKey(const ValueKey('dir-purchase')));
      expect(find.text('Tedarikçi ve sipariş'.toUpperCase()), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('customer')));
      // Satis musterileri tedarikci aramasinda gelmez; arama sunucuda suzulur.
      expect(repo.calls['searchPartners'], ['', 'supplier']);
      expect(find.text('Acme Klinik'), findsNothing);
      await tester.enterText(
          find.byKey(const ValueKey('partner-search')), 'impl');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(repo.calls['searchPartners'], ['impl', 'supplier']);
      await _tap(tester, find.text('Implant Tedarik'));

      expect(repo.calls['returnableOrders'], ['s1', null, 'purchase']);
      expect(find.text('Tedarikçiye iade edilen ürünler'.toUpperCase()),
          findsOneWidget);
      expect(find.text('Çıktığı depo'), findsOneWidget);

      // 2 x 120 = 240; acik borc 100 -> 140 tedarikciden alinacak.
      await tester.enterText(find.byKey(const ValueKey('qty-i1')), '2');
      await tester.pumpAndSettle();
      expect(find.text('Kalan (tedarikçiden alınacak)'), findsOneWidget);
      expect(find.text('Tedarikçiden para iadesini kasaya al'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('save-return')));
      final body = repo.calls['create']!.single as Map<String, dynamic>;
      expect(body['customer_id'], 's1');
      expect(body['kind'], 'return');
    });

    testWidgets('iade edilebilir siparis yoksa bilgi gosterilir',
        (tester) async {
      final repo = MockReturnRepository(orders: []);
      await _pump(tester, ReturnFormPage(customerId: 'c1', repository: repo));
      expect(
          find.text(
              'Bu müşterinin iade edilebilir (teslim edilmiş) siparişi yok.'),
          findsOneWidget);
    });
  });

  group('ExchangeFormPage', () {
    testWidgets(
        'barkoddaki urun verilen olarak eklenir; siparisten alinanla fark hesaplanir',
        (tester) async {
      final repo = MockReturnRepository();
      await _pump(
          tester,
          ExchangeFormPage(
              customerId: 'c1',
              productId: 'p1',
              side: 'out',
              repository: repo));

      // Verilen: Vida 1 x 100 + %20 = 120 -> musteri oder.
      expect(find.text('Müşteri öder'), findsWidgets);
      expect(find.text('120,00 TRY'), findsWidgets);

      // Siparisten 2 adet geri alinir (240) -> musteriye 120 iade; 100'u siparis borcundan.
      await tester.tap(find.byType(DropdownButtonFormField<String?>));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('ORD-1').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('qty-i1')), '2');
      await tester.pumpAndSettle();
      expect(find.text('Müşteriye iade'), findsWidgets);
      expect(find.text('100,00 TRY'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('save-exchange')));
      final body = repo.calls['create']!.single as Map<String, dynamic>;
      expect(body['kind'], 'exchange');
      expect(body['order_id'], 'o1');
      expect(body.containsKey('currency'), isFalse);
      expect(body['lines'], [
        {'direction': 'in', 'order_item_id': 'i1', 'quantity': 2.0},
        {
          'direction': 'out',
          'product_id': 'p1',
          'name_snapshot': 'Vida',
          'quantity': 1.0,
          'unit_price': 100.0,
          'tax_rate': 20.0,
        },
      ]);
      expect(body.containsKey('settle_amount'), isFalse);
    });

    testWidgets('alinan urun olmadan kaydedilmez', (tester) async {
      final repo = MockReturnRepository();
      await _pump(
          tester,
          ExchangeFormPage(
              customerId: 'c1',
              productId: 'p1',
              side: 'out',
              repository: repo));
      await _tap(tester, find.byKey(const ValueKey('save-exchange')));
      expect(repo.calls['create'], isNull);
      expect(find.text('Müşteriden alınan ürünü ekleyin'), findsOneWidget);
    });
  });

  group('Liste ve detay', () {
    final ret = {
      'id': 'r1',
      'code': 'IAD-0001',
      'kind': 'return',
      'customer_id': 'c1',
      'order_id': 'o1',
      'warehouse_id': 'w1',
      'return_date': '2026-10-22T00:00:00Z',
      'currency': 'TRY',
      'returned_total': 740,
      'given_total': 0,
      'net_amount': -740,
      'order_credit': 600,
      'settle_amount': 100,
      'reason': 'Yanlış ürün',
      'items': [
        {
          'direction': 'in',
          'name_snapshot': 'Vida',
          'quantity': 2,
          'unit_price': 100,
          'tax_rate': 20,
          'line_total': 240
        },
        {
          'direction': 'in',
          'name_snapshot': 'Implant',
          'quantity': 1,
          'unit_price': 500,
          'tax_rate': 0,
          'line_total': 500,
          'serials': [
            {'serial_no': 'SN1'},
          ],
        },
      ],
    };

    testWidgets('liste kayitlari ve tur filtresi', (tester) async {
      final repo = MockReturnRepository()
        ..records = [
          ret,
          {
            ...ret,
            'id': 'r2',
            'code': 'DEG-0001',
            'kind': 'exchange',
            'net_amount': 380,
            'items': []
          },
        ];
      await _pump(tester, ReturnsListPage(repository: repo));
      expect(find.text('IAD-0001 · 22.10.2026'), findsOneWidget);
      expect(find.text('+380,00 TRY'), findsOneWidget);
      expect(find.text('-740,00 TRY'), findsOneWidget);
      await _tap(tester, find.text('Değişim').first);
      expect(repo.calls['list'], ['exchange', 'sale', 'active', 1]);
      expect(find.text('IAD-0001 · 22.10.2026'), findsNothing);
      await _tap(tester, find.text('DEG-0001 · 22.10.2026'));
      expect(find.text('IADE r2'), findsOneWidget);
    });

    testWidgets('liste: alis iadesi ve iptal edilen filtreleri',
        (tester) async {
      final repo = MockReturnRepository()
        ..records = [
          {...ret, 'customer_name': 'Acme Klinik'},
          {
            ...ret,
            'id': 'r3',
            'code': 'AIA-0001',
            'direction': 'purchase',
            'customer_name': 'Implant Tedarik',
            'net_amount': -300
          },
          {
            ...ret,
            'id': 'r4',
            'code': 'IAD-0002',
            'status': 'cancelled',
            'customer_name': 'Beta Dis'
          },
        ];
      await _pump(tester, ReturnsListPage(repository: repo));
      expect(find.text('İptal'), findsOneWidget);
      await _tap(tester, find.text('Alış iadesi').first);
      expect(repo.calls['list'], ['return', 'purchase', 'active', 1]);
      expect(find.text('Implant Tedarik'), findsOneWidget);
      // Alis iadesinde tutar tedarikciden alacaktir: isaretsiz.
      expect(find.text('300,00 TRY'), findsOneWidget);
      await _tap(tester, find.text('İptal edilen'));
      expect(repo.calls['list'], ['', '', 'cancelled', 1]);
      expect(find.text('Beta Dis'), findsOneWidget);
    });

    testWidgets('detay: iptal nedeniyle iptal edilir', (tester) async {
      final repo = MockReturnRepository()..record = ret;
      await _pump(tester, ReturnDetailPage(id: 'r1', repository: repo));
      await _tap(tester, find.byKey(const ValueKey('cancel-return')));
      await tester.enterText(
          find.byKey(const ValueKey('cancel-reason')), 'Yanlış giriş');
      await _tap(tester, find.widgetWithText(FilledButton, 'İptal et'));
      expect(repo.calls['cancel'], ['r1', 'Yanlış giriş']);
      expect(find.text('İptal edildi'), findsOneWidget);
      expect(find.textContaining('Neden: Yanlış giriş'), findsOneWidget);
      expect(find.byKey(const ValueKey('cancel-return')), findsNothing);
    });

    testWidgets('detay: kalemler, seri no ve cari/kasa dagilimi',
        (tester) async {
      final repo = MockReturnRepository()..record = ret;
      await _pump(tester, ReturnDetailPage(id: 'r1', repository: repo));
      expect(find.text('IAD-0001'), findsOneWidget);
      expect(find.text('SN1'), findsOneWidget);
      expect(find.text('Siparişin borcundan düşülen'), findsOneWidget);
      expect(find.text('600,00 TRY'), findsOneWidget);
      expect(find.text('Kasadan iade edilen'), findsOneWidget);
      // 740 - 600 - 100 = 40 carida alacak.
      expect(find.text('Carida alacak kalan'), findsOneWidget);
      expect(find.text('40,00 TRY'), findsOneWidget);
      expect(find.text('Neden: Yanlış ürün'), findsOneWidget);
    });
  });

  group('ScanPage', () {
    tearDown(() => debugBarcodeScanner = null);

    testWidgets('okutulan urun bulunur ve secenekler sunulur', (tester) async {
      debugBarcodeScanner = (_) async => '(01)08806169127099(10)L1';
      final repo = MockReturnRepository();
      await _pump(tester, ScanPage(repository: repo));

      expect(find.text('Vida'), findsOneWidget);
      expect(find.textContaining('Stok 7'), findsOneWidget);
      for (final t in [
        'Teslimat yap',
        'İade al',
        'Değişimde geri al',
        'Değişimde ver',
        'Ürün kartı'
      ]) {
        expect(find.text(t), findsOneWidget);
      }
      await _tap(tester, find.byKey(const ValueKey('act-exchange-out')));
      expect(find.text('DEGISIM p1 out'), findsOneWidget);
    });

    testWidgets('iade al secenegi iade formunu urunle acar', (tester) async {
      debugBarcodeScanner = (_) async => '8806169127099';
      await _pump(tester, ScanPage(repository: MockReturnRepository()));
      await _tap(tester, find.byKey(const ValueKey('act-return')));
      expect(find.text('IADE FORMU p1'), findsOneWidget);
    });

    testWidgets(
        'teslimat: tek bekleyen siparis dogrudan acilir, yoksa bilgi verilir',
        (tester) async {
      debugBarcodeScanner = (_) async => '8806169127099';
      await _pump(tester, ScanPage(repository: MockReturnRepository()));
      await _tap(tester, find.byKey(const ValueKey('act-deliver')));
      expect(find.text('Bu ürünü bekleyen onaylı sipariş yok'), findsOneWidget);

      await _pump(
        tester,
        ScanPage(
          repository: MockReturnRepository(openDelivery: [
            {'id': 'o9', 'customer_id': 'c1', 'code': 'ORD-9'},
          ]),
        ),
      );
      await _tap(tester, find.byKey(const ValueKey('act-deliver')));
      expect(find.text('SIPARIS o9'), findsOneWidget);
    });

    testWidgets('bulunamayan barkod', (tester) async {
      debugBarcodeScanner = (_) async => '123';
      await _pump(tester, ScanPage(repository: MockReturnRepository()));
      expect(find.text('Ürün bulunamadı'), findsOneWidget);
      expect(find.byKey(const ValueKey('act-add-product')), findsOneWidget);
    });

    testWidgets(
        'bulunamayan GS1 kodu: urun ekle barkod ve seri takibiyle formu acar, kayittan sonra urun gelir',
        (tester) async {
      addTearDown(() => onProductSaved = null);
      const code = '(01)08691234560017(17)300115(21)SN42';
      debugBarcodeScanner = (_) async => code;
      final repo = MockReturnRepository(
          products: [...MockReturnRepository.defaultProducts]);
      await _pump(tester, ScanPage(repository: repo));

      expect(find.text('Ürün bulunamadı'), findsOneWidget);
      expect(find.textContaining('Barkod: 08691234560017'), findsOneWidget);
      expect(find.textContaining('Seri SN42 · SKT 15.01.2030'), findsOneWidget);

      // Vazgecilirse ekran ayni kalir.
      await _tap(tester, find.byKey(const ValueKey('act-add-product')));
      expect(find.text('URUN FORMU 08691234560017 serial 1'), findsOneWidget);
      await _tap(tester, find.text('VAZGEC'));
      expect(find.text('Ürün bulunamadı'), findsOneWidget);

      // Kaydedilince urun yeniden aranir ve aksiyonlar gelir.
      onProductSaved = () {
        repo.products.add({
          'id': 'p9',
          'name': 'İmplant 4.0',
          'barcode': '08691234560017',
          'tracking': 'serial'
        });
        return 'p9';
      };
      await _tap(tester, find.byKey(const ValueKey('act-add-product')));
      await _tap(tester, find.text('KAYDET'));
      expect(find.text('İmplant 4.0'), findsOneWidget);
      expect(find.text('İade al'), findsOneWidget);
      expect(find.text('Ürün bulunamadı'), findsNothing);
    });

    testWidgets(
        'barkod pasif urunde kayitliysa yeni urun yerine urun karti onerilir',
        (tester) async {
      debugBarcodeScanner = (_) async => '8690000000999';
      final repo = MockReturnRepository(products: [
        ...MockReturnRepository.defaultProducts,
        {
          'id': 'p7',
          'name': 'Eski Vida',
          'barcode': '8690000000999',
          'is_active': false
        },
      ]);
      await _pump(tester, ScanPage(repository: repo));

      expect(find.text('Ürün pasif'), findsOneWidget);
      expect(find.byKey(const ValueKey('act-add-product')), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('act-inactive-product')));
      expect(find.text('URUN p7'), findsOneWidget);
    });
  });
}
