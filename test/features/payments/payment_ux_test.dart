import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/auth/data/models/user.dart';
import 'package:hanio_app/features/payments/logic/payment_filter.dart';
import 'package:hanio_app/features/payments/presentation/payment_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/payment_form_page.dart';
import 'package:hanio_app/features/payments/presentation/payment_insights_page.dart';
import 'package:hanio_app/features/payments/presentation/payments_list_page.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

// UI/UX incelemesi duzeltmeleri: bos durum, kart hatalari, KDV taslak
// yonlendirmesi, tahminden dogru gider tabani, bordro kopyalama, tahmin
// gizleme, kategori birlestirme, filtreli liste, geciken taslak.

const _owner = User(
    id: 'u1', companyId: 'co', name: 'Sahip', email: 'a@b.c', role: 'owner');

String? _pushed;
String? _went;

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _pushed = null;
  _went = null;
  final router = GoRouter(initialLocation: '/x', routes: [
    GoRoute(path: '/x', builder: (_, __) => page),
    GoRoute(
      path: '/home/m/payments',
      builder: (_, s) {
        _went = s.uri.toString();
        return const Text('TAHSILATLAR');
      },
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

String _text(WidgetTester tester, Key key) => tester
    .widget<TextField>(find.descendant(
        of: find.byKey(key), matching: find.byType(TextField), matchRoot: true))
    .controller!
    .text;

Map<String, dynamic> _summary({List spending = const [], double out = 0}) => {
      'totals': {'in': 0, 'out': out, 'count': 0, 'unallocated': 0},
      'net': -out,
      'spending': spending,
      'income': [],
      'expenses': {},
      'taxes': {'due': 0, 'lines': []},
    };

void main() {
  testWidgets('bos sirket: kasa yoksa once "Kasa ekle", sifir kartlar yok',
      (tester) async {
    final repo = MockPaymentRepository(accounts: [])..summaryData = _summary();
    await _pump(tester,
        PaymentInsightsPage(repository: repo, today: DateTime(2026, 11, 20)));
    expect(find.byKey(const ValueKey('insight-empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('empty-add-account')), findsOneWidget);
    expect(find.text('Giriş'), findsNothing);
    // Veri yokken tahmini vergi karti ve sifir KDV donemleri gosterilmez.
    expect(find.byKey(const ValueKey('insight-estimate')), findsNothing);
    expect(find.textContaining('Henüz KDV\'li satış'), findsOneWidget);
    // Donem aciklamasi.
    expect(find.textContaining('Bu ay (1–20 Kasım 2026)'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('empty-expense')));
    expect(_pushed, contains('kind=expense'));
  });

  testWidgets('kart hatasi gizlenmez: KDV yuklenemezse "Tekrar dene"',
      (tester) async {
    final repo = MockPaymentRepository()
      ..summaryData = _summary(out: 100, spending: [
        {'key': 'cat:kira', 'label': 'Kira', 'amount': 100, 'share': 100}
      ])
      ..failOn.add('vat');
    await _pump(tester,
        PaymentInsightsPage(repository: repo, today: DateTime(2026, 11, 20)));
    expect(find.byKey(const ValueKey('insight-spending')), findsOneWidget);
    expect(find.byKey(const ValueKey('insight-error-vat')), findsOneWidget);
    repo.failOn.clear();
    await _tap(tester, find.text('Tekrar dene'));
    expect(find.byKey(const ValueKey('insight-error-vat')), findsNothing);
    expect(find.byKey(const ValueKey('insight-vat')), findsOneWidget);
    // Kirilim satiri o kategorinin kayitlarini acar.
    await _tap(tester, find.byKey(const ValueKey('breakdown-cat:kira')));
    expect(_went, contains('category=Kira'));
    expect(_went, contains('direction=out'));
  });

  testWidgets('kategori birlestirme (owner)', (tester) async {
    final repo = MockPaymentRepository()
      ..summaryData = _summary(out: 100, spending: [
        {'key': 'cat:yakit', 'label': 'Yakit', 'amount': 100, 'share': 100}
      ])
      ..categories = ['Yakit', 'Yakıt']
      ..categoryCounts = {'Yakit': 7};
    await _pump(tester,
        PaymentInsightsPage(repository: repo, today: DateTime(2026, 11, 20)));
    await _tap(tester, find.byKey(const ValueKey('manage-categories')));
    await _tap(tester, find.byKey(const ValueKey('category-Yakit')));
    await tester.enterText(
        find.descendant(
            of: find.byKey(const ValueKey('category-rename')),
            matching: find.byType(TextFormField)),
        'Yakıt');
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('category-rename-save')));
    // Birlestirme gecmisi yeniden yazar: onay sorulur.
    expect(repo.calls['renameCategory'], isNull);
    expect(find.textContaining('tüm geçmiş kayıtlar'), findsOneWidget);
    expect(find.textContaining('7 kayıt etkilenecek.'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, 'Birleştir'));
    expect(repo.calls['renameCategory'], ['Yakit', 'Yakıt', 'out']);
  });

  testWidgets('tahmin: "duzenli degil" gizler', (tester) async {
    final repo = MockPaymentRepository()
      ..summaryData = _summary()
      ..forecastItems = [
        {
          'date': '2026-11-25',
          'key': 'cat:out:kira',
          'label': 'Kira',
          'direction': 'out',
          'kind': 'expense',
          'amount': 24000,
          'category': 'Kira',
          'estimate': true
        },
      ];
    await _pump(tester,
        PaymentInsightsPage(repository: repo, today: DateTime(2026, 11, 20)));
    await _tap(tester, find.byKey(const ValueKey('forecast-Kira-25 Kas')));
    await _tap(tester, find.byKey(const ValueKey('forecast-dismiss')));
    expect(repo.calls['dismissForecast'], ['cat:out:kira']);
    expect(find.byKey(const ValueKey('insight-forecast')), findsNothing);
  });

  testWidgets('tahminden gider: KDV yok + %20 stopaj tabani dogru',
      (tester) async {
    await _pump(
        tester,
        PaymentFormPage(
            repository: MockPaymentRepository(),
            direction: 'out',
            kind: 'expense',
            amount: 24000,
            category: 'Kira',
            vatRate: 0,
            withholdingRate: 20,
            currentUser: _owner));
    expect(_text(tester, const ValueKey('expense-base')), '30.000');
    expect(_text(tester, const ValueKey('expense-withholding')), '6.000');
    expect(find.text('24.000,00 TRY'), findsWidgets);
  });

  testWidgets('KDV: acik taslak varsa elle odeme yerine taslaga yonlendirir',
      (tester) async {
    final repo = MockPaymentRepository()
      ..vatData = {
        'from': '2026-09',
        'totals': {'payable': 2800, 'paid': 0, 'remaining': 2800},
        'periods': [
          {
            'period': '2026-10',
            'closed': true,
            'payable': 2800,
            'paid': 0,
            'draft_id': 'd1'
          },
        ],
      };
    await _pump(
        tester,
        PaymentFormPage(
            repository: repo,
            direction: 'out',
            kind: 'tax',
            taxType: 'vat',
            period: '2026-10',
            currentUser: _owner));
    expect(find.byKey(const ValueKey('vat-draft-notice')), findsOneWidget);
    expect(find.textContaining('2.800,00 TRY'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('vat-draft-open')));
    expect(find.text('DETAY d1'), findsOneWidget);
  });

  testWidgets('kasa yoksa formdan "Kasa ekle"', (tester) async {
    await _pump(
        tester,
        PaymentFormPage(
            repository: MockPaymentRepository(accounts: []),
            direction: 'out',
            kind: 'expense',
            currentUser: _owner));
    expect(find.byKey(const ValueKey('form-add-account')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('form-add-account')));
    expect(find.text('Yeni kasa'), findsOneWidget);
  });

  testWidgets('maas: son bordroyu kopyala', (tester) async {
    final repo = MockPaymentRepository(details: {
      'p9': {
        'id': 'p9',
        'period': '2026-09-01T00:00:00Z',
        'gross_salary': 30000,
        'sgk_employee': 4200,
        'income_tax': 2500,
        'sgk_employer': 4950,
      }
    })
      ..users_ = [
        {'id': 'u2', 'name': 'Ali Usta', 'is_active': true},
      ]
      ..payments = [
        {'id': 'p9'}
      ];
    await _pump(
        tester,
        PaymentFormPage(
            repository: repo,
            direction: 'out',
            kind: 'payroll',
            currentUser: _owner));
    await _tap(tester, find.byKey(const ValueKey('payroll-employee')));
    await _tap(tester, find.text('Ali Usta'));
    await _tap(tester, find.byKey(const ValueKey('payroll-copy')));
    final f = repo.calls['list']![0] as PaymentFilter;
    expect(f.employeeId, 'u2');
    expect(f.expenseKind, 'payroll');
    expect(_text(tester, const ValueKey('payroll-gross')), '30.000');
    expect(find.text('23.300,00 TRY'), findsWidgets);
  });

  testWidgets('filtreli liste: ne gosterildigi yazar, temizlenir',
      (tester) async {
    final repo = MockPaymentRepository();
    await _pump(
        tester,
        PaymentsListPage(
            repository: repo,
            initialFilter: PaymentFilter.fromQuery({
              'kind': 'payroll',
              'employee': 'u7',
              'employee_name': 'Ali'
            })));
    expect(find.text('Maaş · Ali'), findsOneWidget);
    expect((repo.calls['list']![0] as PaymentFilter).employeeId, 'u7');
    await _tap(
        tester,
        find.descendant(
            of: find.byKey(const ValueKey('active-filter')),
            matching: find.text('Temizle')));
    expect(find.byKey(const ValueKey('active-filter')), findsNothing);
    expect((repo.calls['list']![0] as PaymentFilter).employeeId, isNull);
  });

  testWidgets('geciken KDV taslagi kirmizi ve "gecikti" yazar', (tester) async {
    final repo = MockPaymentRepository(details: {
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
        'period': '2026-08-01T00:00:00Z',
        'received_at': '2026-09-28T00:00:00Z',
        'account_name': 'Banka',
        'allocations': [],
        'checks': [],
      }
    });
    await _pump(tester, PaymentDetailPage(id: 'd1', repository: repo));
    expect(find.textContaining('Son ödeme günü: 28.09.2026'), findsOneWidget);
    expect(find.textContaining('gün gecikti'), findsOneWidget);
    expect(find.text('Banka'), findsNothing);
  });

  testWidgets('form: kasalar yuklenemezse "kasa yok" degil hata + tekrar dene',
      (tester) async {
    final repo = MockPaymentRepository()..failOn.add('cashAccounts');
    await _pump(tester, PaymentFormPage(repository: repo));
    expect(find.byKey(const ValueKey('form-add-account')), findsNothing);
    expect(find.text('Kaydet'), findsNothing);
    repo.failOn.clear();
    await _tap(tester, find.text('Tekrar dene'));
    expect(find.text('Kaydet'), findsOneWidget);
  });

  testWidgets('form: eksik alan alan altinda yazar, istek gitmez',
      (tester) async {
    final repo = MockPaymentRepository();
    await _pump(tester, PaymentFormPage(repository: repo));
    await _tap(tester, find.text('Kaydet'));
    expect(find.text('Müşteri seç'), findsWidgets);
    expect(find.text('Tutar gir'), findsOneWidget);
    expect(repo.calls['create'], isNull);
  });

  testWidgets('form: degisiklik varken "Vazgeç" onay sorar', (tester) async {
    await _pump(tester, PaymentFormPage(repository: MockPaymentRepository()));
    await tester.enterText(find.byType(TextField).first, '500');
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('form-cancel')));
    expect(find.text('Değişiklikler kaydedilmedi'), findsOneWidget);
    await _tap(tester, find.text('Düzenlemeye dön'));
    expect(find.text('TAHSILATLAR'), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('form-cancel')));
    await _tap(tester, find.text('Çık'));
    expect(find.text('TAHSILATLAR'), findsOneWidget);
  });
}
