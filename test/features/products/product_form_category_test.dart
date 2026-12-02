import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/products/data/product_repository.dart';
import 'package:hanio_app/features/products/presentation/product_form_page.dart';
import '../../support/l10n_app.dart';

/// Kategori onerileri + olusturmayi taklit eden [ProductRepository].
class _MockProductRepository implements ProductRepository {
  _MockProductRepository({this.categories = const [], this.failFacets = false});
  final List<String> categories;
  final bool failFacets;
  Map<String, dynamic>? created;

  @override
  Future<Map<String, dynamic>> facets() async {
    if (failFacets) throw Exception('mock hata');
    return {'categories': categories, 'brands': const []};
  }

  @override
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    created = body;
    return {'id': 'p-new', ...body};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('mock: ${invocation.memberName}');
}

Finder get _categoryField => find.widgetWithText(
    TextFormField, 'Örn. Abutment (paket haklarında kullanılır)');

Future<void> _pump(WidgetTester tester, _MockProductRepository repo) async {
  tester.view.physicalSize = const Size(390, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: testLocalizationsDelegates,
    locale: testLocale,
    supportedLocales: const [testLocale],
    home: ProductFormPage(repository: repo),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'ilk harfler yazilinca mevcut kategoriler onerilir, secim yazilir',
      (tester) async {
    final repo = _MockProductRepository(
        categories: const ['Abutment', 'İmplant', 'Membran']);
    await _pump(tester, repo);

    await tester.tap(_categoryField);
    await tester.enterText(_categoryField, 'ab');
    await tester.pumpAndSettle();
    expect(find.text('Abutment'), findsOneWidget);
    expect(find.text('Membran'), findsNothing);

    await tester.tap(find.text('Abutment'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextFormField>(_categoryField);
    expect(field.controller!.text, 'Abutment');
  });

  testWidgets('listede olmayan kategori serbestce yazilip kaydedilir',
      (tester) async {
    final repo = _MockProductRepository(categories: const ['Abutment']);
    await _pump(tester, repo);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Örn. Ayçiçek Yağı 5L'), 'Vida');
    await tester.enterText(_categoryField, 'Yeni Kategori');
    await tester.pumpAndSettle();
    expect(find.text('Abutment'), findsNothing);

    final save = find.text('Kaydet');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repo.created?['category'], 'Yeni Kategori');
  });

  testWidgets('kategoriler alinamazsa alan duz metin olarak calisir',
      (tester) async {
    final repo = _MockProductRepository(failFacets: true);
    await _pump(tester, repo);
    await tester.enterText(_categoryField, 'ab');
    await tester.pumpAndSettle();
    expect(find.text('ab'), findsOneWidget);
  });
}
