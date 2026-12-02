import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/di/locator.dart';
import 'package:hanio_app/core/network/dio_client.dart';
import 'package:hanio_app/core/storage/token_storage.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/utils/barcode.dart';
import 'package:hanio_app/core/widgets/barcode_scanner.dart';
import 'package:hanio_app/features/orders/presentation/order_form_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/l10n_app.dart';

import 'mock_order_repository.dart';

/// Fotograftaki implant kutusunun DataMatrix kodu: kameranin dondurdugu ham
/// yazim (FNC1 -> GS ayraci) ve etiketteki insan okunur yazim.
const _raw = '010880616912709911250116173001151024C1559A';
const _hri = '(01)08806169127099(11)250116(17)300115(10)24C1559A';

const _implant = {
  'id': 'imp1',
  'name': 's-Clean OneQ-SL 3.9x7',
  'barcode': '8806169127099', // EAN-13: GTIN-14'un bastaki 0'i yok
  'unit': 'adet',
  'price': 5000,
  'currency': 'TRY',
  'tax_rate': 10,
};

/// GET /products'i sunucu gibi cevaplayan sahte adaptor: `barcode=` birebir
/// (NormalizeBarcode kurali), `q=` ad / barkod icinde arar. Istekleri kaydeder.
class _FakeProductsApi implements HttpClientAdapter {
  _FakeProductsApi(this.products);
  final List<Map<String, dynamic>> products;
  final requests = <Map<String, dynamic>>[];

  @override
  Future<ResponseBody> fetch(
      RequestOptions o, Stream<Uint8List>? _, Future<void>? __) async {
    requests.add(Map.of(o.queryParameters));
    var items = products;
    final bc = o.queryParameters['barcode'];
    final q = o.queryParameters['q'];
    if (bc != null) {
      items = [
        for (final p in products)
          if (sameBarcode(p['barcode'], '$bc')) p
      ];
    } else if (q != null) {
      final nq = normalizeBarcode('$q');
      items = [
        for (final p in products)
          if ('${p['name']}'.toLowerCase().contains('$q'.toLowerCase()) ||
              (nq.isNotEmpty &&
                  normalizeBarcode('${p['barcode'] ?? ''}').contains(nq)))
            p,
      ];
    }
    final body = jsonEncode({
      'success': true,
      'data': items,
      'meta': {'total': items.length, 'page': 1, 'limit': 20},
    });
    return ResponseBody.fromString(body, 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _pumpForm(WidgetTester tester, MockOrderRepository repo) async {
  tester.view.physicalSize = const Size(700, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/form', routes: [
    GoRoute(path: '/form', builder: (_, __) => OrderFormPage(repository: repo)),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

/// Formdaki satirlarda secili urunun adi gorunuyor mu.
Finder _rowWith(String name) => find.textContaining(name);

void main() {
  tearDown(() => debugBarcodeScanner = null);

  group('Teklif formu: "Barkod ile ekle"', () {
    for (final (label, code) in [
      ('ham DataMatrix', _raw),
      ('insan okunur', _hri),
      ('on ekli', ']d2$_raw')
    ]) {
      testWidgets('GS1 kod ($label) form listesindeki urunu bulur',
          (tester) async {
        final repo = MockOrderRepository(
            products: [...MockOrderRepository.defaultProducts, _implant]);
        debugBarcodeScanner = (_) async => code;
        await _pumpForm(tester, repo);
        expect(_rowWith('s-Clean'), findsNothing);

        await tester.tap(find.byTooltip('Barkod ile ekle'));
        await tester.pumpAndSettle();

        expect(find.text('s-Clean OneQ-SL 3.9x7 eklendi'), findsOneWidget);
        expect(_rowWith('s-Clean'), findsWidgets);
        expect(repo.countOf('productByBarcode'), 0); // yerel listede bulundu
      });
    }

    testWidgets('listede olmayan urun sunucudan barkodla bulunur',
        (tester) async {
      final repo = MockOrderRepository()..barcodeProducts = [_implant];
      debugBarcodeScanner = (_) async => _raw;
      await _pumpForm(tester, repo);

      await tester.tap(find.byTooltip('Barkod ile ekle'));
      await tester.pumpAndSettle();

      expect(repo.calls['productByBarcode'], [_raw]);
      expect(find.text('s-Clean OneQ-SL 3.9x7 eklendi'), findsOneWidget);
      expect(_rowWith('s-Clean'), findsWidgets);
    });

    testWidgets('ayni kutu ikinci kez okutulunca miktar artar', (tester) async {
      final repo = MockOrderRepository(products: [_implant]);
      debugBarcodeScanner = (_) async => _raw;
      await _pumpForm(tester, repo);

      await tester.tap(find.byTooltip('Barkod ile ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Barkod ile ekle'));
      await tester.pumpAndSettle();

      final qty = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.hintText == 'Miktar');
      expect(tester.widget<TextField>(qty.first).controller!.text, '2');
    });

    testWidgets('eslesmeyen kodda uyari verir, satir eklenmez', (tester) async {
      final repo = MockOrderRepository(products: [_implant]);
      debugBarcodeScanner = (_) async => '(01)08806169127105(10)X1';
      await _pumpForm(tester, repo);

      await tester.tap(find.byTooltip('Barkod ile ekle'));
      await tester.pumpAndSettle();

      expect(find.text('Barkod eşleşmedi: 08806169127105'), findsOneWidget);
      expect(_rowWith('s-Clean'), findsNothing);
    });
  });

  group('Teklif formu: "Ürün ekle" seçicisinde barkod', () {
    late _FakeProductsApi api;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      if (sl.isRegistered<DioClient>()) sl.unregister<DioClient>();
      final client = DioClient(TokenStorage(secureEnabled: false));
      api =
          _FakeProductsApi([...MockOrderRepository.defaultProducts, _implant]);
      client.dio.httpClientAdapter = api;
      sl.registerSingleton<DioClient>(client);
    });

    tearDown(() => sl.unregister<DioClient>());

    testWidgets('okutulan DataMatrix urunu secer ve teklife ekler',
        (tester) async {
      final repo = MockOrderRepository();
      debugBarcodeScanner = (_) async => _raw;
      await _pumpForm(tester, repo);

      await tester.tap(find.text('Ürün ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Barkod okut'));
      await tester.pumpAndSettle();

      // Sunucuya uzun kod degil GTIN gider; arama kutusuna da GTIN yazilir.
      expect(api.requests.any((r) => r['barcode'] == '08806169127099'), isTrue);
      expect(api.requests.any((r) => r['q'] == '08806169127099'), isTrue);
      expect(find.text('1 ürünü ekle'), findsOneWidget);

      await tester.tap(find.text('1 ürünü ekle'));
      await tester.pumpAndSettle();
      expect(_rowWith('s-Clean'), findsWidgets);
    });

    testWidgets('etiketteki uzun kod arama kutusuna yazilinca da bulunur',
        (tester) async {
      final repo = MockOrderRepository();
      await _pumpForm(tester, repo);

      await tester.tap(find.text('Ürün ekle'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'Ürün adı, stok kodu veya barkod'),
          _hri);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('s-Clean OneQ-SL 3.9x7'), findsOneWidget);
      expect(find.text('Seramik Karo'), findsNothing);
    });
  });
}
