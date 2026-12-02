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
        {'id': 'o1', 'customer_id': 'c1', 'customer_name': 'Yildiz Yapi'},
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

    test('satirda musteri adi yoksa ad haritasi bos kalir', () async {
      final repo = MockOrderRepository(orders: [
        {'id': 'o1'},
      ]);
      final cubit = OrderListCubit(repo);
      await _settle();

      expect(cubit.state.status, OrderListStatus.loaded);
      expect(cubit.state.names, isEmpty);
      await cubit.close();
    });

    test('yeniden yuklemede ayri partner listesi istenmez', () async {
      final repo = MockOrderRepository(orders: [
        {'id': 'o1'}
      ]);
      final cubit = OrderListCubit(repo);
      await _settle();
      await cubit.load();

      expect(repo.countOf('list'), 2);
      expect(repo.countOf('searchPartners'), 0);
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
        20,
        ''
      ]);
      await cubit.close();
    });

    test('setQuery aramayi q olarak iletir, sayfayi 1\'e alir', () async {
      final repo = MockOrderRepository(total: 100);
      final cubit = OrderListCubit(repo);
      await _settle();
      cubit.setPage(2);
      await _settle();

      cubit.setQuery('yildiz');
      await _settle();
      expect(cubit.state.page, 1);
      expect(cubit.state.filter.query, 'yildiz');
      expect(repo.calls['list']![10], 'yildiz');

      // Ayni metin tekrar: istek yok.
      final n = repo.countOf('list');
      cubit.setQuery(' yildiz ');
      await _settle();
      expect(repo.countOf('list'), n);
      await cubit.close();
    });

    test('filtre isActive: arama kutusu ve cipler sayilir', () {
      expect(const OrderFilter().isActive, isFalse);
      expect(const OrderFilter(query: '  ').isActive, isFalse);
      expect(const OrderFilter(query: 'a').isActive, isTrue);
      expect(const OrderFilter(status: 'draft').isActive, isTrue);
      expect(const OrderFilter(customerId: 'c1').isActive, isTrue);
      expect(const OrderFilter(customerId: 'c1').advancedCount, 1);
    });

    test('withCustomer id ile adi birlikte yazar, null ikisini de kaldirir',
        () {
      const f = OrderFilter(status: 'draft');
      final w = f.withCustomer('c1', name: 'Yildiz');
      expect(w.customerId, 'c1');
      expect(w.customerName, 'Yildiz');
      expect(w.status, 'draft');
      final c = w.withCustomer(null, name: 'x');
      expect(c.customerId, isNull);
      expect(c.customerName, isNull);
    });

    test('clearAll tum filtreleri ve aramayi kaldirir', () async {
      final repo = MockOrderRepository();
      final cubit = OrderListCubit(repo);
      await _settle();
      cubit.applyFilter(
          const OrderFilter(status: 'draft', query: 'abc', customerId: 'c1'));
      await _settle();
      cubit.clearAll();
      await _settle();
      expect(cubit.state.filter, const OrderFilter());
      expect(repo.calls['list']![10], '');
      await cubit.close();
    });

    test('rota ile verilen musteri: filtreli acilir, adi listeden cozulur',
        () async {
      final repo = MockOrderRepository(orders: [
        {'id': 'o1', 'customer_id': 'c9', 'customer_name': 'Kaya Insaat'},
      ]);
      final cubit = OrderListCubit(repo, customerId: 'c9');
      await _settle();
      expect(repo.calls['list']![3], 'c9');
      expect(cubit.state.filter.customerId, 'c9');
      expect(cubit.state.filter.customerName, 'Kaya Insaat');
      expect(repo.countOf('customerDetail'), 0);
      await cubit.close();
    });

    test('musteri adi listede yoksa sunucudan cozulur; hata adsiz birakir',
        () async {
      final repo = MockOrderRepository(partners: [
        {'id': 'c9', 'name': 'Kaya Insaat'}
      ])
        ..failOn.add('partnerNames');
      final cubit = OrderListCubit(repo, customerId: 'c9');
      await _settle();
      expect(cubit.state.filter.customerName, 'Kaya Insaat');
      expect(repo.countOf('customerDetail'), 1);
      await cubit.close();

      final repo2 = MockOrderRepository()
        ..failOn.addAll({'partnerNames', 'customerDetail'});
      final cubit2 = OrderListCubit(repo2, customerId: 'c9');
      await _settle();
      expect(cubit2.state.status, OrderListStatus.loaded);
      expect(cubit2.state.filter.customerId, 'c9');
      expect(cubit2.state.filter.customerName, isNull);
      await cubit2.close();
    });

    test('bos musteri parametresi filtre saymaz', () async {
      final repo = MockOrderRepository();
      final cubit = OrderListCubit(repo, customerId: ' ');
      await _settle();
      expect(cubit.state.filter.customerId, isNull);
      expect(repo.calls['list']![3], isNull);
      await cubit.close();
    });

    test('eski yanit yeni aramanin ustune yazilmaz', () async {
      final repo = MockOrderRepository(orders: [
        {'id': 'o1'}
      ]);
      final cubit = OrderListCubit(repo);
      await _settle();
      // Iki arama pes pese: yalniz sonuncusu listeye yazilir.
      cubit.setQuery('a');
      cubit.setQuery('ab');
      await _settle();
      expect(cubit.state.filter.query, 'ab');
      expect(cubit.state.status, OrderListStatus.loaded);
      expect(repo.calls['list']![10], 'ab');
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

    test('deleteQuotes silip listeyi yeniler; hata mesaj doner', () async {
      final repo = MockOrderRepository();
      final cubit = OrderListCubit(repo);
      await _settle();
      final before = repo.countOf('list');

      expect(await cubit.deleteQuotes(['o1', 'o2']), isNull);
      expect(repo.calls['deleteQuotes'], [
        ['o1', 'o2']
      ]);
      expect(repo.countOf('list'), before + 1);

      repo.failOn.add('deleteQuotes');
      expect(await cubit.deleteQuotes(['o3']), isNotNull);
      expect(repo.countOf('list'), before + 1);
      await cubit.close();
    });
  });
}
