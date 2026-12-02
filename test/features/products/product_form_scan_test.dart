import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/products/data/product_repository.dart';
import 'package:hanio_app/features/products/presentation/product_form_page.dart';
import '../../support/l10n_app.dart';

/// Yalniz olusturmayi taklit eden [ProductRepository].
class _MockProductRepository implements ProductRepository {
  Map<String, dynamic>? created;

  @override
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    created = body;
    return {'id': 'p-new', ...body};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('mock: ${invocation.memberName}');
}

void main() {
  testWidgets(
      'barkod taramasindan acilan form: barkod ve takip dolu gelir, kayitta id doner',
      (tester) async {
    tester.view.physicalSize = const Size(390, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repo = _MockProductRepository();
    String? result = 'bos';
    final router = GoRouter(initialLocation: '/x', routes: [
      GoRoute(
        path: '/x',
        builder: (ctx, _) => TextButton(
          onPressed: () async => result = await ctx.push<String>('/form'),
          child: const Text('AC'),
        ),
      ),
      GoRoute(
        path: '/form',
        builder: (_, __) => ProductFormPage(
          initialBarcode: '08691234560017',
          initialTracking: 'serial',
          returnId: true,
          repository: repo,
        ),
      ),
    ]);
    await tester.pumpWidget(MaterialApp.router(
        theme: AppTheme.light(),
        localizationsDelegates: testLocalizationsDelegates,
        locale: testLocale,
        supportedLocales: const [testLocale],
        routerConfig: router));
    await tester.tap(find.text('AC'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('prefill-note')), findsOneWidget);
    expect(find.textContaining('seri takibi seçildi'), findsOneWidget);
    expect(
        find.widgetWithText(TextFormField, '08691234560017'), findsOneWidget);
    expect(find.text('Seri no — her adet tekil (ör. implant)'), findsOneWidget);

    // Ad zorunlu: bossa kaydedilmez.
    final save = find.text('Kaydet');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repo.created, isNull);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Örn. Ayçiçek Yağı 5L'),
        'İmplant 4.0');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(repo.created?['barcode'], '08691234560017');
    expect(repo.created?['tracking'], 'serial');
    expect(repo.created?['name'], 'İmplant 4.0');
    expect(result, 'p-new');
    expect(find.text('AC'), findsOneWidget);
  });

  testWidgets('elle acilan yeni urun formunda not yok, takip varsayilan',
      (tester) async {
    tester.view.physicalSize = const Size(390, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: testLocalizationsDelegates,
      locale: testLocale,
      supportedLocales: const [testLocale],
      home: ProductFormPage(repository: _MockProductRepository()),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('prefill-note')), findsNothing);
    expect(find.text('Takip yok'), findsOneWidget);
  });
}
