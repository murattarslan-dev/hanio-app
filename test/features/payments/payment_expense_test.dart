import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/widgets/category_field.dart';
import 'package:hanio_app/features/auth/data/models/user.dart';
import 'package:hanio_app/features/payments/logic/payment_filter.dart';
import 'package:hanio_app/features/payments/presentation/payment_form_page.dart';
import 'package:hanio_app/features/payments/presentation/payment_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/payment_insights_page.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

const _owner = User(
    id: 'u1', companyId: 'co', name: 'Sahip', email: 'a@b.c', role: 'owner');
const _employee = User(
    id: 'u2', companyId: 'co', name: 'Ali', email: 'b@b.c', role: 'employee');

String? _pushed;

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _pushed = null;
  final router = GoRouter(initialLocation: '/x', routes: [
    GoRoute(path: '/x', builder: (_, __) => page),
    GoRoute(
      path: '/home/m/payments',
      builder: (_, __) => const Text('TAHSILATLAR'),
      routes: [
        GoRoute(
            path: 'new',
            builder: (_, s) {
              _pushed = s.uri.query;
              return const Text('FORM');
            }),
        GoRoute(
            path: ':id',
            builder: (_, s) => Text('DETAY ${s.pathParameters['id']}')),
      ],
    ),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.last);
  await tester.tap(f.last);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, Finder f, String v) async {
  await tester.ensureVisible(f);
  await tester.enterText(f, v);
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(TextField));

/// Urun formundaki gibi otomatik tamamlama: yaz, oneriden sec.
Future<void> _pickCategory(
    WidgetTester tester, String typed, String pick) async {
  final field = find.descendant(
      of: find.byType(CategoryField), matching: find.byType(TextFormField));
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, typed);
  await tester.pumpAndSettle();
  await tester.tap(find.text(pick).last);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _body(MockPaymentRepository r) =>
    r.calls['create']!.first as Map<String, dynamic>;

void main() {
  testWidgets('gider: kategori, KDV, stopaj -> expense govdesi, cari yok',
      (tester) async {
    final repo = MockPaymentRepository()..categories = ['Kira deposu'];
    await _pump(
        tester,
        PaymentFormPage(
            repository: repo, direction: 'out', currentUser: _owner));
    await _tap(tester, find.text('Gider'));
    expect(repo.calls['paymentCategories'], ['out']);
    // Gider turunde cari secici ve acik taksitler yok.
    expect(find.text('Tedarikçi'), findsNothing);
    expect(find.text('AÇIK TAKSİTLER'), findsNothing);
    // Kullanilan kategori once, varsayilanlar sonra onerilir.
    final field = find.descendant(
        of: find.byType(CategoryField), matching: find.byType(TextFormField));
    await tester.tap(field);
    await tester.enterText(field, 'ki');
    await tester.pumpAndSettle();
    expect(find.text('Kira deposu'), findsOneWidget);
    await _pickCategory(tester, 'Kİ', 'Kira');
    await _enter(tester, find.byKey(const ValueKey('expense-base')), '10000');
    await _enter(
        tester, find.byKey(const ValueKey('expense-withholding')), '2000');
    expect(find.text('10.000,00 TRY'), findsWidgets);
    await _tap(tester, find.text('Kaydet'));

    final b = _body(repo);
    expect(b.containsKey('customer_id'), isFalse);
    expect(b['direction'], 'out');
    expect(b['amount'], 10000);
    expect(b['expense'], {
      'kind': 'expense',
      'category': 'Kira',
      'base_amount': 10000.0,
      'vat_rate': 20.0,
      'withholding_amount': 2000.0,
    });
    expect(b.containsKey('auto_allocate'), isFalse);
  });

  testWidgets('maas: personel + bordro kalemleri, net hesaplanir',
      (tester) async {
    final repo = MockPaymentRepository()
      ..users_ = [
        {'id': 'u2', 'name': 'Ali Usta', 'is_active': true},
        {'id': 'u3', 'name': 'Eski', 'is_active': false},
      ];
    await _pump(
        tester,
        PaymentFormPage(
            repository: repo, direction: 'out', currentUser: _owner));
    await _tap(tester, find.text('Maaş'));
    await _tap(tester, find.byKey(const ValueKey('payroll-employee')));
    expect(find.text('Eski'), findsNothing);
    await _tap(tester, find.text('Ali Usta'));
    await _enter(tester, find.byKey(const ValueKey('payroll-gross')), '30000');
    // Kesinti / isveren kalemleri katlanir bolumde.
    await _tap(tester, find.text('BORDRO KALEMLERİ'));
    await _enter(tester, _field('SGK primi (işçi)'), '4200');
    await _enter(tester, _field('İşsizlik (işçi)'), '300');
    await _enter(
        tester, find.byKey(const ValueKey('payroll-income-tax')), '2500');
    await _enter(tester, _field('Damga vergisi'), '100');
    await _enter(tester, _field('SGK primi (işveren)'), '4950');
    expect(find.text('22.900,00 TRY'), findsWidgets);
    await _tap(tester, find.text('Kaydet'));

    final b = _body(repo);
    expect(b['amount'], 22900);
    final e = b['expense'] as Map;
    expect(e['kind'], 'payroll');
    expect(e['employee_id'], 'u2');
    expect(e['gross_salary'], 30000);
    expect(e['sgk_employer'], 4950);
    expect((e['period'] as String).length, 7);
  });

  testWidgets('calisan: maas ve vergi turu gorunmez', (tester) async {
    await _pump(
        tester,
        PaymentFormPage(
            repository: MockPaymentRepository(),
            direction: 'out',
            currentUser: _employee));
    expect(find.text('Gider'), findsOneWidget);
    expect(find.text('Maaş'), findsNothing);
    expect(find.text('Vergi / SGK'), findsNothing);
  });

  testWidgets('vergi/SGK formu KPI\'dan dolu acilir', (tester) async {
    final repo = MockPaymentRepository();
    await _pump(
        tester,
        PaymentFormPage(
            repository: repo,
            direction: 'out',
            kind: 'tax',
            taxType: 'income_tax',
            period: '2026-10',
            amount: 4600,
            currentUser: _owner));
    expect(find.text('Ekim 2026'), findsOneWidget);
    await _tap(tester, find.text('Kaydet'));
    final b = _body(repo);
    expect(b['amount'], 4600);
    expect(b['expense'],
        {'kind': 'tax', 'tax_type': 'income_tax', 'period': '2026-10'});
  });

  testWidgets('carisiz gelir: kategori gonderilir', (tester) async {
    final repo = MockPaymentRepository();
    await _pump(tester, PaymentFormPage(repository: repo));
    await _tap(tester, find.text('Diğer gelir'));
    await _pickCategory(tester, 'faiz', 'Faiz geliri');
    await _enter(tester, find.widgetWithText(TextField, 'Tutar'), '1000');
    await _tap(tester, find.text('Kaydet'));
    final b = _body(repo);
    expect(b['category'], 'Faiz geliri');
    expect(b.containsKey('customer_id'), isFalse);
    expect(b.containsKey('expense'), isFalse);
  });

  testWidgets('KPI: nereye/nereden, maas ve vergi; donem ve Ode',
      (tester) async {
    final repo = MockPaymentRepository()
      ..summaryData = {
        'totals': {'in': 51000, 'out': 42050, 'count': 5, 'unallocated': 0},
        'net': 8950,
        'by_method': [],
        'by_account': [],
        'cancelled_count': 0,
        'spending': [
          {
            'key': 'payroll',
            'label': 'Personel maaşları',
            'amount': 22000,
            'share': 52.3,
            'count': 1
          },
          {
            'key': 'cat:kira',
            'label': 'Kira',
            'amount': 10000,
            'share': 23.8,
            'count': 1
          },
        ],
        'income': [
          {
            'key': 'cust:1',
            'label': 'Acme',
            'amount': 50000,
            'share': 98,
            'count': 1
          },
        ],
        'expenses': {
          'vat': 2000,
          'withholding': 2000,
          'expense': 10000,
          'payroll': 22000,
          'tax': 10050
        },
        'payroll': {
          'count': 1,
          'employees': 1,
          'gross': 30000,
          'net': 22000,
          'employer_cost': 35550,
          'by_employee': [
            {
              'name': 'Ali Usta',
              'count': 1,
              'gross': 30000,
              'net': 22000,
              'employer_cost': 35550
            }
          ],
        },
        'taxes': {
          'due': 4600,
          'lines': [
            {
              'period': '2026-10',
              'tax_type': 'income_tax',
              'accrued': 4500,
              'paid': 0,
              'balance': 4500
            },
            {
              'period': '2026-10',
              'tax_type': 'sgk',
              'accrued': 10050,
              'paid': 10050,
              'balance': 0
            },
          ],
        },
      };
    await _pump(tester,
        PaymentInsightsPage(repository: repo, today: DateTime(2026, 11, 3)));
    // Ayin ilk gunlerinde varsayilan donem gecen ay.
    expect((repo.calls['summary']!.single as PaymentFilter).from,
        DateTime(2026, 10));
    expect(find.text('Personel maaşları'), findsOneWidget);
    expect(find.text('Acme'), findsOneWidget);
    expect(find.text('Ali Usta'), findsOneWidget);
    expect(find.text('4.600,00 TRY'), findsOneWidget);
    expect(find.text('Ödendi'), findsOneWidget);

    await _tap(tester, find.text('Bu yıl'));
    expect(
        (repo.calls['summary']!.single as PaymentFilter).from, DateTime(2026));

    await _tap(tester, find.byKey(const ValueKey('pay-income_tax-2026-10')));
    expect(_pushed, contains('kind=tax'));
    expect(_pushed, contains('tax=income_tax'));
    expect(_pushed, contains('period=2026-10'));
    expect(_pushed, contains('amount=4500.00'));
  });

  testWidgets('KDV taslagi: detayda onay, iptal/makbuz yok', (tester) async {
    final repo = MockPaymentRepository(accounts: [
      {'id': 'k1', 'name': 'Merkez Kasa', 'type': 'cash'},
      {'id': 'b1', 'name': 'Banka', 'type': 'bank'},
    ], details: {
      'd1': {
        'id': 'd1',
        'direction': 'out',
        'method': 'eft',
        'amount': 2800,
        'currency': 'TRY',
        'status': 'draft',
        'source': 'vat',
        'expense_kind': 'tax',
        'tax_type': 'vat',
        'category': 'Vergi / SGK',
        'period': '2026-10-01T00:00:00Z',
        'received_at': '2026-11-28T00:00:00Z',
        'can_cancel': false,
        'cancel_block': 'taslak odeme iptal edilmez',
        'allocations': [],
        'checks': [],
      }
    });
    await _pump(tester, PaymentDetailPage(id: 'd1', repository: repo));
    expect(find.text('Taslak'), findsOneWidget);
    expect(find.textContaining('Son ödeme günü: 28.11.2026'), findsOneWidget);
    // Odenmemis taslakta yontem cipi ve kasa yok.
    expect(find.text('Havale/EFT'), findsNothing);
    expect(find.text('Makbuz'), findsNothing);
    expect(find.text('İptal et'), findsNothing);
    expect(find.textContaining('İptal edilemez'), findsNothing);

    await _tap(tester, find.byKey(const ValueKey('confirm-draft')));
    // Banka onsecili, tutar taslaktan.
    expect(find.text('Banka'), findsOneWidget);
    await _enter(tester, find.byKey(const ValueKey('confirm-amount')), '2000');
    await _tap(tester, find.byKey(const ValueKey('confirm-submit')));
    final call = repo.calls['confirm']!;
    expect(call[0], 'd1');
    final body = call[1] as Map;
    expect(body['target_account_id'], 'b1');
    expect(body['amount'], 2000);
    expect(body['method'], 'eft');
    expect(find.text('Kesinleşti'), findsOneWidget);
  });

  testWidgets('KPI: KDV karti, onayla ve ayarlar', (tester) async {
    final repo = MockPaymentRepository()
      ..summaryData = {
        'totals': {'in': 0, 'out': 0, 'count': 0, 'unallocated': 0},
        'net': 0,
        'spending': [],
        'income': [],
        'expenses': {},
        'taxes': {'due': 2800, 'lines': []},
      }
      ..vatData = {
        'from': '2026-10',
        'opening_carry': 0,
        'totals': {'payable': 2800, 'paid': 0, 'remaining': 2800},
        'periods': [
          {
            'period': '2026-11',
            'output': 500,
            'input': 100,
            'carry_in': 0,
            'payable': 400,
            'carry_out': 0,
            'closed': false,
            'paid': 0,
          },
          {
            'period': '2026-10',
            'output': 4000,
            'input': 1200,
            'carry_in': 0,
            'payable': 2800,
            'carry_out': 0,
            'closed': true,
            'paid': 0,
            'draft_id': 'd1',
          },
        ],
      };
    await _pump(tester,
        PaymentInsightsPage(repository: repo, today: DateTime(2026, 11, 3)));
    expect(find.byKey(const ValueKey('insight-vat')), findsOneWidget);
    expect(find.text('Kasım 2026'), findsOneWidget);
    expect(find.text('Devam ediyor (ay sonunda kesinleşir)'), findsOneWidget);
    expect(find.text('Onay bekliyor'), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('vat-settings')));
    await _enter(tester, find.byKey(const ValueKey('vat-carry')), '150');
    await _tap(tester, find.byKey(const ValueKey('vat-settings-save')));
    expect(repo.calls['saveVatSettings'], ['2026-10', 150.0]);

    await _tap(tester, find.byKey(const ValueKey('vat-confirm-2026-10')));
    expect(find.text('DETAY d1'), findsOneWidget);
  });

  testWidgets('KPI: tahmini vergi ve duzenli kayitlar (tahmin etiketli)',
      (tester) async {
    final repo = MockPaymentRepository()
      ..summaryData = {
        'totals': {'in': 0, 'out': 0, 'count': 0, 'unallocated': 0},
        'net': 0,
        'spending': [],
        'income': [],
        'expenses': {},
        'taxes': {'due': 0, 'lines': []},
      }
      ..taxEstimateData = {
        'year': 2026,
        'rate': 25,
        'estimate': true,
        'totals': {
          'income': 500000,
          'cost': 300000,
          'profit': 200000,
          'tax': 50000
        },
        'quarters': [
          {
            'quarter': 1,
            'label': '1. dönem (Ocak-Mart)',
            'closed': true,
            'annual': false,
            'due_date': '2026-05-17',
            'income': 500000,
            'cost': 300000,
            'profit': 200000,
            'tax': 50000
          },
        ],
      }
      ..forecastItems = [
        {
          'date': '2026-11-05',
          'label': 'Kira',
          'direction': 'out',
          'kind': 'expense',
          'amount': 24000,
          'category': 'Kira',
          'estimate': true
        },
      ];
    await _pump(tester,
        PaymentInsightsPage(repository: repo, today: DateTime(2026, 11, 3)));
    expect(find.byKey(const ValueKey('insight-estimate')), findsOneWidget);
    expect(find.text('50.000,00 TRY'), findsWidgets);
    expect(find.text('Son gün 17.05.2026'), findsOneWidget);
    expect(find.text('Tahmin'), findsNWidgets(2));

    await _tap(tester, find.byKey(const ValueKey('estimate-settings')));
    await _enter(tester, find.byKey(const ValueKey('estimate-rate')), '20');
    await _tap(tester, find.byKey(const ValueKey('estimate-rate-save')));
    expect(repo.calls['saveTaxEstimateRate'], [20.0]);

    // Tahmine dokununca eylem sayfasi; "Gerceklesti" formu dolu acar.
    await _tap(tester, find.byKey(const ValueKey('forecast-Kira-5 Kas')));
    await _tap(tester, find.byKey(const ValueKey('forecast-save')));
    expect(_pushed, contains('kind=expense'));
    expect(_pushed, contains('category=Kira'));
    expect(_pushed, contains('amount=24000.00'));
  });
}
