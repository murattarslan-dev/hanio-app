import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';
import 'package:hanio_app/features/partners/data/partner_insights.dart';
import 'package:hanio_app/features/partners/presentation/widgets/partner_visuals.dart';
import 'package:hanio_app/l10n/l10n.dart';

import 'support/l10n_app.dart';

/// Partner detayindaki grafik/rozet parcalari, dar (mobil) ve genis (web)
/// genisliklerde tasma (overflow) uretmemeli.
void main() {
  Widget host(Widget child, {double width = 360}) => MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: testLocalizationsDelegates,
        locale: testLocale,
        supportedLocales: const [testLocale],
        home: Scaffold(
          body: Center(
            child: SizedBox(width: width, child: ListView(children: [child])),
          ),
        ),
      );

  const bars = [
    PartnerMonthBar(label: 'Oca', value: 60000),
    PartnerMonthBar(label: 'Şub', value: 76000),
    PartnerMonthBar(label: 'Mar', value: 52000, tone: BarTone.mid),
    PartnerMonthBar(label: 'Nis', value: 92000, tone: BarTone.mid),
    PartnerMonthBar(label: 'May', value: 70000),
    PartnerMonthBar(label: 'Haz', value: 84000),
    PartnerMonthBar(label: 'Tem', value: 108000, tone: BarTone.strong),
  ];

  for (final w in [360.0, 1100.0]) {
    testWidgets('PartnerBarChart ${w.toInt()}px genislikte tasmadan cizilir',
        (t) async {
      await t.pumpWidget(host(const PartnerBarChart(bars: bars), width: w));
      expect(lastException(), isNull);
      expect(find.text('Tem'), findsOneWidget);
    });

    testWidgets('4 sutunlu KPI izgarasi ${w.toInt()}px genislikte cizilir',
        (t) async {
      await t.pumpWidget(host(
        const HanioKpiGrid(columns: 4, tiles: [
          HanioKpiTile(label: 'Net Bakiye', value: '186.400 TRY'),
          HanioKpiTile(label: '12 Ay Ciro', value: '2,4 Mn TRY'),
          HanioKpiTile(label: 'Sipariş Adedi', value: '38'),
          HanioKpiTile(label: 'Ort. Tahsilat', value: '14 gün'),
        ]),
        width: w,
      ));
      expect(lastException(), isNull);
    });
  }

  testWidgets('Uzun urun adi olan ilerleme cubugu tasmaz', (t) async {
    await t.pumpWidget(host(const PartnerProductBar(
      name: 'Cok Uzun Bir Urun Adi Ile Tasma Testi Ayçiçek Yağı 5L Ekstra',
      quantity: 420,
      ratio: 1,
      top: true,
    )));
    expect(lastException(), isNull);
  });

  test('Net bakiye alacak/borc/kapali durumlarini ayirt eder', () {
    final l = lookupAppLocalizations(testLocale);
    expect(PartnerNet.of(const {'current_balance': 1500}).kind,
        NetKind.receivable);
    expect(
        PartnerNet.of(const {'current_balance': -1500}).kind, NetKind.payable);
    expect(PartnerNet.of(const {'current_balance': 0}).kind, NetKind.settled);
    // Tutar mutlak deger olarak yazilir; yon renge ek olarak etiketle anlatilir.
    expect(
        PartnerNet.of(const {'current_balance': -1500}).text, '1.500,00 TRY');
    expect(PartnerNet.of(const {'current_balance': -1500}).label(l), 'Borç');
    expect(PartnerNet.of(const {'current_balance': 1500.5}).labeledText(l),
        '1.500,50 TRY · Alacak');
    expect(
        PartnerNet.of(const {'current_balance': 0}).labeledText(l), '0,00 TRY');
  });

  test('tlCompact kisaltmalari para birimi koduyla uretir', () {
    expect(tlCompact(1200000), '1,2 Mn TRY');
    expect(tlCompact(860000), '860 B TRY');
    expect(tlCompact(4200), '4.200,00 TRY');
  });
}

/// pumpWidget sonrasi yakalanan istisnayi okur (overflow bir FlutterError'dur).
Object? lastException() => TestWidgetsFlutterBinding.instance.takeException();
