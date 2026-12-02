import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/products/data/product_repository.dart';
import 'package:hanio_app/features/products/presentation/product_form_page.dart';
import '../../support/l10n_app.dart';

/// Duzenleme formu: yukleme hatasi ve bos alanin temizlenmesi.
class _MockProductRepository implements ProductRepository {
  _MockProductRepository({this.failDetail = false});
  bool failDetail;
  int detailCalls = 0;
  Map<String, dynamic>? updated;

  @override
  Future<Map<String, dynamic>> facets() async =>
      {'categories': const [], 'brands': const []};

  @override
  Future<Map<String, dynamic>> detail(String id) async {
    detailCalls++;
    if (failDetail) throw Exception('baglanti yok');
    return {
      'id': id,
      'name': 'Vida',
      'brand': 'Marka A',
      'unit': 'adet',
      'price': 100,
      'currency': 'USD',
      'cost': 50,
      'cost_currency': 'USD',
      'tax_rate': 20,
      'discount_rate': 5,
      'tracking': 'lot',
      'is_active': true,
    };
  }

  @override
  Future<void> update(String id, Map<String, dynamic> body) async =>
      updated = body;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('mock: ${invocation.memberName}');
}

Future<void> _pump(WidgetTester tester, _MockProductRepository repo) async {
  tester.view.physicalSize = const Size(390, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/home/m/products/p1/edit', routes: [
    GoRoute(
      path: '/home/m/products/:id',
      builder: (_, __) => const Text('DETAY'),
      routes: [
        GoRoute(
            path: 'edit',
            builder: (_, s) =>
                ProductFormPage(id: s.pathParameters['id'], repository: repo)),
      ],
    ),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      localizationsDelegates: testLocalizationsDelegates,
      locale: testLocale,
      supportedLocales: const [testLocale],
      routerConfig: router));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('urun yuklenemezse form acilmaz; Tekrar dene ile yuklenir',
      (tester) async {
    final repo = _MockProductRepository(failDetail: true);
    await _pump(tester, repo);

    expect(find.text('Tekrar dene'), findsOneWidget);
    expect(find.text('Kaydet'), findsNothing);

    repo.failDetail = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(repo.detailCalls, 2);
    expect(find.text('Kaydet'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Marka A'), findsOneWidget);
  });

  testWidgets(
      'duzenlemede silinen marka null, iskonto 0 gider; diger alanlar korunur',
      (tester) async {
    final repo = _MockProductRepository();
    await _pump(tester, repo);

    await tester.enterText(find.widgetWithText(TextFormField, 'Marka A'), '');
    await tester.enterText(find.widgetWithText(TextFormField, '5'), '');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    final body = repo.updated!;
    expect(body.containsKey('brand'), isTrue);
    expect(body['brand'], isNull);
    expect(body['discount_rate'], 0);
    expect(body['currency'], 'USD');
    expect(body['tracking'], 'lot');
    expect(body['name'], 'Vida');
    expect(find.text('DETAY'), findsOneWidget);
  });

  testWidgets('KDV orani 100 uzerindeyse kaydedilmez', (tester) async {
    final repo = _MockProductRepository();
    await _pump(tester, repo);

    await tester.enterText(find.widgetWithText(TextFormField, '20'), '150');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(repo.updated, isNull);
    expect(find.text('0 ile 100 arasında olmalı'), findsOneWidget);
  });
}
