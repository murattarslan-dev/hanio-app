import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/payments/presentation/cash_account_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/cash_accounts_page.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

Future<void> _pump(WidgetTester tester, Widget page,
    {Size size = const Size(800, 2600)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/x', routes: [
    GoRoute(path: '/x', builder: (_, __) => page),
    GoRoute(
      path: '/home/m/payments',
      builder: (_, __) => const Text('TAHSILATLAR'),
      routes: [
        GoRoute(
            path: ':id',
            builder: (_, s) => Text('ODEME ${s.pathParameters['id']}'))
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

MockPaymentRepository _repo() => MockPaymentRepository(accounts: [
      {
        'id': 'kasa',
        'name': 'Merkez Kasa',
        'type': 'cash',
        'balance': 0,
        'currency': 'TRY',
        'is_liquid': true
      },
      {
        'id': 'cc',
        'name': 'POS',
        'type': 'credit_card',
        'balance': 1000,
        'currency': 'TRY',
        'is_liquid': false
      },
      {
        'id': 'bk',
        'name': 'Vadesiz Banka',
        'type': 'bank',
        'balance': 0,
        'currency': 'TRY',
        'is_liquid': true
      },
      {
        'id': 'usd',
        'name': 'Dolar',
        'type': 'bank',
        'balance': 0,
        'currency': 'USD',
        'is_liquid': true
      },
    ])
      ..accountHead = {
        'account': {
          'id': 'cc',
          'name': 'POS',
          'type': 'credit_card',
          'balance': 1000,
          'commission_rate': 5,
          'currency': 'TRY',
          'is_liquid': false,
          'maturity_days': 30,
        },
        'summary': {
          'total_in': 2000,
          'commission_total': 50,
          'commission_count': 1,
          'transferred_out': 1950
        },
      }
      ..maturities = {
        'items': [
          {
            'kind': 'payment',
            'customer_name': 'Ege Toptan',
            'received_at': '2026-09-01T00:00:00Z',
            'due_date': '2026-10-01T00:00:00Z',
            'amount': 8500,
            'remaining': 450,
            'days_to_due': -11,
            'matured': true,
          },
          {
            'kind': 'payment',
            'customer_name': 'Akin Mobilya',
            'received_at': '2026-09-15T00:00:00Z',
            'due_date': '2026-10-15T00:00:00Z',
            'amount': 550,
            'remaining': 550,
            'days_to_due': 3,
            'matured': false,
          },
        ],
        'totals': {'matured': 450, 'upcoming': 550},
      }
      ..accountTx = [
        {
          'id': '1',
          'ref_type': 'commission',
          'direction': 'out',
          'amount': 50,
          'ref_id': 't1',
          'commission_rate': 5,
          'counterpart_account_name': 'Vadesiz Banka',
          'occurred_at': '2026-10-12T10:00:00Z',
          'balance_after': 1000,
        },
        {
          'id': '2',
          'ref_type': 'transfer',
          'direction': 'out',
          'amount': 950,
          'ref_id': 't1',
          'counterpart_account_name': 'Vadesiz Banka',
          'occurred_at': '2026-10-12T10:00:00Z',
          'balance_after': 1050,
        },
        {
          'id': '3',
          'ref_type': 'payment',
          'direction': 'in',
          'amount': 2000,
          'ref_id': 'p1',
          'customer_name': 'Yildiz Yapi',
          'occurred_at': '2026-10-01T00:00:00Z',
        },
      ];

void main() {
  testWidgets('hesap detayi: komisyon ozeti ve gider satiri', (tester) async {
    await _pump(tester, CashAccountDetailPage(id: 'cc', repository: _repo()));

    expect(find.text('Komisyon %5'), findsOneWidget);
    expect(find.text('Vadeli'), findsOneWidget);
    expect(find.text('Ödenen komisyon · 1'), findsOneWidget);
    expect(find.text('Komisyon gideri'), findsOneWidget);
    expect(find.text('− 50,00 TRY'), findsOneWidget);
    expect(find.text('Giden aktarım'), findsOneWidget);
    expect(find.textContaining('→ Vadesiz Banka'), findsOneWidget);
    expect(find.text('+ 2.000,00 TRY'), findsOneWidget);

    await tester.tap(find.text('Tahsilat'));
    await tester.pumpAndSettle();
    expect(find.text('ODEME p1'), findsOneWidget);
  });

  testWidgets('hesaba aktar: varsayilan oranla net onizleme ve govde',
      (tester) async {
    final repo = _repo();
    await _pump(tester, CashAccountDetailPage(id: 'cc', repository: repo));

    await tester.tap(find.text('Hesaba aktar').first);
    await tester.pumpAndSettle();

    // Hedef listesinde kaynak ve farkli para birimi yok.
    expect(find.textContaining('Vadesiz Banka · Banka'), findsOneWidget);
    expect(find.textContaining('Dolar'), findsNothing);
    // Vadeli hesap: vadesi dolan toplam (450), hesabin %5'i ile.
    expect(find.text('427,50 TRY'), findsOneWidget);
    expect(find.text('− 22,50 TRY'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Tutar'), '400');
    await tester.pumpAndSettle();
    expect(find.text('380,00 TRY'), findsOneWidget);

    await tester.tap(find.text('Aktar'));
    await tester.pumpAndSettle();
    final body = repo.calls['createTransfer']!.single as Map<String, dynamic>;
    expect(body['from_account_id'], 'cc');
    expect(body['to_account_id'], 'bk');
    expect(body['amount'], 400);
    expect(body['commission_rate'], 5);
    expect(find.text('Aktarım kaydedildi'), findsOneWidget);
  });

  testWidgets('hesaba aktar: gercek kesinti tutari ile, bakiye ustu engellenir',
      (tester) async {
    final repo = _repo();
    await _pump(tester, CashAccountDetailPage(id: 'cc', repository: repo));
    await tester.tap(find.text('Hesaba aktar').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Tutar'), '1000');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kesinti tutarı'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Kesilen komisyon'), '12,5');
    await tester.pumpAndSettle();
    expect(find.text('987,50 TRY'), findsOneWidget);
    expect(find.text('Komisyon gideri (%1,25)'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Tutar'), '5000');
    await tester.pumpAndSettle();
    expect(find.text('Tutar bakiyeyi aşıyor'), findsOneWidget);
    await tester.tap(find.text('Aktar'));
    await tester.pumpAndSettle();
    expect(repo.calls['createTransfer'], isNull);
  });

  testWidgets('dar ekranda tasma yok', (tester) async {
    await _pump(tester, CashAccountDetailPage(id: 'cc', repository: _repo()),
        size: const Size(360, 2400));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Hesaba aktar').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('vade takvimi: vadesi dolan aktarilabilir, bekleyen kalan gunle',
      (tester) async {
    final repo = _repo();
    await _pump(tester, CashAccountDetailPage(id: 'cc', repository: repo));

    expect(find.text('VADE TAKVIMI · 30 GÜN'), findsOneWidget);
    expect(find.text('Ege Toptan'), findsOneWidget);
    expect(find.text('Vadesi doldu'), findsOneWidget);
    expect(find.text('/ 8.500,00 TRY'), findsOneWidget);
    expect(find.text('3 gün kaldı'), findsOneWidget);
    // Yalniz vadesi dolan satirda aktar dugmesi (+ ust kart).
    expect(find.text('Hesaba aktar'), findsNWidgets(2));

    await tester.ensureVisible(find.text('Hesaba aktar').last);
    await tester.tap(find.text('Hesaba aktar').last);
    await tester.pumpAndSettle();
    // Kalan tutarla dolu acilir: 450 - %5 = 427,50.
    expect(find.text('427,50 TRY'), findsOneWidget);
    expect(find.text('Hesaba geçecek'), findsOneWidget);
  });

  testWidgets('ust Hesaba aktar vadeli hesapta vadesi dolan toplamla acilir',
      (tester) async {
    final repo = _repo();
    await _pump(tester, CashAccountDetailPage(id: 'cc', repository: repo));
    expect(find.textContaining('Vadesi dolan 450,00'), findsOneWidget);
    await tester.tap(find.text('Hesaba aktar').first);
    await tester.pumpAndSettle();
    final field =
        tester.widget<TextField>(find.widgetWithText(TextField, 'Tutar'));
    expect(field.controller!.text, '450,00');
  });

  testWidgets('kasa listesi: farkli para birimleri ayri toplanir',
      (tester) async {
    final repo = MockPaymentRepository(accounts: [
      {
        'id': 'a',
        'name': 'Kasa',
        'type': 'cash',
        'balance': 1000,
        'currency': 'TRY',
        'is_liquid': true
      },
      {
        'id': 'b',
        'name': 'Dolar',
        'type': 'bank',
        'balance': 250,
        'currency': 'USD',
        'is_liquid': true
      },
    ]);
    await _pump(tester, CashAccountsPage(repository: repo));
    final band = find.byKey(const ValueKey('cash-total-band'));
    expect(find.descendant(of: band, matching: find.text('1.000,00 TRY')),
        findsOneWidget);
    expect(find.descendant(of: band, matching: find.text('250,00 USD')),
        findsOneWidget);
    // Eski hata: USD ile TRY toplanip TRY yaziliyordu.
    expect(find.text('1.250,00 TRY'), findsNothing);
  });

  group('tedarikciye bagli hesap', () {
    Map<String, dynamic> bankHead({String? supplierId}) => {
          'account': {
            'id': 'bk',
            'name': 'Vadesiz Banka',
            'type': 'bank',
            'balance': 0,
            'currency': 'TRY',
            'is_liquid': true,
            if (supplierId != null) ...{
              'supplier_id': supplierId,
              'supplier_name': 'Medikal Tedarik',
            },
          },
          'summary': <String, dynamic>{},
        };

    testWidgets('banka hesabina tedarikci baglanir', (tester) async {
      final repo = _repo()
        ..accountHead = bankHead()
        ..maturities = {'items': [], 'totals': {}}
        ..accountTx = []
        ..partners = {'s1': 'Medikal Tedarik'};
      await _pump(tester, CashAccountDetailPage(id: 'bk', repository: repo));

      expect(find.byKey(const ValueKey('supplier-link')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('link-supplier')));
      await tester.pumpAndSettle();
      expect(repo.calls['searchPartners']![1], 'supplier');
      await tester.tap(find.text('Medikal Tedarik'));
      await tester.pumpAndSettle();
      expect(repo.calls['updateCashAccount'], [
        'bk',
        {'supplier_id': 's1'}
      ]);
    });

    testWidgets('bagli hesap bilgisi ve baglantiyi kaldirma onayla',
        (tester) async {
      final repo = _repo()
        ..accountHead = bankHead(supplierId: 's1')
        ..maturities = {'items': [], 'totals': {}}
        ..accountTx = [];
      await _pump(tester, CashAccountDetailPage(id: 'bk', repository: repo));

      expect(find.text('Medikal Tedarik hesabı'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('unlink-supplier')));
      await tester.pumpAndSettle();
      expect(find.text('Tedarikçi bağlantısı kaldırılsın mı?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Bağlantıyı kaldır'));
      await tester.pumpAndSettle();
      expect(repo.calls['updateCashAccount'], [
        'bk',
        {'supplier_id': ''}
      ]);
    });

    testWidgets('nakit kasada baglanti bolumu yok', (tester) async {
      final repo = _repo()
        ..accountHead = {
          'account': {
            'id': 'kasa',
            'name': 'Merkez Kasa',
            'type': 'cash',
            'balance': 0,
            'currency': 'TRY',
            'is_liquid': true
          },
          'summary': <String, dynamic>{},
        }
        ..maturities = {'items': [], 'totals': {}}
        ..accountTx = [];
      await _pump(tester, CashAccountDetailPage(id: 'kasa', repository: repo));
      expect(find.byKey(const ValueKey('supplier-link')), findsNothing);
    });
  });
}
