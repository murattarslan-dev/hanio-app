import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';
import 'support/l10n_app.dart';

/// HanioKpiGrid, ListView gibi SINIRSIZ dikey yukseklik veren bir baglamda
/// "BoxConstraints forces an infinite height" atmadan render olmali. (Row'un
/// CrossAxisAlignment.stretch'i, IntrinsicHeight ile sinirlandirildi.)
void main() {
  testWidgets(
      'HanioKpiGrid sinirsiz-yukseklik ListView icinde hatasiz render olur',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      locale: testLocale,
      supportedLocales: const [testLocale],
      theme: AppTheme.light(),
      home: Scaffold(
        body: ListView(
          children: const [
            HanioKpiGrid(tiles: [
              HanioKpiTile(label: 'Net Bakiye', value: '1.234 TRY'),
              HanioKpiTile(label: 'Kredi Limiti', value: '10.000 TRY'),
              HanioKpiTile(label: 'Kullanılabilir', value: '8.766 TRY'),
              HanioKpiTile(label: 'Vade', value: '30 gün'),
            ]),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull,
        reason: 'infinite height / layout hatasi olmamali');
    expect(find.text('Net Bakiye'), findsOneWidget);
    expect(find.text('Vade'), findsOneWidget);
  });
}
