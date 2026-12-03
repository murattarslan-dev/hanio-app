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

    test('satis teklifinde musterinin diger acik teklifleri yuklenir',
        () async {
      final repo = MockOrderRepository(order: {
        'customer_id': 'c1',
        'direction': 'sale',
        'status': 'confirmed',
        'signed_at': '2026-11-01T10:00:00Z'
      })
        ..openQuoteList = [
          {
            'id': 'o1',
            'customer_id': 'c1',
            'direction': 'sale',
            'status': 'draft',
            'created_at': '2026-10-30T10:00:00Z'
          },
          {
            'id': 'o2',
            'customer_id': 'c1',
            'direction': 'sale',
            'status': 'draft',
            'created_at': '2026-10-30T11:00:00Z'
          },
          {
            // imzadan sonra acilmis yeni teklif: oneriye girmez
            'id': 'o3',
            'customer_id': 'c1',
            'direction': 'sale',
            'status': 'draft',
            'created_at': '2026-12-03T09:00:00Z'
          },
        ];
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();

      expect(repo.calls['openQuotes'], ['c1']);
      expect(cubit.state.otherQuotes.map((o) => o['id']), ['o2']);
      await cubit.close();
    });

    test('iptal edilmis ya da alis sipariste oneri istenmez', () async {
      for (final o in [
        {'customer_id': 'c1', 'direction': 'sale', 'status': 'cancelled'},
        {'customer_id': 'c1', 'direction': 'purchase', 'status': 'draft'},
      ]) {
        final repo = MockOrderRepository(order: o);
        final cubit = OrderDetailCubit(repo, 'o1');
        await _settle();
        expect(repo.countOf('openQuotes'), 0);
        expect(cubit.state.otherQuotes, isEmpty);
        await cubit.close();
      }
    });

    test('oneri yuklenemezse detay yine acilir', () async {
      final repo = MockOrderRepository(
          order: {'customer_id': 'c1', 'direction': 'sale', 'status': 'draft'})
        ..failOn.add('openQuotes');
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();
      expect(cubit.state.status, OrderDetailStatus.loaded);
      expect(cubit.state.otherQuotes, isEmpty);
      await cubit.close();
    });

    test('cancelQuotes secilenleri gonderir ve sessiz yeniler', () async {
      final repo = MockOrderRepository(
          order: {'customer_id': 'c1', 'direction': 'sale', 'status': 'draft'});
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();
      final before = repo.countOf('detail');

      expect(await cubit.cancelQuotes(['o2', 'o3']), isNull);
      expect(repo.calls['cancelQuotes'], [
        ['o2', 'o3']
      ]);
      expect(repo.countOf('detail'), before + 1);

      repo.failOn.add('cancelQuotes');
      expect(await cubit.cancelQuotes(['o2']), isNotNull);
      await cubit.close();
    });

    test('deleteQuote bu teklifi siler', () async {
      final repo = MockOrderRepository(order: {
        'customer_id': 'c1',
        'direction': 'sale',
        'status': 'cancelled'
      });
      final cubit = OrderDetailCubit(repo, 'o1');
      await _settle();
      expect(await cubit.deleteQuote(), isNull);
      expect(repo.calls['deleteQuotes'], [
        ['o1']
      ]);
      await cubit.close();
    });
  });
}
