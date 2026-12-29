import 'package:material_ui/material_ui.dart';
import 'package:hanio_app/l10n/l10n.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:widgetbook/widgetbook.dart';

import 'support/catalog_frame.dart';
import 'use_cases/assistant_use_cases.dart';
import 'use_cases/dialog_use_cases.dart';
import 'use_cases/form_use_cases.dart';
import 'use_cases/hanio_ui_use_cases.dart';
import 'use_cases/input_use_cases.dart';

/// Hanio bilesen katalogu. Ana uygulamadan ayri bir Flutter uygulamasidir;
/// bilesenleri `package:hanio_app/...` uzerinden kullanir. Agac elle yazilir
/// (widgetbook_generator / build_runner yok). Yeni use case eklemek icin
/// bkz. `widgetbook/README.md`.
void main() => runApp(HanioWidgetbook());

/// Katalog agaci: kategori > bilesen > use case. Yeni use case ilgili
/// `use_cases/*.dart` listesine eklenir.
List<WidgetbookNode> catalogDirectories() => [
  WidgetbookCategory(
    name: 'Hanio UI Kit',
    isInitiallyExpanded: true,
    children: hanioUiComponents(),
  ),
  WidgetbookCategory(name: 'Diyaloglar', children: dialogComponents()),
  WidgetbookCategory(name: 'Form', children: formComponents()),
  WidgetbookCategory(name: 'Girdi bileşenleri', children: inputComponents()),
  WidgetbookCategory(name: 'Asistan', children: assistantComponents()),
];

/// Telefon/tablet/masaustu genislikleri (dp). Ilk eleman varsayilandir.
const catalogViewports = [
  ViewportData(
    name: 'Telefon (360)',
    width: 360,
    height: 780,
    pixelRatio: 3,
    platform: TargetPlatform.android,
  ),
  ViewportData(
    name: 'Küçük telefon (320)',
    width: 320,
    height: 640,
    pixelRatio: 2,
    platform: TargetPlatform.android,
  ),
  ViewportData(
    name: 'Telefon (390)',
    width: 390,
    height: 844,
    pixelRatio: 3,
    platform: TargetPlatform.android,
  ),
  ViewportData(
    name: 'Tablet (800)',
    width: 800,
    height: 1280,
    pixelRatio: 2,
    platform: TargetPlatform.android,
  ),
  ViewportData(
    name: 'Masaüstü (1280)',
    width: 1280,
    height: 800,
    pixelRatio: 1,
    platform: TargetPlatform.linux,
  ),
];

class HanioWidgetbook extends StatelessWidget {
  HanioWidgetbook({
    super.key,
    List<WidgetbookNode>? directories,
    this.initialRoute = '/',
  }) : directories = directories ?? catalogDirectories();

  /// Testler ayni dugumleri verip `node.path` ile use case acar.
  final List<WidgetbookNode> directories;

  /// Orn. `/?path=hanio-ui-kit/haniobutton/oyun-alanı`.
  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    // Flutter 3.47+: uygulama material_ui kullaniyor, widgetbook henuz eski
    // package:flutter/material.dart tipleriyle calisiyor. Onizleme material_ui
    // MaterialApp'i ile kurulur; tema genel ThemeAddon ile verilir (katalog
    // arayuzu widgetbook'un kendi temasinda kalir). En distaki material_ui
    // MaterialApp kok Navigator'dur: showDialog (useRootNavigator) diyaloglari
    // buraya acilir ve material_ui yerellestirmesini bulur.
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: _catalog(),
    );
  }

  Widget _catalog() {
    return Widgetbook(
      appBuilder: _previewApp,
      initialRoute: initialRoute,
      directories: directories,
      // Sira onemli: ilk addon en distadir. Viewport boyutu verir, ardindan
      // dil, tema ve yazi olcegi; en icte uygulamanin zemini + ic Navigator
      // (diyaloglar secili viewport'un icinde acilsin).
      addons: [
        ViewportAddon([...catalogViewports, Viewports.none]),
        LocalizationAddon(
          locales: const [Locale('tr', 'TR')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
        ),
        ThemeAddon<ThemeData>(
          themes: [
            WidgetbookTheme(name: 'Açık', data: AppTheme.light()),
            WidgetbookTheme(name: 'Koyu', data: AppTheme.dark()),
          ],
          themeBuilder: (context, theme, child) =>
              Theme(data: theme, child: child),
        ),
        // 1.0 - 2.0 arasi 0,1 adim: 1.0, 1.3 ve 2.0 secilebilir.
        TextScaleAddon(min: 1.0, max: 2.0, divisions: 10),
        BuilderAddon(
          name: 'Zemin',
          builder: (context, child) => CatalogFrame(child: child),
        ),
      ],
    );
  }
}

/// Onizleme uygulamasi (material_ui; katalogdaki bilesenler uygulamanin).
Widget _previewApp(BuildContext context, Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  home: Material(child: child),
);
