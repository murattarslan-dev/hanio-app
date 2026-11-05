import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hanio_app/l10n/l10n.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:widgetbook/widgetbook.dart';

import 'support/catalog_frame.dart';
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
    return Widgetbook.material(
      lightTheme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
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
        MaterialThemeAddon(
          themes: [
            WidgetbookTheme(name: 'Açık', data: AppTheme.light()),
            WidgetbookTheme(name: 'Koyu', data: AppTheme.dark()),
          ],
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
