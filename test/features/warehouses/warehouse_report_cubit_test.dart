import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/warehouses/data/stock_history.dart';
import 'package:hanio_app/features/warehouses/logic/warehouse_report_cubit.dart';

import 'mock_warehouse_repository.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('WarehouseReportCubit', () {
    test('acilista urun bazinda son 90 gunu yukler', () async {
      final repo = MockWarehouseRepository(
          histories: {StockGroup.product: sampleHistory(3)});
      final cubit = WarehouseReportCubit(repo, 'w1');
      await _settle();

      expect(cubit.state.status, WarehouseReportStatus.loaded);
      expect(repo.calls['stockHistory'],
          ['w1', StockGroup.product, StockRange.d90]);
      expect(cubit.state.visible.map((s) => s.key), ['p0', 'p1', 'p2']);
      await cubit.close();
    });

    test('filtre yokken en yuksek stoklu 5 seri gosterilir', () async {
      final repo = MockWarehouseRepository(
          histories: {StockGroup.product: sampleHistory(9)});
      final cubit = WarehouseReportCubit(repo, 'w1');
      await _settle();

      expect(cubit.state.visible.length, kDefaultReportSeries);
      expect(cubit.state.visible.first.key, 'p0');
      await cubit.close();
    });

    test('gruplama degisince secim sifirlanir ve yeni grup istenir', () async {
      final repo = MockWarehouseRepository(histories: {
        StockGroup.product: sampleHistory(4),
        StockGroup.category: sampleHistory(2, prefix: 'c'),
      });
      final cubit = WarehouseReportCubit(repo, 'w1');
      await _settle();
      cubit.setSelected({'p1'});
      expect(cubit.state.selected, {'p1'});

      cubit.setGroup(StockGroup.category);
      expect(cubit.state.selected, isNull);
      expect(cubit.state.slots, isEmpty);
      await _settle();

      expect(repo.calls['stockHistory']![1], StockGroup.category);
      expect(cubit.state.visible.map((s) => s.key), ['c0', 'c1']);
      await cubit.close();
    });

    test('ayni gruba/araliga gecis yeni istek atmaz', () async {
      final repo = MockWarehouseRepository(
          histories: {StockGroup.product: sampleHistory(2)});
      final cubit = WarehouseReportCubit(repo, 'w1');
      await _settle();
      cubit.setGroup(StockGroup.product);
      cubit.setRange(StockRange.d90);
      await _settle();

      expect(repo.countOf('stockHistory'), 1);
      await cubit.close();
    });

    test('aralik degisince secim korunur, yeni aralik istenir', () async {
      final repo = MockWarehouseRepository(
          histories: {StockGroup.product: sampleHistory(4)});
      final cubit = WarehouseReportCubit(repo, 'w1');
      await _settle();
      cubit.setSelected({'p2'});
      cubit.setRange(StockRange.y1);
      await _settle();

      expect(repo.calls['stockHistory']![2], StockRange.y1);
      expect(cubit.state.selected, {'p2'});
      expect(cubit.state.visible.single.key, 'p2');
      await cubit.close();
    });

    test('filtrede kalan serilerin rengi degismez, yeni seri bos yuvayi alir',
        () async {
      final repo = MockWarehouseRepository(
          histories: {StockGroup.product: sampleHistory(8)});
      final cubit = WarehouseReportCubit(repo, 'w1');
      await _settle();
      // Varsayilan: p0..p4 -> 0..4
      expect(cubit.state.colorIndexOf('p3'), 3);

      cubit.setSelected({'p1', 'p3'}); // p0, p2, p4 cikti
      expect(cubit.state.colorIndexOf('p1'), 1);
      expect(cubit.state.colorIndexOf('p3'), 3);

      cubit.setSelected({'p1', 'p3', 'p7'});
      expect(cubit.state.colorIndexOf('p7'), 0); // en dusuk bos yuva
      expect(cubit.state.colorIndexOf('p3'), 3);
      await cubit.close();
    });

    test('en fazla 8 seri secilebilir; bos secim varsayilana doner', () async {
      final repo = MockWarehouseRepository(
          histories: {StockGroup.product: sampleHistory(10)});
      final cubit = WarehouseReportCubit(repo, 'w1');
      await _settle();

      cubit.setSelected({for (var i = 0; i < 10; i++) 'p$i'});
      expect(cubit.state.selected!.length, kMaxReportSeries);
      expect(cubit.state.slots.values.toSet().length,
          kMaxReportSeries); // renkler tekil

      cubit.setSelected({});
      expect(cubit.state.selected, isNull);
      expect(cubit.state.visible.length, kDefaultReportSeries);
      await cubit.close();
    });

    test('rapor alinamazsa error durumu ve mesaj', () async {
      final repo = MockWarehouseRepository()..failOn.add('stockHistory');
      final cubit = WarehouseReportCubit(repo, 'w1');
      await _settle();

      expect(cubit.state.status, WarehouseReportStatus.error);
      expect(cubit.state.error, isNotEmpty);
      await cubit.close();
    });

    test('yeniden yuklemede onceki veri korunur (loading + eski grafik)',
        () async {
      final repo = MockWarehouseRepository(
          histories: {StockGroup.product: sampleHistory(2)});
      final cubit = WarehouseReportCubit(repo, 'w1');
      await _settle();

      final f = cubit.load();
      expect(cubit.state.status, WarehouseReportStatus.loading);
      expect(cubit.state.history.series, isNotEmpty);
      await f;
      await cubit.close();
    });
  });

  group('StockHistory', () {
    test('API yanitini ayristirir', () {
      final h = StockHistory.fromJson({
        'interval': 'month',
        'dates': ['2026-09-01', '2026-10-01', 'bozuk'],
        'series': [
          {
            'key': 'k',
            'label': 'Seramik',
            'values': [1, '2.5'],
            'current': 2.5
          },
          'gecersiz',
        ],
      });
      expect(h.interval, 'month');
      expect(h.dates, [DateTime(2026, 9, 1), DateTime(2026, 10, 1)]);
      expect(h.series.single.values, [1.0, 2.5]);
      expect(h.series.single.current, 2.5);
    });

    test('stockDateLabel: ayda "Ay YY", gun/haftada "G Ay"', () {
      expect(stockDateLabel(DateTime(2026, 10, 5), 'month'), 'Eki 26');
      expect(stockDateLabel(DateTime(2026, 10, 5), 'week'), '5 Eki');
      expect(stockDateLabel(DateTime(2026, 1, 31), 'day'), '31 Oca');
    });

    test('stockDateTooltip: gun/haftada dayText, ayda ay etiketi', () {
      expect(stockDateTooltip(DateTime(2026, 10, 5), 'day'), '05.10.2026');
      expect(stockDateTooltip(DateTime(2026, 10, 5), 'week'), '05.10.2026');
      expect(stockDateTooltip(DateTime(2026, 10, 1), 'month'), 'Eki 26');
    });
  });
}
