import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';
import 'package:hanio_widgetbook/main.dart';
import 'package:hanio_widgetbook/support/catalog_frame.dart';
import 'package:widgetbook/widgetbook.dart';

/// Katalogu belirli bir use case acik olarak kurar. Her cagri yeni bir
/// Widgetbook (anahtar = yol) olusturur; `initialRoute` yalniz ilk kurulumda
/// okunur.
Future<void> openUseCase(
  WidgetTester tester,
  List<WidgetbookNode> dirs,
  String path,
) async {
  await tester.pumpWidget(
    HanioWidgetbook(
      key: ValueKey(path),
      directories: dirs,
      initialRoute: '/?path=${Uri.encodeQueryComponent(path)}',
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// Kurulmus Widgetbook'tan sonra (`parent` = kok) use case yollari.
List<String> useCasePaths(List<WidgetbookNode> dirs) => [
  for (final d in dirs)
    for (final leaf in d.leaves)
      if (leaf is WidgetbookUseCase) leaf.path,
];

void setLargeView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Katalogdaki her use case varsayilan addon/knob degerleriyle hatasiz
/// kurulmali (yeni use case eklenince otomatik kapsanir).
///
/// Testte yazi tipi Ahem'dir (her harf font boyutu genisliginde kare), bu
/// yuzden metin gercekten cok daha genis olur: RenderFlex tasmalari burada
/// hata sayilmaz, yalniz listelenir. Tasmayi gercek yazi tipiyle katalogda
/// (320 dp + yazi olcegi 2.0) kontrol et.
void main() {
  testWidgets('tum use case\'ler hatasiz kurulur', (tester) async {
    setLargeView(tester);
    final errors = <String>[];
    final overflows = <String>{};
    var current = '';
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.exceptionAsString();
      if (text.contains('overflowed')) {
        overflows.add(current);
      } else {
        errors.add('$current: $text');
      }
    };
    addTearDown(() => FlutterError.onError = previous);

    final dirs = catalogDirectories();
    await tester.pumpWidget(HanioWidgetbook(directories: dirs));
    final paths = useCasePaths(dirs);
    expect(paths.length, greaterThan(30));

    for (final path in paths) {
      current = path;
      await openUseCase(tester, dirs, path);
      // Use case gercekten acildi (katalog cercevesi yalniz use case'te).
      expect(find.byType(CatalogFrame), findsOneWidget, reason: path);
    }
    // Bekleyen zamanlayicilar (demo gecikmeleri) bitsin.
    await tester.pump(const Duration(seconds: 3));

    if (overflows.isNotEmpty) {
      debugPrint('Ahem ile tasan use case\'ler: ${overflows.join(', ')}');
    }
    FlutterError.onError = previous;
    expect(errors, isEmpty);
  });

  testWidgets('diyalog ve form korumasi katalog cercevesinde calisir', (
    tester,
  ) async {
    setLargeView(tester);
    final previous = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) previous?.call(d);
    };
    addTearDown(() => FlutterError.onError = previous);

    final dirs = catalogDirectories();
    await tester.pumpWidget(HanioWidgetbook(directories: dirs));
    String pathOf(String name) => [
      for (final d in dirs) ...d.leaves,
    ].firstWhere((n) => n.name == name).path;

    // Yikici onay: ac, vazgec, sonuc yazilir.
    await openUseCase(tester, dirs, pathOf('Yıkıcı (iptal)'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(HanioButton, 'Siparişi iptal et'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.text('Sonuç: vazgeçildi'), findsOneWidget);

    // Kirli form: degistir, Vazgec -> onay sorulur, Cik -> form kapanir.
    await openUseCase(tester, dirs, pathOf('Kirli form'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ziyaret notu formunu aç'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Implant seti tanıtımı'),
      'Yeni konu',
    );
    await tester.pump();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.text('Değişiklikler kaydedilmedi'), findsOneWidget);
    await tester.tap(find.text('Çık'));
    await tester.pumpAndSettle();
    expect(find.text('Ziyaret notu formunu aç'), findsOneWidget);
    expect(find.text('Yeni konu'), findsNothing);
  });
}
