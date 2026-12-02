import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/auth/data/models/user.dart';
import 'package:hanio_app/features/payments/presentation/cash_account_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/cash_accounts_page.dart';
import 'package:hanio_app/features/payments/presentation/check_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/checks_page.dart';
import 'package:hanio_app/features/payments/presentation/collections_page.dart';
import 'package:hanio_app/features/payments/presentation/payment_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/payment_form_page.dart';
import 'package:hanio_app/features/payments/presentation/payment_insights_page.dart';
import 'package:hanio_app/features/payments/presentation/payments_list_page.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

// Uzun metin + buyuk tutar: dar ekranda alanlar birbirini sikistirmamali,
// hicbir genislikte "RenderFlex overflowed" olmamali.
const _longName =
    'Yıldız Yapı Malzemeleri İnşaat Taahhüt Sanayi ve Ticaret Limited Şirketi';
const _longUser = 'Ayşe Nur Karaosmanoğlu Büyükşehirli';
const _longAccount = 'Garanti BBVA Ticari Vadesiz Hesap Merkez Şube 0042';
const _big = 123456789.99;

MockPaymentRepository _repo() {
  final repo = MockPaymentRepository(
    partners: {'c1': _longName},
    accounts: [
      {
        'id': 'k1',
        'name': _longAccount,
        'type': 'credit_card',
        'balance': _big,
        'currency': 'USD',
        'is_liquid': false,
        'commission_rate': 2.75,
        'owner_name': _longUser,
        'owner_user_id': 'u1',
      },
    ],
    checkList: [
      {
        ...sampleNote('n1', no: 'CEK-2026-000000123456789', amount: _big),
        'customer_name': _longName,
        'drawer_name': _longName,
        'attachment_count': 3,
        'status': 'in_portfolio',
        'days_to_due': 3,
        'currency': 'USD',
      },
    ],
  );
  final pay = {
    'id': 'p1',
    'code': 'THS-0012345',
    'direction': 'out',
    'method': 'promissory_note',
    'amount': _big,
    'currency': 'USD',
    'fx_rate_to_try': 41.2345,
    'status': 'cancelled',
    'received_at': '2026-10-30T00:00:00Z',
    'customer_name': _longName,
    'account_name': _longAccount,
    'user_name': _longUser,
    'reference_no': 'REF-' * 12,
    'note': 'Uzun bir not ' * 10,
    'unallocated_amount': _big,
    'can_cancel': false,
    'cancel_block': 'alinan cek/senet portfoyde degil, once iade edilmeli',
    'cancelled_at': '2026-10-31T00:00:00Z',
    'cancelled_by_name': _longUser,
    'cancel_reason': 'yanlis tutar girildi ' * 4,
    'can_allocate': true,
    'source': null,
    'allocations': [
      {
        'id': 'a1',
        'order_code': 'ORD-2026-0000042',
        'order_currency': 'EUR',
        'seq': 12,
        'due_date': '2026-10-01T00:00:00Z',
        'amount': _big,
        'payment_amount': _big,
      }
    ],
    'checks': [repo.checkList.first],
  };
  repo
    ..payments = [
      pay,
      {...pay, 'id': 'p2', 'status': 'cleared', 'direction': 'in'},
    ]
    ..summaryData = {
      'totals': {
        'in': _big,
        'out': _big,
        'count': 1234,
        'unallocated': _big,
      },
      'net': -_big,
      'by_method': [
        {'direction': 'in', 'method': 'promissory_note', 'amount': _big},
        {'direction': 'out', 'method': 'credit_card', 'amount': _big},
      ],
      'by_account': [],
      'cancelled_count': 12,
      'spending': [
        {'label': _longName, 'amount': _big, 'share': 99.9, 'count': 9},
      ],
      'income': [
        {'label': _longName, 'amount': _big, 'share': 100, 'count': 9},
      ],
      'expenses': {'vat': _big, 'withholding': _big},
      'payroll': {
        'employees': 3,
        'employer_cost': _big,
        'gross': _big,
        'net': _big,
        'by_employee': [
          {'name': _longUser, 'count': 12, 'net': _big, 'gross': _big},
        ],
      },
      'taxes': {
        'due': _big,
        'lines': [
          {
            'period': '2026-10',
            'tax_type': 'income_tax',
            'accrued': _big,
            'paid': _big / 3,
            'balance': _big,
          },
        ],
      },
    }
    ..details = {
      'p1': {...pay, 'status': 'cleared', 'can_cancel': true},
      'n1': {
        'check': {
          ...repo.checkList.first,
          'kind': 'check',
          'bank_name': _longAccount,
          'guarantor_name': _longName,
        },
        'events': [
          {
            'action': 'deposit',
            'occurred_at': '2026-10-01T00:00:00Z',
            'user_name': _longUser,
            'account_name': _longAccount,
            'note': 'Uzun not ' * 12,
          }
        ],
        'actions': ['deposit', 'collect', 'bounce', 'return'],
        'payment': {'id': 'p1', 'received_at': '2026-10-01T00:00:00Z'},
        'endorsed_payment': {'id': 'p2', 'received_at': '2026-10-02T00:00:00Z'},
      },
    }
    ..installments = {
      'c1': [
        {
          'id': 'i1',
          'order_code': 'ORD-2026-0000042',
          'seq': 12,
          'due_date': '2026-10-01T00:00:00Z',
          'remaining': _big,
          'currency': 'USD',
        }
      ],
    }
    ..accountHead = {
      'account': {
        'id': 'k1',
        'name': _longAccount,
        'type': 'cash',
        'balance': _big,
        'commission_rate': 2.75,
        'currency': 'USD',
        'is_liquid': false,
        'maturity_days': 30,
        'owner_user_id': 'u1',
        'owner_name': _longUser,
      },
      'summary': {
        'total_in': _big,
        'commission_total': _big,
        'commission_count': 99,
        'transferred_out': _big,
      },
    }
    ..maturities = {
      'items': [
        {
          'kind': 'payment',
          'customer_name': _longName,
          'due_date': '2026-10-01T00:00:00Z',
          'received_at': '2026-09-01T00:00:00Z',
          'installments': 12,
          'matured': true,
          'days_to_due': 0,
          'remaining': _big / 2,
          'amount': _big,
          'commission': _big / 10,
          'net': _big,
          'commission_rate': 9.5,
        }
      ],
      'totals': {'matured': _big, 'upcoming': _big},
    }
    ..accountTx = [
      for (final ref in ['payment', 'transfer', 'commission', 'check', 'x'])
        {
          'ref_type': ref,
          'ref_id': 'r-$ref',
          'direction': ref == 'payment' ? 'in' : 'out',
          'amount': _big,
          'balance_after': _big,
          'counterpart_account_name': _longAccount,
          'customer_name': _longName,
          'commission_rate': 9.5,
          'description': 'Elle girilen uzun açıklama ' * 3,
          'occurred_at': '2026-10-01T00:00:00Z',
        }
    ]
    ..collectionItems = [
      {
        'customer_id': 'c1',
        'name': _longName,
        'assigned_user_name': _longUser,
        'phone': '05000000000',
        'open_amount': _big,
        'overdue_amount': _big,
        'due_week_amount': _big,
        'days_overdue': 365,
        'bucket': '60_plus',
        'promise': {
          'id': 'n1',
          'date': '2026-10-28',
          'amount': _big,
          'state': 'late'
        },
        'last_note': {
          'note': 'Uzun not ' * 20,
          'user_name': _longUser,
          'kind': 'note'
        },
      }
    ]
    ..vatData = {
      'from': '2026-01',
      'opening_carry': _big,
      'totals': {'payable': _big, 'paid': _big, 'remaining': _big},
      'periods': [
        {
          'period': '2026-10',
          'output': _big,
          'input': _big,
          'carry_in': _big,
          'payable': _big,
          'carry_out': 0,
          'closed': true,
          'paid': 0,
          'draft_id': 'd1',
        },
      ],
    }
    ..collectionTotals = {
      'overdue_amount': _big,
      'due_week_amount': _big,
      'customers': 12345,
      'promises_today': 12,
      'late_promises': 34,
    };
  return repo;
}

/// [sidebar]: geniste kabuktaki sol menunun kapladigi alan (gercek yerlesim).
Future<void> _pump(WidgetTester tester, Widget page, double width) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final sidebar = width >= 900 ? 264.0 : 0.0;
  final router = GoRouter(initialLocation: '/x', routes: [
    GoRoute(
        path: '/x',
        builder: (_, __) => Row(children: [
              SizedBox(width: sidebar),
              Expanded(child: page),
            ])),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

void main() {
  final pages = <String, Widget Function(MockPaymentRepository)>{
    'liste': (r) => PaymentsListPage(repository: r),
    'detay': (r) => PaymentDetailPage(id: 'p1', repository: r),
    'form': (r) => PaymentFormPage(repository: r, customerId: 'c1'),
    'portfoy': (r) => ChecksPage(repository: r),
    'cek detay': (r) => CheckDetailPage(id: 'n1', repository: r),
    'kasalar': (r) => CashAccountsPage(repository: r),
    'kasa detay': (r) => CashAccountDetailPage(
        id: 'k1',
        repository: r,
        currentUser: const User(
            id: 'u1',
            companyId: 'co',
            name: 'A',
            email: 'a@b.c',
            role: 'owner')),
    'takip': (r) => CollectionsPage(repository: r),
    'gelir-gider': (r) => PaymentInsightsPage(repository: r),
    'gider formu': (r) =>
        PaymentFormPage(repository: r, direction: 'out', kind: 'payroll'),
  };

  for (final e in pages.entries) {
    for (final w in [320.0, 412.0, 899.0, 900.0, 1280.0]) {
      testWidgets('${e.key} @${w.toInt()}: uzun metinde tasma yok',
          (tester) async {
        await _pump(tester, e.value(_repo()), w);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
