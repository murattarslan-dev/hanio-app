import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/warehouses/logic/warehouse_detail_cubit.dart';
import 'package:hanio_app/features/warehouses/presentation/widgets/warehouse_movements_card.dart';
import 'package:hanio_app/features/warehouses/presentation/widgets/warehouse_stocks_card.dart';

import '../../support/l10n_app.dart';
import 'mock_warehouse_repository.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

Map<String, dynamic> _stock(String id, String name, num qty,
        {num min = 0,
        num reserved = 0,
        String? sku,
        String? category,
        String? brand}) =>
    {
      'product_id': id,
      'product_name': name,
      'product_sku': sku,
      'category': category,
      'brand': brand,
      'unit': 'adet',
      'quantity': qty,
      'reserved': reserved,
      'available': qty - reserved,
      'min_stock_level': min,
    };

Future<void> _pump(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ));

void main() {
  group('WarehouseDetailCubit', () {
    test('depo, stoklar ve son hareketler yuklenir', () async {
      final repo = MockWarehouseRepository(
        stockList: [_stock('p1', 'Karo', 5)],
        movementList: [
          {'id': 'm1', 'type': 'in', 'product_id': 'p1', 'quantity': 5},
        ],
      );
      final cubit = WarehouseDetailCubit(repo, 'w1');
      await _settle();

      expect(cubit.state.status, WarehouseDetailStatus.loaded);
      expect(cubit.state.stocks.single['product_name'], 'Karo');
      expect(cubit.state.movements.single['id'], 'm1');
      expect(repo.calls['movements'], ['w1', 8]);
      await cubit.close();
    });

    test('SKT ozeti, stok degeri ve pasife alma', () async {
      final repo = MockWarehouseRepository(stockList: [
        {..._stock('p1', 'Karo', 5), 'stock_value': 250},
        {..._stock('p2', 'Serum', 2), 'stock_value': 100.5},
      ])
        ..expiring = (total: 4, expired: 1);
      final cubit = WarehouseDetailCubit(repo, 'w1');
      await _settle();
      expect(cubit.state.expiring, 4);
      expect(cubit.state.expired, 1);
      expect(cubit.state.stockValue, 350.5);
      expect(cubit.state.active, isTrue);

      expect(await cubit.setActive(false), isNull);
      expect(repo.countOf('deactivate'), 1);
      expect(cubit.state.active, isFalse);

      repo.failOn.add('activate');
      expect(await cubit.setActive(true), isNotNull);
      await cubit.close();
    });

    test('urun adlari stok satirlarindaki adlarla tamamlanir', () async {
      final repo = MockWarehouseRepository(
        names: {'p0': 'Eski Liste'},
        stockList: [_stock('p9', 'Listede Olmayan', 1)],
      );
      final cubit = WarehouseDetailCubit(repo, 'w1');
      await _settle();

      expect(cubit.state.names, {'p0': 'Eski Liste', 'p9': 'Listede Olmayan'});
      await cubit.close();
    });

    test('hareketler alinamazsa detay yine acilir', () async {
      final repo = MockWarehouseRepository(stockList: [_stock('p1', 'Karo', 5)])
        ..failOn.add('movements');
      final cubit = WarehouseDetailCubit(repo, 'w1');
      await _settle();

      expect(cubit.state.status, WarehouseDetailStatus.loaded);
      expect(cubit.state.movements, isEmpty);
      await cubit.close();
    });

    test('stoklar alinamazsa error durumu', () async {
      final repo = MockWarehouseRepository()..failOn.add('stocks');
      final cubit = WarehouseDetailCubit(repo, 'w1');
      await _settle();

      expect(cubit.state.status, WarehouseDetailStatus.error);
      await cubit.close();
    });
  });

  group('yardimcilar', () {
    test('isLowStock: min tanimliysa ve miktar min ve altindaysa', () {
      expect(isLowStock(_stock('a', 'A', 5, min: 10)), isTrue);
      expect(isLowStock(_stock('a', 'A', 10, min: 10)), isTrue);
      expect(isLowStock(_stock('a', 'A', 11, min: 10)), isFalse);
      expect(isLowStock(_stock('a', 'A', -3)), isFalse); // min tanimsiz
    });

    test('movementSign: transferde depoya gore yon', () {
      expect(movementSign({'type': 'in'}, 'w1'), '+');
      expect(movementSign({'type': 'out'}, 'w1'), '-');
      expect(movementSign({'type': 'adjustment'}, 'w1'), '=');
      expect(
          movementSign({
            'type': 'transfer',
            'from_warehouse_id': 'w1',
            'to_warehouse_id': 'w2'
          }, 'w1'),
          '-');
      expect(
          movementSign({
            'type': 'transfer',
            'from_warehouse_id': 'w2',
            'to_warehouse_id': 'w1'
          }, 'w1'),
          '+');
    });
  });

  group('WarehouseStocksCard', () {
    final stocks = [
      _stock('p1', 'Seramik Karo', 52,
          sku: 'KR-1', category: 'Seramik', brand: 'Ege'),
      _stock('p2', 'Derz Dolgu', 4, min: 10, category: 'Kimyasal'),
      _stock('p3', 'Silikon', 30, reserved: 5),
      _stock('p4', 'Fayans', 8),
      _stock('p5', 'Granit', 9),
      _stock('p6', 'Yapistirici', 7),
    ];

    testWidgets('urun bilgileri, kritik stok ve rezerve gosterilir',
        (tester) async {
      await _pump(
          tester, WarehouseStocksCard(warehouseId: 'w1', stocks: stocks));

      expect(find.text('Seramik Karo'), findsOneWidget);
      expect(find.text('KR-1 · Seramik · Ege'), findsOneWidget);
      expect(find.text('Kritik · min 10'), findsOneWidget);
      expect(find.text('Rezerve 5'), findsOneWidget);
      expect(find.text('Kullanılabilir 25'), findsOneWidget);
      expect(find.text('Kritik stok (1)'), findsOneWidget);
    });

    testWidgets('arama ad/kategori/markaya gore suzer', (tester) async {
      await _pump(
          tester, WarehouseStocksCard(warehouseId: 'w1', stocks: stocks));

      await tester.enterText(find.byType(TextField), 'kimya');
      await tester.pump();
      expect(find.text('Derz Dolgu'), findsOneWidget);
      expect(find.text('Seramik Karo'), findsNothing);

      await tester.enterText(find.byType(TextField), 'yok-boyle-urun');
      await tester.pump();
      expect(find.text('Aramaya uyan ürün yok'), findsOneWidget);
    });

    testWidgets('takipli urunde parti sayisi ve en yakin SKT gosterilir',
        (tester) async {
      final soon = DateTime.now().add(const Duration(days: 12));
      String two(int n) => n.toString().padLeft(2, '0');
      await _pump(
          tester,
          WarehouseStocksCard(warehouseId: 'w1', stocks: [
            {
              ..._stock('p7', 'Serum', 12),
              'tracking': 'lot',
              'lot_count': 3,
              'next_expiry': '${soon.year}-${two(soon.month)}-${two(soon.day)}',
            },
          ]));
      expect(find.text('3 parti'), findsOneWidget);
      expect(find.textContaining('12 gün kaldı'), findsOneWidget);
    });

    testWidgets('kritik stok cipi yalniz kritik urunleri gosterir',
        (tester) async {
      await _pump(
          tester, WarehouseStocksCard(warehouseId: 'w1', stocks: stocks));

      await tester.tap(find.text('Kritik stok (1)'));
      await tester.pump();
      expect(find.text('Derz Dolgu'), findsOneWidget);
      expect(find.text('Silikon'), findsNothing);
    });

    testWidgets('bos depoda yonlendirici mesaj', (tester) async {
      await _pump(
          tester, const WarehouseStocksCard(warehouseId: 'w1', stocks: []));
      expect(find.textContaining('henüz ürün yok'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });
  });

  group('WarehouseMovementsCard', () {
    testWidgets('hareketler isaretli miktar ve urun adiyla listelenir',
        (tester) async {
      var seeAll = 0;
      await _pump(
        tester,
        WarehouseMovementsCard(
          warehouseId: 'w1',
          names: const {'p1': 'Karo'},
          onSeeAll: () => seeAll++,
          movements: const [
            {
              'type': 'in',
              'product_id': 'p1',
              'quantity': 12,
              'occurred_at': '2026-10-03T10:00:00Z'
            },
            {
              'type': 'transfer',
              'product_id': 'p1',
              'quantity': 4,
              'from_warehouse_id': 'w1',
              'to_warehouse_id': 'w2'
            },
          ],
        ),
      );

      expect(find.text('+12'), findsOneWidget);
      expect(find.text('-4'), findsOneWidget);
      expect(find.text('Giriş · 03.10.2026'), findsOneWidget);
      await tester.tap(find.text('Tümü'));
      expect(seeAll, 1);
    });
  });
}
