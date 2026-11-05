import 'package:hanio_app/features/payments/presentation/cash_account_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/cash_accounts_page.dart';
import 'package:hanio_app/features/payments/presentation/payment_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/payment_form_page.dart';
import 'package:hanio_app/features/payments/presentation/payments_list_page.dart';

import '../features/payments/mock_payment_repository.dart';
import 'fixtures.dart';
import 'layout_matrix.dart';

/// Uzun adli, buyuk tutarli tahsilat verisiyle dolu mock repository.
MockPaymentRepository paymentRepo() {
  final repo = MockPaymentRepository(
    partners: {'c1': kLongName, 's1': kLongName},
    accounts: [
      {
        'id': 'k1',
        'name': kLongAccount,
        'type': 'credit_card',
        'balance': kBig,
        'currency': 'USD',
        'is_liquid': false,
        'commission_rate': 2.75,
        'owner_name': kLongUser,
        'owner_user_id': 'u1',
        'mine': true,
      },
      {
        'id': 'k2',
        'name': 'Merkez Kasa',
        'type': 'cash',
        'balance': -kBig,
        'currency': 'TRY',
        'is_liquid': true,
      },
    ],
    checkList: [
      {
        ...sampleNote('n1', no: 'CEK-2026-000000123456789', amount: kBig),
        'customer_name': kLongName,
        'drawer_name': kLongName,
        'attachment_count': 3,
      },
    ],
  );
  final pay = {
    'id': 'p1',
    'code': 'THS-0012345',
    'direction': 'in',
    'method': 'promissory_note',
    'amount': kBig,
    'currency': 'USD',
    'fx_rate_to_try': 41.2345,
    'status': 'cleared',
    'received_at': kDate,
    'customer_id': 'c1',
    'customer_name': kLongName,
    'account_name': kLongAccount,
    'user_name': kLongUser,
    'reference_no': 'REF-' * 12,
    'note': 'Uzun bir not ' * 10,
    'unallocated_amount': kBig,
    'can_cancel': true,
    'can_allocate': true,
    'attachment_count': 12,
    'allocations': [
      {
        'id': 'a1',
        'order_code': 'ORD-2026-0000042',
        'order_currency': 'EUR',
        'seq': 12,
        'due_date': kDate,
        'amount': kBig,
        'payment_amount': kBig,
      }
    ],
    'checks': [repo.checkList.first],
  };
  final expense = {
    ...pay,
    'id': 'p3',
    'code': 'ODM-0000099',
    'direction': 'out',
    'method': 'bank_transfer',
    'customer_id': null,
    'customer_name': null,
    'category': 'Kira ve aidat giderleri (merkez ofis)',
    'expense': {
      'expense_kind': 'expense',
      'category': 'Kira ve aidat giderleri (merkez ofis)',
      'base_amount': kBig,
      'vat_rate': 20,
      'vat_amount': kBig / 5,
      'withholding_rate': 20,
      'withholding_amount': kBig / 5,
    },
    'allocations': [],
    'checks': [],
  };
  repo
    ..payments = [
      pay,
      {...pay, 'id': 'p2', 'status': 'cancelled', 'direction': 'out'},
      expense,
    ]
    ..summaryData = {
      'totals': {'in': kBig, 'out': kBig, 'count': 1234, 'unallocated': kBig},
      'net': -kBig,
      'by_method': [
        {'direction': 'in', 'method': 'promissory_note', 'amount': kBig},
        {'direction': 'out', 'method': 'credit_card', 'amount': kBig},
      ],
      'by_account': [],
      'cancelled_count': 12,
    }
    ..details = {
      'p1': pay,
      'p3': expense,
    }
    ..installments = {
      'c1': [
        for (var i = 1; i <= 3; i++)
          {
            'id': 'i$i',
            'order_id': 'o1',
            'order_code': 'ORD-2026-000004$i',
            'seq': i,
            'due_date': kDate,
            'remaining': kBig,
            'currency': 'USD',
          }
      ],
    }
    ..categories = [
      'Kira ve aidat giderleri (merkez ofis)',
      'Elektrik',
      'Yakıt',
    ]
    ..users_ = [
      {'id': 'u1', 'name': kLongUser},
    ]
    ..accountHead = {
      'account': {
        'id': 'k1',
        'name': kLongAccount,
        'type': 'credit_card',
        'balance': kBig,
        'commission_rate': 2.75,
        'currency': 'USD',
        'is_liquid': false,
        'maturity_days': 30,
        'owner_user_id': 'u1',
        'owner_name': kLongUser,
      },
      'summary': {
        'total_in': kBig,
        'commission_total': kBig,
        'commission_count': 99,
        'transferred_out': kBig,
      },
    }
    ..maturities = {
      'items': [
        {
          'kind': 'payment',
          'customer_name': kLongName,
          'due_date': kDate,
          'received_at': kDate,
          'installments': 12,
          'matured': true,
          'days_to_due': 0,
          'remaining': kBig / 2,
          'amount': kBig,
          'commission': kBig / 10,
          'net': kBig,
          'commission_rate': 9.5,
        }
      ],
      'totals': {'matured': kBig, 'upcoming': kBig},
    }
    ..accountTx = [
      for (final ref in ['payment', 'transfer', 'commission', 'check'])
        {
          'ref_type': ref,
          'ref_id': 'r-$ref',
          'direction': ref == 'payment' ? 'in' : 'out',
          'amount': kBig,
          'balance_after': kBig,
          'counterpart_account_name': kLongAccount,
          'customer_name': kLongName,
          'commission_rate': 9.5,
          'description': 'Elle girilen uzun açıklama ' * 3,
          'occurred_at': kDate,
        }
    ];
  return repo;
}

void main() {
  layoutMatrix(
      'tahsilat listesi', () => PaymentsListPage(repository: paymentRepo()),
      expectText: 'THS-0012345');
  layoutMatrix(
      'tahsilat formu (giris, cari)',
      () => PaymentFormPage(
          repository: paymentRepo(), customerId: 'c1', direction: 'in'),
      hub: false,
      expectText: kLongName);
  layoutMatrix(
      'odeme formu (gider)',
      () => PaymentFormPage(
          repository: paymentRepo(),
          direction: 'out',
          kind: 'expense',
          category: 'Kira ve aidat giderleri (merkez ofis)',
          amount: kBig,
          vatRate: 20,
          withholdingRate: 20,
          currentUser: kLayoutUser),
      hub: false,
      expectText: 'Kira ve aidat');
  layoutMatrix(
      'odeme formu (maas)',
      () => PaymentFormPage(
          repository: paymentRepo(),
          direction: 'out',
          kind: 'payroll',
          currentUser: kLayoutUser),
      hub: false,
      expectText: 'Maaş');
  layoutMatrix('tahsilat detayi',
      () => PaymentDetailPage(id: 'p1', repository: paymentRepo()),
      hub: false, expectText: 'THS-0012345');
  layoutMatrix('gider detayi',
      () => PaymentDetailPage(id: 'p3', repository: paymentRepo()),
      hub: false, expectText: 'ODM-0000099');
  layoutMatrix('kasalar', () => CashAccountsPage(repository: paymentRepo()),
      expectText: kLongAccount);
  layoutMatrix(
      'kasa detayi',
      () => CashAccountDetailPage(
          id: 'k1', repository: paymentRepo(), currentUser: kLayoutUser),
      hub: false,
      expectText: kLongAccount);
}
