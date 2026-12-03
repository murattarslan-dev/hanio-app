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
import 'package:hanio_app/features/orders/presentation/order_detail_page.dart';

import '../../support/l10n_app.dart';

import 'mock_order_repository.dart';

/// Detaydaki alt kartlar (imza durumu) kendi deposunu `sl`'den kurar; testte
/// her istek bos liste doner (ag yok).
class _EmptyApi implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
      RequestOptions o, Stream<Uint8List>? _, Future<void>? __) async {
    return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': [],
          'meta': {'total': 0}
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType]
        });
  }

  @override
  void close({bool force = false}) {}
}

/// Siparis detayi: taslak teklif ve onayli siparis; ana aksiyonlar.
Future<void> _pump(WidgetTester tester, MockOrderRepository repo,
    {bool wide = false}) async {
  tester.view.physicalSize =
      wide ? const Size(1300, 1000) : const Size(700, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = GoRouter(initialLocation: '/home/m/orders/o1', routes: [
    GoRoute(
      path: '/home/m/orders',
      builder: (_, __) => const Text('LISTE'),
      routes: [
        GoRoute(
          path: ':id',
          // Kabuk gibi: sayfa bir Scaffold govdesinde (Material) durur.
          builder: (_, s) => Scaffold(
              body: OrderDetailPage(
                  id: s.pathParameters['id']!, repository: repo)),
          routes: [
            GoRoute(path: 'edit', builder: (_, __) => const Text('DUZENLE')),
          ],
        ),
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

Map<String, dynamic> _order(String status) => {
      'code': 'SIP-0007',
      'customer_id': 'c1',
      'customer_name': 'Yildiz Yapi',
      'direction': 'sale',
      'status': status,
      'payment_status': 'unpaid',
      'delivery_status': 'pending',
      'currency': 'TRY',
      'order_date': '2026-11-20T00:00:00Z',
      'subtotal': 1000,
      'tax_total': 200,
      'grand_total': 1200,
      'paid_amount': 0,
      'remaining_amount': 1200,
      'items': [
        {
          'id': 'i1',
          'product_id': 'p1',
          'name_snapshot': 'Seramik Karo',
          'quantity': 10,
          'unit': 'adet',
          'unit_price': 100,
          'tax_rate': 20,
          'line_total': 1200,
          'delivered_quantity': 0,
        },
      ],
      'installments': [
        {
          'id': 't1',
          'due_date': '2026-12-20T00:00:00Z',
          'amount': 1200,
          'paid_amount': 0,
          'status': 'pending',
        },
      ],
    };

void main() {
  setUp(() {
    if (sl.isRegistered<DioClient>()) sl.unregister<DioClient>();
    final client = DioClient(TokenStorage(secureEnabled: false));
    client.dio.httpClientAdapter = _EmptyApi();
    sl.registerSingleton<DioClient>(client);
  });

  tearDown(() => sl.unregister<DioClient>());

  for (final wide in [false, true]) {
    final tag = wide ? 'genis' : 'mobil';

    testWidgets('taslak teklif: onay, iptal ve duzenleme aksiyonlari ($tag)',
        (tester) async {
      final repo = MockOrderRepository(order: _order('draft'));
      await _pump(tester, repo, wide: wide);

      expect(repo.calls['detail'], ['o1']);
      expect(find.text('SIP-0007'), findsWidgets);
      expect(find.text('Yildiz Yapi'), findsWidgets);
      expect(find.text('Taslak'), findsWidgets);
      expect(find.text('Seramik Karo'), findsWidgets);
      expect(find.text('Alışverişi Onayla'), findsOneWidget);
      expect(find.text('İptal et'), findsOneWidget);
      expect(find.byTooltip('Teklifi düzenle'), findsOneWidget);
      expect(find.byTooltip('Özet PDF'), findsOneWidget);
      // Taslak teklif borc degildir: teslimat/iade/tahsilat yok.
      expect(find.text('Teslim et (stok -)'), findsNothing);
      expect(find.text('Siparişi iptal et'), findsNothing);
      expect(find.text('Tahsilat al'), findsNothing);
    });

    testWidgets('onayli siparis: teslimat, tahsilat ve iptal ($tag)',
        (tester) async {
      final repo = MockOrderRepository(order: _order('confirmed'));
      await _pump(tester, repo, wide: wide);

      expect(find.text('SIP-0007'), findsWidgets);
      expect(find.text('Onaylandı'), findsWidgets);
      expect(find.text('Teslim et (stok -)'), findsOneWidget);
      expect(find.text('Tahsilat al'), findsWidgets);
      expect(find.text('Siparişi iptal et'), findsOneWidget);
      // Onayli siparis duzenlenmez, yeniden onaylanmaz.
      expect(find.text('Alışverişi Onayla'), findsNothing);
      expect(find.byTooltip('Teklifi düzenle'), findsNothing);
    });
  }

  testWidgets('duzenle dugmesi duzenleme rotasina gider', (tester) async {
    final repo = MockOrderRepository(order: _order('draft'));
    await _pump(tester, repo);
    await tester.tap(find.byTooltip('Teklifi düzenle'));
    await tester.pumpAndSettle();
    expect(find.text('DUZENLE'), findsOneWidget);
  });

  testWidgets('yukleme hatasi bos detay degil hata + tekrar dene',
      (tester) async {
    final repo = MockOrderRepository(order: _order('draft'))
      ..failOn.add('detail');
    await _pump(tester, repo);
    expect(find.text('Tekrar dene'), findsOneWidget);
    expect(find.text('Alışverişi Onayla'), findsNothing);

    repo.failOn.clear();
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Alışverişi Onayla'), findsOneWidget);
  });
}
