import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/payments/logic/cash_account_cubit.dart';

import 'mock_payment_repository.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

Map<String, dynamic> _tx(String id, String ref, num amount,
        {String dir = 'out', String? transfer}) =>
    {
      'id': id,
      'ref_type': ref,
      'direction': dir,
      'amount': amount,
      'ref_id': transfer ?? id,
      'occurred_at': '2026-10-12T10:00:00Z',
    };

void main() {
  group('CashAccountCubit', () {
    test('hesap, komisyon ozeti ve hareketleri yukler', () async {
      final repo = MockPaymentRepository()
        ..accountHead = {
          'account': {
            'id': 'cc',
            'name': 'POS',
            'type': 'credit_card',
            'balance': 0,
            'commission_rate': 5
          },
          'summary': {
            'total_in': 1000,
            'commission_total': 50,
            'commission_count': 1,
            'transferred_out': 950
          },
        }
        ..accountTx = [
          _tx('1', 'commission', 50, transfer: 't1'),
          _tx('2', 'transfer', 950, transfer: 't1'),
          _tx('3', 'payment', 1000, dir: 'in'),
        ];
      final cubit = CashAccountCubit(repo, 'cc');
      await _settle();

      expect(cubit.state.status, CashAccountStatus.loaded);
      expect(cubit.state.commissionTotal, 50);
      expect(cubit.state.commissionCount, 1);
      expect(cubit.state.commissionRate, 5);
      expect(cubit.state.items, hasLength(3));
      // Bakiye sifir: aktarilacak bir sey yok.
      expect(cubit.state.canTransfer, isFalse);
      await cubit.close();
    });

    test('komisyon filtresi repository\'ye iletilir', () async {
      final repo = MockPaymentRepository()
        ..accountTx = [_tx('1', 'commission', 50), _tx('2', 'transfer', 950)];
      final cubit = CashAccountCubit(repo, 'cc');
      await _settle();
      expect(cubit.state.canTransfer, isTrue);

      await cubit.setFilter('commission');
      expect(repo.calls['accountTransactions'], ['cc', 'commission', 1]);
      expect(cubit.state.items.single['id'], '1');
      expect(cubit.state.filter, 'commission');
      await cubit.close();
    });

    test('aktarimi geri alma yeniden yukler; hata mesaji doner', () async {
      final repo = MockPaymentRepository();
      final cubit = CashAccountCubit(repo, 'cc');
      await _settle();

      expect(await cubit.undoTransfer('t1'), isNull);
      expect(repo.calls['deleteTransfer'], ['t1']);
      expect(repo.countOf('cashAccount'), 2);

      repo.failOn.add('deleteTransfer');
      expect(await cubit.undoTransfer('t1'), isNotNull);
      await cubit.close();
    });

    test('portfoy hesabi aktarilamaz', () async {
      final repo = MockPaymentRepository()
        ..accountHead = {
          'account': {'id': 'p', 'type': 'check_portfolio', 'balance': 500},
          'summary': {},
        };
      final cubit = CashAccountCubit(repo, 'p');
      await _settle();
      expect(cubit.state.canTransfer, isFalse);
      await cubit.close();
    });

    test('yuklenemezse error', () async {
      final repo = MockPaymentRepository()..failOn.add('cashAccount');
      final cubit = CashAccountCubit(repo, 'cc');
      await _settle();
      expect(cubit.state.status, CashAccountStatus.error);
      await cubit.close();
    });
  });
}
