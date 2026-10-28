import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/logic/order_list_cubit.dart';

import 'mock_order_repository.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('OrderFilter', () {
    test('advancedCount hizli cipleri (durum/odeme) saymaz', () {
      const f = OrderFilter(status: 'draft', paymentStatus: 'paid');
      expect(f.advancedCount, 0);
    });

    test('advancedCount gelismis filtrelerin hepsini sayar', () {
      const f = OrderFilter(
        deliveryStatus: 'partial',
        customerId: 'c1',
        dateFrom: '2026-01-01',
        dateTo: '2026-12-31',
        minTotal: 10,
        maxTotal: 100,
      );
      expect(f.advancedCount, 6);
    });

    test('copyWith verilmeyen alanlari korur, null verilen alani temizler', () {
      const f =
          OrderFilter(customerId: 'c1', minTotal: 5, dateFrom: '2026-01-01');
      final kept = f.copyWith(status: 'confirmed');
      expect(kept.customerId, 'c1');
      expect(kept.minTotal, 5);
      expect(kept.status, 'confirmed');

      final cleared = f.copyWith(customerId: null, minTotal: null);
      expect(cleared.customerId, isNull);
      expect(cleared.minTotal, isNull);
      expect(cleared.dateFrom, '2026-01-01');
    });

    test('ayni degerli filtreler esittir (Equatable)', () {
      expect(const OrderFilter(status: 'draft', minTotal: 1),
          const OrderFilter(status: 'draft', minTotal: 1));
      expect(
          const OrderFilter(status: 'draft') ==
              const OrderFilter(status: 'paid'),
          isFalse);
    });
  });

  group('OrderListState', () {
    test('totalPages: toplam 0 iken 1, aksi halde yukari yuvarlanir', () {
      expect(const OrderListState().totalPages, 1);
      expect(const OrderListState(total: 20).totalPages, 1);
      expect(const OrderListState(total: 21).totalPages, 2);
      expect(const OrderListState(total: 45, pageSize: 10).totalPages, 5);
    });
  });

  group('OrderListCubit', () {
    test('acilista listeyi ve musteri adlarini yukler', () async {
      final repo = MockOrderRepository(orders: [
        {'id': 'o1', 'customer_id': 'c1'},
      ], total: 1);
      final cubit = OrderListCubit(repo);
      await _settle();

      expect(cubit.state.status, OrderListStatus.loaded);
      expect(cubit.state.items.single['id'], 'o1');
      expect(cubit.state.total, 1);
      expect(cubit.state.names, {'c1': 'Yildiz Yapi'});
      await cubit.close();
    });

    test('liste hatasi error durumuna ve okunabilir mesaja doner', () async {
      final repo = MockOrderRepository()..failOn.add('list');
      final cubit = OrderListCubit(repo);
      await _settle();

      expect(cubit.state.status, OrderListStatus.error);
      expect(cubit.state.error, isNotEmpty);
      await cubit.close();
    });

    test('musteri adlari alinamazsa liste yine yuklenir', () async {
      final repo = MockOrderRepository(orders: [
        {'id': 'o1'},
      ])
        ..failOn.add('partnerNames');
      final cubit = OrderListCubit(repo);
      await _settle();

      expect(cubit.state.status, OrderListStatus.loaded);
      expect(cubit.state.names, isEmpty);
      await cubit.close();
    });

    test('musteri adlari bir kez alinir, yeniden yuklemede tekrar istenmez',
        () async {
      final repo = MockOrderRepository(orders: [
        {'id': 'o1'}
      ]);
      final cubit = OrderListCubit(repo);
      await _settle();
      await cubit.load();

      expect(repo.countOf('list'), 2);
      expect(repo.countOf('partnerNames'), 1);
      await cubit.close();
    });

    test(
        'applyFilter tum filtre alanlarini repository\'ye iletir ve sayfayi 1\'e alir',
        () async {
      final repo = MockOrderRepository(total: 100);
      final cubit = OrderListCubit(repo);
      await _settle();
      cubit.setPage(3);
      await _settle();
      expect(cubit.state.page, 3);

      cubit.applyFilter(const OrderFilter(
        status: 'draft',
        paymentStatus: 'unpaid',
        deliveryStatus: 'pending',
        customerId: 'c1',
        dateFrom: '2026-01-01',
        dateTo: '2026-02-01',
        minTotal: 10,
        maxTotal: 500,
      ));
      await _settle();

      expect(cubit.state.page, 1);
      expect(repo.calls['list'], [
        'draft',
        'unpaid',
        'pending',
        'c1',
        '2026-01-01',
        '2026-02-01',
        10.0,
        500.0,
        1,
        20
      ]);
      await cubit.close();
    });

    test('setStatus ve setPayment filtreyi gunceller, digerlerini korur',
        () async {
      final repo = MockOrderRepository();
      final cubit = OrderListCubit(repo);
      await _settle();

      cubit.applyFilter(const OrderFilter(customerId: 'c1'));
      await _settle();
      cubit.setStatus('confirmed');
      await _settle();
      cubit.setPayment('paid');
      await _settle();

      expect(cubit.state.filterStatus, 'confirmed');
      expect(cubit.state.filterPayment, 'paid');
      expect(cubit.state.filter.customerId, 'c1');
      expect(repo.calls['list']![0], 'confirmed');
      expect(repo.calls['list']![1], 'paid');
      await cubit.close();
    });

    test('setPage sinir disi ya da ayni sayfada istek atmaz', () async {
      final repo = MockOrderRepository(total: 40); // 2 sayfa
      final cubit = OrderListCubit(repo);
      await _settle();
      final before = repo.countOf('list');

      cubit.setPage(0);
      cubit.setPage(3);
      cubit.setPage(1);
      await _settle();
      expect(repo.countOf('list'), before);

      cubit.setPage(2);
      await _settle();
      expect(repo.countOf('list'), before + 1);
      expect(repo.calls['list']![8], 2); // page
      await cubit.close();
    });
  });
}
