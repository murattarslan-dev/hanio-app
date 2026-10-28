import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/payments/logic/checks_cubit.dart';
import 'package:hanio_app/features/payments/presentation/widgets/check_attachments.dart';

import 'mock_payment_repository.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('ChecksCubit', () {
    test('acilista portfoydekileri yukler', () async {
      final repo = MockPaymentRepository(
          checkList: [sampleNote('1'), sampleNote('2', status: 'endorsed')]);
      final cubit = ChecksCubit(repo);
      await _settle();

      expect(cubit.state.status, ChecksStatus.loaded);
      expect(repo.calls['checks'], ['in_portfolio', '', false]);
      expect(cubit.state.items.single['id'], '1');
      await cubit.close();
    });

    test('durum ve tur filtresi repository\'ye iletilir', () async {
      final repo = MockPaymentRepository(checkList: [
        sampleNote('1'),
        sampleNote('2', status: 'endorsed'),
        sampleNote('3', kind: 'check', status: 'endorsed'),
      ]);
      final cubit = ChecksCubit(repo);
      await _settle();

      cubit.setFilter('endorsed');
      await _settle();
      expect(cubit.state.items.map((c) => c['id']), ['2', '3']);

      cubit.setKind('check');
      await _settle();
      expect(repo.calls['checks'], ['endorsed', 'check', false]);
      expect(cubit.state.items.single['id'], '3');
      await cubit.close();
    });

    test('portfoy toplami para birimine gore, 7 gun icinde vade sayisi',
        () async {
      final repo = MockPaymentRepository(checkList: [
        sampleNote('1', amount: 1000, days: 3),
        sampleNote('2', amount: 2500, days: 40),
        sampleNote('3', amount: 100, currency: 'USD', days: 7),
      ]);
      final cubit = ChecksCubit(repo);
      await _settle();

      expect(cubit.state.portfolioTotals, {'TRY': 3500.0, 'USD': 100.0});
      expect(cubit.state.dueSoon, 2);
      await cubit.close();
    });

    test('liste alinamazsa error', () async {
      final repo = MockPaymentRepository()..failOn.add('checks');
      final cubit = ChecksCubit(repo);
      await _settle();
      expect(cubit.state.status, ChecksStatus.error);
      await cubit.close();
    });
  });

  group('CheckDetailCubit', () {
    final detail = {
      'check': sampleNote('1'),
      'attachments': [
        {'id': 'a1', 'url': 'https://cdn/on.jpg', 'mime_type': 'image/jpeg'},
      ],
      'payment': {'id': 'p1', 'received_at': '2026-10-01T00:00:00Z'},
    };

    test('senet, belgeler ve alindigi odeme yuklenir', () async {
      final repo = MockPaymentRepository(details: {'1': detail});
      final cubit = CheckDetailCubit(repo, '1');
      await _settle();

      expect(cubit.state.status, CheckDetailStatus.loaded);
      expect(cubit.state.attachments.single['id'], 'a1');
      expect(cubit.state.payment!['id'], 'p1');
      expect(cubit.state.endorsedPayment, isNull);
      expect(cubit.state.canEndorse, isTrue);
      await cubit.close();
    });

    test('belge eklenir ve silinir', () async {
      final repo = MockPaymentRepository(details: {'1': detail});
      final cubit = CheckDetailCubit(repo, '1');
      await _settle();

      await cubit.addAttachment({
        'url': 'https://cdn/arka.pdf',
        'file_name': 'arka.pdf',
        'mime_type': 'application/pdf'
      });
      expect(repo.calls['addCheckAttachment']![0], '1');
      expect(cubit.state.attachments.length, 2);

      expect(
          await cubit.removeAttachment(cubit.state.attachments.first), isNull);
      expect(repo.calls['deleteCheckAttachment'], ['1', 'a1']);
      expect(cubit.state.attachments.single['file_name'], 'arka.pdf');
      await cubit.close();
    });

    test('silme hatasi mesaj doner, liste degismez', () async {
      final repo = MockPaymentRepository(details: {'1': detail})
        ..failOn.add('deleteCheckAttachment');
      final cubit = CheckDetailCubit(repo, '1');
      await _settle();

      expect(await cubit.removeAttachment(cubit.state.attachments.first),
          isNotNull);
      expect(cubit.state.attachments.length, 1);
      await cubit.close();
    });

    test('ciro edilmis senet verilemez', () async {
      final repo = MockPaymentRepository(details: {
        '1': {'check': sampleNote('1', status: 'endorsed')},
      });
      final cubit = CheckDetailCubit(repo, '1');
      await _settle();
      expect(cubit.state.canEndorse, isFalse);
      await cubit.close();
    });
  });

  group('dosya turu', () {
    test('checkFileMime yalniz foto ve PDF kabul eder', () {
      expect(checkFileMime('on.JPG'), 'image/jpeg');
      expect(checkFileMime('a.heic'), 'image/heic');
      expect(checkFileMime('senet.pdf'), 'application/pdf');
      expect(checkFileMime('fatura.docx'), isNull);
      expect(checkFileMime('uzantisiz'), isNull);
    });

    test('isPdfFile mime ya da uzantidan', () {
      expect(isPdfFile({'mime_type': 'application/pdf'}), isTrue);
      expect(isPdfFile({'file_name': 'X.PDF'}), isTrue);
      expect(
          isPdfFile({'mime_type': 'image/png', 'file_name': 'a.png'}), isFalse);
    });
  });
}
