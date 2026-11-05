import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/logic/order_detail_cubit.dart';

import 'mock_order_repository.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('OrderDetailCubit', () {
    test('siparisi ve musteri adini yukler', () async {
      final repo =
          MockOrderRepository(order: {'customer_id': 'c1', 'status': 'draft'});
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();

      expect(cubit.state.status, OrderDetailStatus.loaded);
      expect(cubit.state.order['id'], 'o1');
      expect(cubit.state.customerName, 'Yildiz Yapi');
      expect(repo.calls['detail'], ['o1']);
      await cubit.close();
    });

    test('musteri listede yoksa ad bos kalir', () async {
      final repo = MockOrderRepository(order: {'customer_id': 'bilinmeyen'});
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();

      expect(cubit.state.status, OrderDetailStatus.loaded);
      expect(cubit.state.customerName, '');
      await cubit.close();
    });

    test('siparisteki customer_name varsa partner istenmez', () async {
      final repo = MockOrderRepository(
          order: {'customer_id': 'c1', 'customer_name': 'Kayitli Ad'});
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();

      expect(cubit.state.customerName, 'Kayitli Ad');
      expect(repo.countOf('customerDetail'), 0);
      await cubit.close();
    });

    test('sessiz yenileme yuklu veriyi spinner\'a cevirmez', () async {
      final repo = MockOrderRepository(order: {'status': 'draft'});
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();
      final seen = <OrderDetailStatus>[];
      final sub = cubit.stream.listen((s) => seen.add(s.status));
      await cubit.load(silent: true);
      await sub.cancel();
      expect(seen, isNot(contains(OrderDetailStatus.loading)));
      await cubit.close();
    });

    test('musteri adlari alinamazsa detay yine yuklenir', () async {
      final repo = MockOrderRepository(order: {'customer_id': 'c1'})
        ..failOn.add('customerDetail');
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();

      expect(cubit.state.status, OrderDetailStatus.loaded);
      expect(cubit.state.customerName, '');
      await cubit.close();
    });

    test('detay hatasi error durumuna doner', () async {
      final repo = MockOrderRepository()..failOn.add('detail');
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();

      expect(cubit.state.status, OrderDetailStatus.error);
      expect(cubit.state.error, isNotEmpty);
      await cubit.close();
    });

    test('setStatus basarili: durumu gonderir ve detayi yeniden yukler',
        () async {
      final repo = MockOrderRepository(order: {'status': 'draft'});
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();

      final err = await cubit.setStatus('confirmed');
      expect(err, isNull);
      expect(repo.calls['setStatus'], ['o1', 'confirmed']);
      expect(repo.countOf('detail'), 2);
      await cubit.close();
    });

    test('setStatus hatasi mesaj dondurur, detay yeniden yuklenmez', () async {
      final repo = MockOrderRepository()..failOn.add('setStatus');
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();

      final err = await cubit.setStatus('confirmed');
      expect(err, isNotNull);
      expect(repo.countOf('detail'), 1);
      await cubit.close();
    });

    test('deliver kalemleri ve tarihi iletir', () async {
      final repo = MockOrderRepository();
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();
      final at = DateTime(2026, 10, 11);
      final lines = [
        {'order_item_id': 'i1', 'quantity': 3},
      ];

      final err = await cubit.deliver(lines, deliveredAt: at);
      expect(err, isNull);
      expect(repo.calls['deliver'], ['o1', lines, at]);
      expect(repo.countOf('detail'), 2);
      await cubit.close();
    });
  });
}
