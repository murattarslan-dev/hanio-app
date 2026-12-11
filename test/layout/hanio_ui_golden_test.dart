import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';

import 'app_fonts.dart';

/// Ortak bilesenlerin piksel karsilastirmasi. Yalniz saf (veri/ag
/// gerektirmeyen) bilesenler: yazi tipi Figtree gercek dosyadan yuklenir
/// (app_fonts.dart), boylece metin olculeri ve cizimi deterministiktir.
/// Ikonlar testte ikon yazi tipi olmadigindan kutu olarak cizilir.
///
/// Bilerek degistirilen bir gorunumden sonra goruntuleri yenilemek icin:
///   flutter test --update-goldens test/layout/hanio_ui_golden_test.dart
///
/// Not: golden'lar Linux'ta (CI: ubuntu-latest) uretildi; macOS/Windows'ta
/// kenar yumusatma farki cikabilir.
Widget _frame(Widget child, {required bool dark}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: Builder(
        builder: (context) => ColoredBox(
          color: context.palette.background,
          child: Center(
            child: RepaintBoundary(
              key: const ValueKey('golden'),
              child: SizedBox(
                width: 340,
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Material(
                        type: MaterialType.transparency, child: child)),
              ),
            ),
          ),
        ),
      ),
    );

Future<void> _golden(
    WidgetTester tester, String name, Widget child, bool dark) async {
  tester.view.physicalSize = const Size(400, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_frame(child, dark: dark));
  await tester.pumpAndSettle();
  await expectLater(find.byKey(const ValueKey('golden')),
      matchesGoldenFile('goldens/$name-${dark ? 'dark' : 'light'}.png'));
}

void main() {
  setUp(loadAppFonts);

  for (final dark in [false, true]) {
    testWidgets('golden: HanioChip tonlari (${dark ? 'koyu' : 'acik'})',
        (tester) async {
      await _golden(
          tester,
          'hanio_chip',
          const Wrap(spacing: 6, runSpacing: 6, children: [
            HanioChip('Onaylandı'),
            HanioChip('Kısmi ödendi', tone: HanioTone.amber),
            HanioChip('Gecikti', tone: HanioTone.danger),
            HanioChip('Taslak', tone: HanioTone.neutral),
          ]),
          dark);
    });

    // Tema cipleri (chipTheme): secili cipte metin ikonla ayni on-renk.
    testWidgets('golden: tema cipleri (${dark ? 'koyu' : 'acik'})',
        (tester) async {
      await _golden(
          tester,
          'material_chips',
          Wrap(spacing: 6, runSpacing: 6, children: [
            ChoiceChip(
                label: const Text('Tümü'), selected: true, onSelected: (_) {}),
            ChoiceChip(
                label: const Text('Taslak'),
                selected: false,
                onSelected: (_) {}),
            FilterChip(
                label: const Text('Sipariş'),
                selected: true,
                onSelected: (_) {}),
            FilterChip(
                label: const Text('Tahsilat'),
                selected: false,
                onSelected: (_) {}),
            ChoiceChip(
                label: const Text('Mevcut aşama'),
                selected: true,
                showCheckmark: false,
                onSelected: (_) {}),
          ]),
          dark);
    });

    testWidgets('golden: HanioKpiGrid (${dark ? 'koyu' : 'acik'})',
        (tester) async {
      await _golden(
          tester,
          'hanio_kpi_grid',
          const HanioKpiGrid(tiles: [
            HanioKpiTile(label: 'Net bakiye', value: '186.400,00 TRY'),
            HanioKpiTile(label: '12 ay ciro', value: '2,4 Mn TRY'),
            HanioKpiTile(label: 'Sipariş adedi', value: '38'),
            HanioKpiTile(label: 'Ort. tahsilat', value: '14 gün'),
          ]),
          dark);
    });

    testWidgets('golden: HanioButton durumlari (${dark ? 'koyu' : 'acik'})',
        (tester) async {
      await _golden(
          tester,
          'hanio_button',
          Column(mainAxisSize: MainAxisSize.min, children: [
            HanioButton('Kaydet', expand: true, onPressed: () {}),
            const SizedBox(height: 8),
            HanioButton('Vazgeç',
                tone: HanioTone.neutral, expand: true, onPressed: () {}),
            const SizedBox(height: 8),
            const HanioButton('Pasif', expand: true),
          ]),
          dark);
    });
  }
}
