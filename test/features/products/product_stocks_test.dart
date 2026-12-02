import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/products/data/product_repository.dart';
import 'package:hanio_app/features/products/logic/product_detail_cubit.dart';
import 'package:hanio_app/features/products/presentation/widgets/product_stocks_table.dart';
import '../../support/l10n_app.dart';

/// Yalniz detay + depo stoklarini taklit eden [ProductRepository].
class _MockProductRepository implements ProductRepository {
  _MockProductRepository({this.stockList = const [], this.failStocks = false});
  final List<Map<String, dynamic>> stockList;
  final bool failStocks;

  @override
  Future<Map<String, dynamic>> detail(String id) async =>
      {'id': id, 'name': 'Karo'};

  @override
  Future<List<Map<String, dynamic>>> stocks(String id) async {
    if (failStocks) throw Exception('mock hata');
    return stockList;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('mock: ${invocation.memberName}');
}

Map<String, dynamic> _row(String id, String name, num q, {num reserved = 0}) =>
    {
      'warehouse_id': id,
      'warehouse_name': name,
      'quantity': q,
      'reserved_quantity': reserved,
      'available_quantity': q - reserved,
    };

Future<void> _pump(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: testLocalizationsDelegates,
      locale: testLocale,
      supportedLocales: const [testLocale],
      home: Scaffold(body: child),
    ));

void main() {
  group('ProductDetailCubit', () {
    test('urunle birlikte depo stoklari yuklenir', () async {
      final cubit = ProductDetailCubit(
          _MockProductRepository(stockList: [_row('w1', 'Merkez', 5)]), 'p1');
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, ProductDetailStatus.loaded);
      expect(cubit.state.stocks.single['warehouse_name'], 'Merkez');
      await cubit.close();
    });

    test('depo stoklari alinamazsa urun yine acilir', () async {
      final cubit =
          ProductDetailCubit(_MockProductRepository(failStocks: true), 'p1');
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, ProductDetailStatus.loaded);
      expect(cubit.state.stocks, isEmpty);
      await cubit.close();
    });
  });

  group('ProductStocksTable', () {
    testWidgets(
        'depo satirlari ve toplam; rezerve yoksa rezerve sutunlari gizli',
        (tester) async {
      await _pump(
        tester,
        ProductStocksTable(unit: 'adet', stocks: [
          _row('w1', 'Merkez Depo', 52),
          _row('w2', 'Anadolu Şube', 23)
        ]),
      );

      expect(find.text('Merkez Depo'), findsOneWidget);
      expect(find.text('Anadolu Şube'), findsOneWidget);
      expect(find.text('MİKTAR (ADET)'), findsOneWidget);
      expect(find.text('Toplam'), findsOneWidget);
      expect(find.text('75'), findsOneWidget);
      expect(find.text('REZERVE'), findsNothing);
    });

    testWidgets(
        'rezerve varsa rezerve ve kullanilabilir sutunlari ve toplamlari',
        (tester) async {
      await _pump(
        tester,
        ProductStocksTable(stocks: [
          _row('w1', 'Merkez', 10, reserved: 4),
          _row('w2', 'Sube', 6)
        ]),
      );

      expect(find.text('REZERVE'), findsOneWidget);
      expect(find.text('KULLANILABİLİR'), findsOneWidget);
      expect(find.text('16'), findsOneWidget); // toplam miktar
      expect(find.text('12'), findsOneWidget); // toplam kullanilabilir
    });

    testWidgets('min seviyenin altindaki depoda uyari ikonu', (tester) async {
      await _pump(
        tester,
        ProductStocksTable(
            minLevel: 10,
            stocks: [_row('w1', 'Merkez', 52), _row('w2', 'Sube', 3)]),
      );

      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    });

    testWidgets('hicbir depoda yoksa bilgi mesaji', (tester) async {
      await _pump(tester, const ProductStocksTable(stocks: []));
      expect(find.text('Bu ürün henüz hiçbir depoda yok.'), findsOneWidget);
    });
  });
}
