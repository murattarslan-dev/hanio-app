import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/bundles/presentation/bundle_detail_page.dart';
import 'package:hanio_app/features/bundles/presentation/bundles_list_page.dart';

import '../../support/l10n_app.dart';
import 'mock_bundle_repository.dart';

/// Paket listesi ve detayi: sahte depo ile ekran davranisi.
Future<void> _pump(WidgetTester tester, Widget page,
    {String location = '/home/m/bundles', bool wide = false}) async {
  tester.view.physicalSize =
      wide ? const Size(1300, 900) : const Size(700, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = GoRouter(initialLocation: location, routes: [
    GoRoute(
      path: '/home/m/bundles',
      // Kabuk gibi: sayfa bir Scaffold govdesinde (Material) durur.
      builder: (_, __) => Scaffold(body: page),
      routes: [
        GoRoute(path: 'new', builder: (_, __) => const Text('YENI PAKET')),
        GoRoute(
          path: ':id',
          builder: (_, s) => s.pathParameters['id'] == 'b1'
              ? Scaffold(body: page)
              : Text('DETAY ${s.pathParameters['id']}'),
          routes: [
            GoRoute(
                path: 'edit',
                builder: (_, s) => Text('DUZENLE ${s.pathParameters['id']}')),
          ],
        ),
      ],
    ),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

void main() {
  group('BundlesListPage', () {
    for (final wide in [false, true]) {
      testWidgets('paketleri listeler (${wide ? 'genis' : 'mobil'})',
          (tester) async {
        final repo = MockBundleRepository(bundles: [
          sampleBundle()..['id'] = 'b1',
          sampleBundle(name: 'Eski Set', active: false)..['id'] = 'b2',
        ]);
        await _pump(tester, BundlesListPage(repository: repo), wide: wide);
        expect(find.text('Implant Seti'), findsOneWidget);
        expect(find.text('Eski Set'), findsOneWidget);
        expect(find.text('Pasif'), findsWidgets);
        expect(find.text('Henüz paket yok'), findsNothing);
      });
    }

    testWidgets('gercek bos liste ilk paket CTA gosterir', (tester) async {
      final repo = MockBundleRepository();
      await _pump(tester, BundlesListPage(repository: repo));
      expect(find.text('Henüz paket yok'), findsOneWidget);
      expect(find.text('İlk paketi oluştur'), findsOneWidget);
    });

    testWidgets('aramada sonuc yoksa "kayit yok" degil arama bos durumu',
        (tester) async {
      final repo = MockBundleRepository();
      await _pump(tester, BundlesListPage(repository: repo));
      await tester.enterText(find.byType(TextFormField), 'yok');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(repo.calls['listPaged']![0], 'yok');
      expect(find.text('Aramaya uyan paket bulunamadı.'), findsOneWidget);
      expect(find.text('Henüz paket yok'), findsNothing);
    });

    testWidgets('yukleme hatasi tekrar dene ile duzelir', (tester) async {
      final repo = MockBundleRepository(bundles: [sampleBundle()])
        ..failOn.add('listPaged');
      await _pump(tester, BundlesListPage(repository: repo));
      expect(find.text('Tekrar dene'), findsOneWidget);
      expect(find.text('Henüz paket yok'), findsNothing);

      repo.failOn.clear();
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Implant Seti'), findsOneWidget);
    });
  });

  group('BundleDetailPage', () {
    Future<void> pumpDetail(WidgetTester tester, MockBundleRepository repo,
            {bool wide = false}) =>
        _pump(tester, BundleDetailPage(id: 'b1', repository: repo),
            location: '/home/m/bundles/b1', wide: wide);

    for (final wide in [false, true]) {
      testWidgets(
          'paket adini ve bilesenlerini gosterir '
          '(${wide ? 'genis' : 'mobil'})', (tester) async {
        final repo = MockBundleRepository(bundle: sampleBundle());
        await pumpDetail(tester, repo, wide: wide);
        expect(find.text('Implant Seti'), findsWidgets);
        expect(find.text('Implant'), findsWidgets);
        expect(find.textContaining('Abutment'), findsWidgets);
        expect(find.byTooltip('Düzenle'), findsOneWidget);
        expect(find.byTooltip('Pasife al'), findsOneWidget);
      });
    }

    testWidgets('yukleme hatasi bos ekran degil hata + tekrar dene',
        (tester) async {
      final repo = MockBundleRepository(bundle: sampleBundle())
        ..failOn.add('detail');
      await pumpDetail(tester, repo);
      expect(find.text('Tekrar dene'), findsOneWidget);
      expect(find.byTooltip('Düzenle'), findsNothing);
    });

    testWidgets('pasife alma onay ister ve sonucu bildirir', (tester) async {
      final repo = MockBundleRepository(bundle: sampleBundle());
      await pumpDetail(tester, repo);
      await tester.tap(find.byTooltip('Pasife al'));
      await tester.pumpAndSettle();
      expect(find.text('Paket pasife alınsın mı?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Pasife al'));
      await tester.pumpAndSettle();
      expect(repo.calls['setActive'], ['b1', false]);
      expect(find.text('Paket pasife alındı'), findsOneWidget);
      expect(find.byTooltip('Aktifleştir'), findsOneWidget);
    });

    testWidgets('pasif urunlu paket aktiflestirilemez, duzenlemeye yonlendirir',
        (tester) async {
      final repo = MockBundleRepository(
          bundle: sampleBundle(active: false, passiveProduct: true));
      await pumpDetail(tester, repo);
      await tester.tap(find.byTooltip('Aktifleştir'));
      await tester.pumpAndSettle();
      expect(find.text('Paket aktifleştirilemez'), findsOneWidget);
      expect(repo.countOf('setActive'), 0);
    });
  });
}
