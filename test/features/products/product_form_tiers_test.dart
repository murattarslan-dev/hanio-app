import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/products/data/product_repository.dart';
import 'package:hanio_app/features/products/presentation/product_form_page.dart';
import '../../support/l10n_app.dart';

/// Kademeli iskonto duzenleyicisi: yukleme, ekleme, silme, dogrulama.
class _Repo implements ProductRepository {
  _Repo({this.tiers = const []});
  final List<Map<String, dynamic>> tiers;
  Map<String, dynamic>? updated;
  Map<String, dynamic>? created;

  @override
  Future<Map<String, dynamic>> facets() async =>
      {'categories': const [], 'brands': const []};

  @override
  Future<Map<String, dynamic>> detail(String id) async => {
        'id': id,
        'name': 'Eldiven',
        'unit': 'kutu',
        'price': 100,
        'currency': 'TRY',
        'cost': 50,
        'cost_currency': 'TRY',
        'tax_rate': 20,
        'discount_rate': 5,
        'tracking': 'none',
        'is_active': true,
        'price_tiers': tiers,
      };

  @override
  Future<void> update(String id, Map<String, dynamic> body) async =>
      updated = body;

  @override
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    created = body;
    return {'id': 'new', ...body};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('mock: ${invocation.memberName}');
}

Future<void> _pump(WidgetTester tester, _Repo repo, {String? id}) async {
  tester.view.physicalSize = const Size(390, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/form', routes: [
    GoRoute(
        path: '/form',
        builder: (_, __) => ProductFormPage(id: id, repository: repo)),
    GoRoute(path: '/home/m/products', builder: (_, __) => const Text('LISTE')),
    GoRoute(
        path: '/home/m/products/:id', builder: (_, __) => const Text('DETAY')),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      localizationsDelegates: testLocalizationsDelegates,
      locale: testLocale,
      supportedLocales: const [testLocale],
      routerConfig: router));
  await tester.pumpAndSettle();
}

Finder _hinted(String hint) => find
    .byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == hint);

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.text('Kaydet'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('kayitli kademeler yuklenir; satir silinince liste gider',
      (tester) async {
    final repo = _Repo(tiers: const [
      {'min_qty': 200, 'discount_rate': 20},
      {'min_qty': 100, 'discount_rate': 10},
    ]);
    await _pump(tester, repo, id: 'p1');

    final qty = _hinted('En az miktar');
    expect(qty, findsNWidgets(2));
    expect(tester.widget<TextField>(qty.at(0)).controller!.text, '100');
    expect(tester.widget<TextField>(qty.at(1)).controller!.text, '200');

    await tester.tap(find.byTooltip('Kademeyi sil').last);
    await tester.pumpAndSettle();
    await _save(tester);

    expect(repo.updated!['price_tiers'], [
      {'min_qty': 100.0, 'discount_rate': 10.0}
    ]);
  });

  testWidgets('duzenlemede kademe yoksa bos liste gider (temizleme)',
      (tester) async {
    final repo = _Repo();
    await _pump(tester, repo, id: 'p1');
    expect(_hinted('En az miktar'), findsNothing);
    await _save(tester);
    expect(repo.updated!['price_tiers'], isEmpty);
  });

  testWidgets('yeni urunde kademe eklenir; kademesiz urunde alan gitmez',
      (tester) async {
    final repo = _Repo();
    await _pump(tester, repo);
    await tester.enterText(_hinted('Örn. Ayçiçek Yağı 5L'), 'Maske');
    await _save(tester);
    expect(repo.created!.containsKey('price_tiers'), isFalse);
  });

  testWidgets('kademe dogrulamasi: tekrar eden miktar ve sifir oran',
      (tester) async {
    final repo = _Repo();
    await _pump(tester, repo, id: 'p1');

    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Kademe ekle'));
      await tester.pumpAndSettle();
    }
    final qty = _hinted('En az miktar');
    final rate = _hinted('İskonto (%)');
    await tester.enterText(qty.at(0), '100');
    await tester.enterText(rate.at(0), '10');
    await tester.enterText(qty.at(1), '100');
    await tester.enterText(rate.at(1), '0');
    await _save(tester);

    expect(repo.updated, isNull);
    expect(find.text('Bu miktar için zaten kademe var'), findsWidgets);
    expect(find.text('Sıfırdan büyük olmalı'), findsOneWidget);

    await tester.enterText(qty.at(1), '200');
    await tester.enterText(rate.at(1), '20');
    await _save(tester);
    expect(repo.updated!['price_tiers'], [
      {'min_qty': 100.0, 'discount_rate': 10.0},
      {'min_qty': 200.0, 'discount_rate': 20.0},
    ]);
  });
}
