import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/dashboard/logic/kpi_layout.dart';
import 'package:hanio_app/features/dashboard/presentation/widgets/kpi/kpi_catalog.dart';
import 'package:hanio_app/features/dashboard/presentation/widgets/kpi/kpi_def.dart';

import 'kpi_sample_data.dart';
import '../../support/l10n_app.dart';

/// Her KPI kartini desteklenen her boyutta, mobil ve web hucre olculerinde,
/// acik ve koyu temada cizer: tasma / layout hatasi olmamali.
///
/// Galeri (PNG) uretmek icin:
///   flutter test test/features/dashboard/kpi_cards_render_test.dart \
///     --dart-define=KPI_GALLERY_OUT=/tmp/kpi --dart-define=KPI_FONT_DIR=/yol/figtree
/// (KPI_FONT_DIR: Figtree-400..800.ttf; yoksa test fontuyla cizilir.)
const _out = String.fromEnvironment('KPI_GALLERY_OUT');
const _fontDir = String.fromEnvironment('KPI_FONT_DIR');

/// Hucre olculeri (genislik, yukseklik, bosluk) — kpi_grid.dart ile ayni.
const _mobile = (174.0, 156.0, 12.0);
// 320 px genislikli telefon: (320 - 2*15 - 12) / 2
const _narrow = (139.0, 156.0, 12.0);
// Genis ekranda en dar hucre (kpiGridMetrics: _minWideCell)
const _web = (230.0, 160.0, 16.0);

Size _sizeOf(KpiSize s, (double, double, double) cell) => Size(
      cell.$1 * s.cols + cell.$3 * (s.cols - 1),
      cell.$2 * s.rows + cell.$3 * (s.rows - 1),
    );

ThemeData _theme(bool dark) {
  if (_fontDir.isEmpty) return dark ? AppTheme.dark() : AppTheme.light();
  // Galeride AppTheme kullanilmaz: google_fonts testte agdan font cekmeye
  // calisip hata verir. Kartlar yalniz palete baktigi icin palet + yerel
  // Figtree yeterli. Golgeler test cizicisinde bulaniksiz ciziliyor; kapali.
  final pal = dark ? AppPalette.dark : AppPalette.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
        seedColor: pal.primary,
        brightness: dark ? Brightness.dark : Brightness.light),
    scaffoldBackgroundColor: pal.background,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'Figtree',
      fontFamilyFallback: const ['DejaVuSans'],
      bodyColor: pal.onSurface,
      displayColor: pal.onSurface,
    ),
    extensions: [pal.copyWith(shadowSm: const [], shadowMd: const [])],
  );
}

Future<void> _loadFonts() async {
  if (_fontDir.isEmpty) return;
  final fig = FontLoader('Figtree');
  for (final w in [400, 500, 600, 700, 800]) {
    final f = File('$_fontDir/Figtree-$w.ttf');
    if (f.existsSync()) {
      fig.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
  }
  await fig.load();
  final dv = FontLoader('DejaVuSans');
  for (final f in ['DejaVuSans.ttf', 'DejaVuSans-Bold.ttf']) {
    final file = File('/usr/share/fonts/truetype/dejavu/$f');
    if (file.existsSync()) {
      dv.addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
    }
  }
  await dv.load();
  final icons = File(
      '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
    await l.load();
  }
}

Widget _card(KpiDef def, KpiSize size, (double, double, double) cell) {
  final sz = _sizeOf(size, cell);
  return SizedBox(
    width: sz.width,
    height: sz.height,
    child: KpiCardView(
        def: def,
        size: size,
        data: KpiData(kSampleMetrics[def.id], period: 'month'),
        interactive: false),
  );
}

void main() {
  setUpAll(_loadFonts);

  test('katalog: 40 tekil kart, her birinin ornek verisi var', () {
    expect(kKpiCatalog.length, 40);
    expect(kKpiById.length, 40, reason: 'id tekil olmali');
    for (final d in kKpiCatalog) {
      expect(d.sizes, isNotEmpty, reason: d.id);
      expect(kSampleMetrics.containsKey(d.id), isTrue,
          reason: 'ornek veri yok: ${d.id}');
    }
    for (final s in kDefaultKpiLayout) {
      expect(kKpiSizes[s.id], contains(s.size),
          reason: 'varsayilan duzen: ${s.id}');
    }
  });

  for (final dark in [false, true]) {
    for (final cell in [_mobile, _narrow, _web]) {
      final label =
          '${dark ? 'koyu' : 'acik'} ${identical(cell, _mobile) ? 'mobil' : identical(cell, _narrow) ? 'dar mobil' : 'web'}';
      testWidgets('tum kartlar tasmadan cizilir ($label)', (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final failures = <String>[];
        for (final def in kKpiCatalog) {
          for (final size in def.sizes) {
            await tester.pumpWidget(MaterialApp(
              localizationsDelegates: testLocalizationsDelegates,
              locale: testLocale,
              supportedLocales: const [testLocale],
              theme: _theme(dark),
              home: Scaffold(body: Center(child: _card(def, size, cell))),
            ));
            final e = tester.takeException();
            if (e != null) failures.add('${def.id} ${size.code}: $e');
          }
          // bos veri ({}): cokmemeli
          await tester.pumpWidget(MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            locale: testLocale,
            supportedLocales: const [testLocale],
            theme: _theme(dark),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: _sizeOf(def.sizes.first, cell).width,
                  height: _sizeOf(def.sizes.first, cell).height,
                  child: KpiCardView(
                      def: def,
                      size: def.sizes.first,
                      data: const KpiData({}, period: 'today')),
                ),
              ),
            ),
          ));
          final e = tester.takeException();
          if (e != null) failures.add('${def.id} bos veri: $e');
        }
        expect(failures, isEmpty, reason: failures.join('\n'));
      });
    }
  }

  // API sozlesmesi: hanio-api'nin gercek GET /dashboard/metrics yaniti
  // (fixtures/metrics_month.json, tohum veriyle uretildi) tum kartlarda cizilir.
  testWidgets('gercek API yanitiyla tum kartlar cizilir', (tester) async {
    final fx = jsonDecode(
        File('test/features/dashboard/fixtures/metrics_month.json')
            .readAsStringSync()) as Map;
    final metrics = Map<String, dynamic>.from(fx['metrics'] as Map);
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final failures = <String>[];
    for (final def in kKpiCatalog) {
      expect(metrics.containsKey(def.id), isTrue,
          reason: 'API yanitinda yok: ${def.id}');
      for (final size in def.sizes) {
        final sz = _sizeOf(size, _mobile);
        await tester.pumpWidget(MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          locale: testLocale,
          supportedLocales: const [testLocale],
          theme: _theme(false),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: sz.width,
                height: sz.height,
                child: KpiCardView(
                  def: def,
                  size: size,
                  data: KpiData(
                      Map<String, dynamic>.from(metrics[def.id] as Map),
                      period: 'month'),
                ),
              ),
            ),
          ),
        ));
        final e = tester.takeException();
        if (e != null) failures.add('${def.id} ${size.code}: $e');
        expect(find.text('Hesaplanamadı'), findsNothing, reason: def.id);
      }
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  });

  if (_out.isNotEmpty) {
    for (final dark in [false, true]) {
      testWidgets('galeri PNG (${dark ? 'koyu' : 'acik'})', (tester) async {
        const dpr = 2.0;
        tester.view.physicalSize = const Size(1000 * dpr, 760 * dpr);
        tester.view.devicePixelRatio = dpr;
        addTearDown(tester.view.reset);
        Directory(_out).createSync(recursive: true);
        for (final def in kKpiCatalog) {
          final key = GlobalKey();
          final pal = dark ? AppPalette.dark : AppPalette.light;
          await tester.pumpWidget(MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            locale: testLocale,
            supportedLocales: const [testLocale],
            debugShowCheckedModeBanner: false,
            theme: _theme(dark),
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: RepaintBoundary(
                  key: key,
                  child: Container(
                    color: pal.background,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final s in [KpiSize.s, KpiSize.w, KpiSize.l]
                              .where(def.sizes.contains)) ...[
                            _card(def, s, _mobile),
                            const SizedBox(width: 16),
                          ],
                        ]),
                  ),
                ),
              ),
            ),
          ));
          await tester.pump();
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final img = await boundary.toImage(pixelRatio: dpr);
            final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
            File('$_out/${dark ? 'dark' : 'light'}_${def.id}.png')
                .writeAsBytesSync(bytes!.buffer.asUint8List());
          });
        }
      });
    }
  }
}
