import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/warehouses/data/stock_history.dart';
import 'package:hanio_app/features/warehouses/logic/warehouse_report_cubit.dart';
import 'package:hanio_app/features/warehouses/presentation/widgets/stock_report_card.dart';

import '../../support/l10n_app.dart';
import 'mock_warehouse_repository.dart';

Future<WarehouseReportCubit> _pump(
    WidgetTester tester, MockWarehouseRepository repo) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final cubit = WarehouseReportCubit(repo, 'w1');
  addTearDown(cubit.close);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    locale: testLocale,
    supportedLocales: const [testLocale],
    localizationsDelegates: testLocalizationsDelegates,
    home: Scaffold(
      body: SingleChildScrollView(
        child: BlocProvider.value(value: cubit, child: const StockReportCard()),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return cubit;
}

void main() {
  testWidgets('grafik, lejant (ad + guncel miktar) ve varsayilan bilgi notu',
      (tester) async {
    await _pump(
        tester,
        MockWarehouseRepository(
            histories: {StockGroup.product: sampleHistory(7)}));

    expect(find.byType(StockLineChart), findsOneWidget);
    expect(find.text('Seri 0'), findsOneWidget);
    expect(find.text('70'), findsOneWidget);
    expect(find.text('Seri 5'), findsNothing); // ilk 5 disinda
    expect(
        find.textContaining('En yüksek stoklu 5 ürün gösteriliyor · toplam 7'),
        findsOneWidget);
  });

  testWidgets('Kategori cipi kategori gruplamasini yukler', (tester) async {
    final repo = MockWarehouseRepository(histories: {
      StockGroup.product: sampleHistory(2),
      StockGroup.category: sampleHistory(1, prefix: 'c'),
    });
    final cubit = await _pump(tester, repo);

    await tester.tap(find.text('Kategori'));
    await tester.pumpAndSettle();
    expect(cubit.state.group, StockGroup.category);
    expect(repo.calls['stockHistory']![1], StockGroup.category);
  });

  testWidgets('filtre penceresinde secim yapilip uygulanir', (tester) async {
    final cubit = await _pump(
        tester,
        MockWarehouseRepository(
            histories: {StockGroup.product: sampleHistory(6)}));

    await tester.tap(find.text('Filtrele'));
    await tester.pumpAndSettle();
    expect(find.text('Ürün seç'), findsOneWidget);
    expect(find.text('5/8'), findsOneWidget);

    await tester.tap(find.widgetWithText(CheckboxListTile, 'Seri 0'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Seri 5'));
    await tester.pump();
    await tester.tap(find.text('Uygula'));
    await tester.pumpAndSettle();

    expect(cubit.state.selected, {'p1', 'p2', 'p3', 'p4', 'p5'});
    expect(find.text('Filtrele (5)'), findsOneWidget);
  });

  testWidgets('hareket yoksa bos durum mesaji', (tester) async {
    await _pump(tester, MockWarehouseRepository());
    expect(find.text('Bu dönemde stok hareketi yok'), findsOneWidget);
    expect(find.byType(StockLineChart), findsNothing);
  });
}
