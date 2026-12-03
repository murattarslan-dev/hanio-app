import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/bundles/data/bundle_pricing.dart';
import 'package:hanio_app/features/bundles/logic/bundle_detail_cubit.dart';
import 'package:hanio_app/features/bundles/logic/bundle_list_cubit.dart';

import 'mock_bundle_repository.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('BundleListCubit', () {
    test('ilk acilista kurlari ve ilk sayfayi yukler', () async {
      final repo = MockBundleRepository(
          bundles: [sampleBundle()..['id'] = 'b1'], total: 45);
      final cubit = BundleListCubit(repo);
      await _settle();

      expect(cubit.state.status, BundleListStatus.loaded);
      expect(cubit.state.items.single['id'], 'b1');
      expect(cubit.state.total, 45);
      expect(cubit.state.totalPages, 3);
      expect(cubit.state.fx.rate('USD'), 40);
      expect(repo.calls['listPaged'], ['', null, 1, 20]);
      await cubit.close();
    });

    test('arama ilk sayfaya doner ve q ile sunucuda arar', () async {
      final repo = MockBundleRepository(total: 45);
      final cubit = BundleListCubit(repo);
      await _settle();
      cubit.setPage(3);
      await _settle();
      expect(repo.calls['listPaged']![2], 3);

      await cubit.load('implant');
      expect(cubit.state.q, 'implant');
      expect(cubit.state.page, 1);
      expect(repo.calls['listPaged'], ['implant', null, 1, 20]);
      await cubit.close();
    });

    test('setPage sinir disini ve ayni sayfayi yok sayar', () async {
      final repo = MockBundleRepository(total: 30);
      final cubit = BundleListCubit(repo);
      await _settle();
      final before = repo.countOf('listPaged');
      cubit
        ..setPage(0)
        ..setPage(1)
        ..setPage(3);
      await _settle();
      expect(repo.countOf('listPaged'), before);
      cubit.setPage(2);
      await _settle();
      expect(repo.countOf('listPaged'), before + 1);
      expect(cubit.state.page, 2);
      await cubit.close();
    });

    test('liste hatasi hata durumuna gecer, yenileme duzeltir', () async {
      final repo = MockBundleRepository()..failOn.add('listPaged');
      final cubit = BundleListCubit(repo);
      await _settle();
      expect(cubit.state.status, BundleListStatus.error);
      expect(cubit.state.error, isNotNull);

      repo.failOn.clear();
      await cubit.load();
      expect(cubit.state.status, BundleListStatus.loaded);
      expect(cubit.state.error, isNull);
      await cubit.close();
    });

    test('sessiz yenileme yuklu listeyi spinnera cevirmez', () async {
      final repo = MockBundleRepository(bundles: [sampleBundle()]);
      final cubit = BundleListCubit(repo);
      await _settle();
      final seen = <BundleListStatus>[];
      final sub = cubit.stream.listen((s) => seen.add(s.status));
      await cubit.refresh();
      await sub.cancel();
      expect(seen, isNot(contains(BundleListStatus.loading)));
      await cubit.close();
    });

    test('kur hatasi yenilemede kurlari yeniden ister', () async {
      final repo = MockBundleRepository(fx: const FxTable.failed('kur yok'));
      final cubit = BundleListCubit(repo);
      await _settle();
      expect(cubit.state.fx.error, 'kur yok');
      expect(repo.countOf('rates'), 1);

      repo.fx = const FxTable({'USD': 41});
      await cubit.refresh();
      await _settle();
      expect(repo.countOf('rates'), 2);
      expect(cubit.state.fx.error, isNull);
      expect(cubit.state.fx.rate('USD'), 41);
      await cubit.close();
    });
  });

  group('BundleDetailCubit', () {
    test('paketi ve kurlari birlikte yukler', () async {
      final repo = MockBundleRepository(bundle: sampleBundle());
      final cubit = BundleDetailCubit(repo, 'b1');
      await _settle();
      expect(cubit.state.status, BundleDetailStatus.loaded);
      expect(cubit.state.bundle['id'], 'b1');
      expect(cubit.state.bundle['name'], 'Implant Seti');
      expect(cubit.state.fx.rate('EUR'), 50);
      expect(repo.calls['detail'], ['b1']);
      await cubit.close();
    });

    test('yukleme hatasi hata durumu verir', () async {
      final repo = MockBundleRepository()..failOn.add('detail');
      final cubit = BundleDetailCubit(repo, 'b1');
      await _settle();
      expect(cubit.state.status, BundleDetailStatus.error);
      expect(cubit.state.error, isNotNull);
      await cubit.close();
    });

    test('yeniden yukleme eldeki veriyi spinnera cevirmez', () async {
      final repo = MockBundleRepository(bundle: sampleBundle());
      final cubit = BundleDetailCubit(repo, 'b1');
      await _settle();
      final seen = <BundleDetailStatus>[];
      final sub = cubit.stream.listen((s) => seen.add(s.status));
      await cubit.load();
      await sub.cancel();
      expect(seen, isNot(contains(BundleDetailStatus.loading)));
      await cubit.close();
    });

    test('setActive basarida yeniden yukler, hatada mesaj doner', () async {
      final repo = MockBundleRepository(bundle: sampleBundle());
      final cubit = BundleDetailCubit(repo, 'b1');
      await _settle();

      expect(await cubit.setActive(false), isNull);
      expect(repo.calls['setActive'], ['b1', false]);
      expect(cubit.state.bundle['is_active'], false);
      expect(repo.countOf('detail'), 2);

      repo.failOn.add('setActive');
      final err = await cubit.setActive(true);
      expect(err, isNotNull);
      expect(cubit.state.bundle['is_active'], false);
      await cubit.close();
    });
  });
}
