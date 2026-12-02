import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/dashboard/data/dashboard_repository.dart';
import 'package:hanio_app/features/dashboard/logic/dashboard_cubit.dart';
import 'package:hanio_app/features/dashboard/logic/kpi_layout.dart';
import 'package:hanio_app/features/dashboard/presentation/widgets/kpi/kpi_board.dart';
import 'package:hanio_app/features/dashboard/presentation/widgets/kpi/kpi_catalog.dart';

import 'kpi_sample_data.dart';
import '../../support/l10n_app.dart';

class _FakeRepo implements DashboardRepository {
  _FakeRepo({this.remote});

  List? remote;
  List? cache;
  final saved = <List<KpiSlot>>[];
  final metricCalls = <(List<String>, String)>[];

  @override
  Future<Map<String, dynamic>> metrics(List<String> keys,
      {required String period}) async {
    metricCalls.add((keys, period));
    return {
      for (final k in keys)
        if (kSampleMetrics.containsKey(k)) k: kSampleMetrics[k]
    };
  }

  @override
  Future<List?> layout() async => remote;

  @override
  Future<void> saveLayout(List<KpiSlot> slots) async => saved.add(slots);

  @override
  Future<List?> cachedLayout() async => cache;

  @override
  Future<void> cacheLayout(List<KpiSlot> slots) async =>
      cache = [for (final s in slots) s.toJson()];

  @override
  Future<List> rates() async => const [];
}

Future<DashboardCubit> _loaded(_FakeRepo repo) async {
  final c = DashboardCubit(repo, allowedSizes: kKpiSizes, autoLoad: false);
  await c.load();
  return c;
}

void main() {
  test('kayitli duzen yoksa varsayilan duzen + header metrikleri cekilir',
      () async {
    final repo = _FakeRepo();
    final c = await _loaded(repo);
    expect(c.state.layout, kDefaultKpiLayout);
    expect(c.state.status, DashboardStatus.loaded);
    final keys = repo.metricCalls.single.$1;
    for (final k in [
      ...kHeaderKpiKeys,
      ...kDefaultKpiLayout.map((s) => s.id)
    ]) {
      expect(keys, contains(k));
    }
    expect(keys.toSet().length, keys.length, reason: 'anahtarlar tekil');
    await c.close();
  });

  test('sunucu duzeni dogrulanarak kullanilir', () async {
    final repo = _FakeRepo(remote: [
      {'id': 'stock.critical', 'size': 'L'},
      {'id': 'yok.boyle', 'size': 'S'},
      {'id': 'stock.critical', 'size': 'S'},
    ]);
    final c = await _loaded(repo);
    expect(c.state.layout, const [KpiSlot('stock.critical', KpiSize.l)]);
    await c.close();
  });

  test('donem degisince tum metrikler yeni donemle yeniden cekilir', () async {
    final repo = _FakeRepo();
    final c = await _loaded(repo);
    c.setPeriod('year');
    await Future<void>.delayed(Duration.zero);
    expect(repo.metricCalls.last.$2, 'year');
    expect(c.state.period, 'year');
    await c.close();
  });

  test('ekleme tekil, eksik metrik cekilir, degisiklik tek istekle kaydedilir',
      () async {
    final repo = _FakeRepo();
    final c = await _loaded(repo);
    c.setEditing(true);
    c.addCard(const KpiSlot('field.heatmap', KpiSize.l));
    c.addCard(const KpiSlot('field.heatmap', KpiSize.w));
    c.removeCard('sales.recent');
    c.cycleSize('sales.revenue');
    await Future<void>.delayed(Duration.zero);
    expect(c.state.layout.where((s) => s.id == 'field.heatmap').length, 1);
    expect(c.state.metric('field.heatmap'), isNotNull);
    expect(repo.metricCalls.last.$1, ['field.heatmap']);
    expect(repo.saved, isEmpty, reason: 'kayit gecikmeli (debounce)');
    c.setEditing(false);
    await Future<void>.delayed(Duration.zero);
    expect(repo.saved.length, 1);
    final saved = repo.saved.single;
    expect(saved.any((s) => s.id == 'sales.recent'), isFalse);
    expect(saved.firstWhere((s) => s.id == 'sales.revenue').size, KpiSize.s);
    expect(repo.cache, isNotNull);
    await c.close();
  });

  testWidgets('pano: duzenle modunda kaldir ve boyut dugmeleri calisir',
      (tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeRepo(remote: [
      {'id': 'sales.revenue', 'size': 'W'},
      {'id': 'finance.overdue', 'size': 'S'},
    ]);
    final cubit =
        DashboardCubit(repo, allowedSizes: kKpiSizes, autoLoad: false);
    await tester.runAsync(cubit.load);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      locale: testLocale,
      supportedLocales: const [testLocale],
      theme: AppTheme.light(),
      home: Scaffold(
        body: BlocProvider.value(
          value: cubit,
          child: const SingleChildScrollView(
              padding: EdgeInsets.all(15), child: KpiBoard()),
        ),
      ),
    ));
    await tester.pump();
    expect(find.text('CİRO'), findsOneWidget);
    expect(find.text('GECİKMİŞ ALACAK'), findsOneWidget);

    await tester.tap(find.text('Düzenle'));
    await tester.pump();
    expect(find.text('Kart ekle'), findsOneWidget);

    await tester.tap(find.byTooltip('Gecikmiş alacak kartını kaldır'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(cubit.state.layout.map((s) => s.id), ['sales.revenue']);

    // Kaldirma "Geri al" ile geri alinir.
    await tester.pump(const Duration(seconds: 1)); // SnackBar girisi
    await tester.tap(find.text('Geri al'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(cubit.state.layout.map((s) => s.id),
        ['sales.revenue', 'finance.overdue']);
    cubit.removeCard('finance.overdue');
    await tester.pumpAndSettle();
    expect(cubit.state.layout.map((s) => s.id), ['sales.revenue']);

    await tester.tap(find.byTooltip('Boyutu değiştir (şu an Geniş)'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(cubit.state.layout.single.size, KpiSize.s);

    await tester.tap(find.text('Bitti'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(repo.saved.last, const [KpiSlot('sales.revenue', KpiSize.s)]);
    expect(tester.takeException(), isNull);
    await cubit.close();
  });
}
