import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/l10n/l10n.dart';

/// Testlerde MaterialApp'e verilecek yerellestirme delegeleri: ekranlar
/// metinleri `context.l10n` ile okur, delegesiz MaterialApp hata verir.
const testLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

const testLocale = Locale('tr', 'TR');

/// Kisa yol: tema + Turkce yerel + delegelerle MaterialApp.
MaterialApp testApp(Widget home, {ThemeData? theme}) => MaterialApp(
      theme: theme ?? AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      home: home,
    );
