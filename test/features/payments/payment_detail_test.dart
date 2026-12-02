import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/payments/presentation/payment_detail_page.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/x', routes: [
    GoRoute(path: '/x', builder: (_, __) => page),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

Map<String, dynamic> _pay({bool canCancel = true, double unalloc = 0}) => {
      'id': 'p1',
      'code': 'THS-0012',
      'direction': 'in',
      'method': 'eft',
      'amount': 1500,
      'currency': 'TRY',
      'status': 'cleared',
      'received_at': '2026-10-30T00:00:00Z',
      'customer_name': 'Yildiz Yapi',
      'account_name': 'Merkez Kasa',
      'user_name': 'Ali',
      'unallocated_amount': unalloc,
      'can_cancel': canCancel,
      'cancel_block': canCancel ? null : 'alinan cek/senet portfoyde degil',
      'can_allocate': unalloc > 0,
      'allocations': [
        {
          'id': 'a1',
          'order_code': 'ORD-0042',
          'order_currency': 'TRY',
          'seq': 1,
          'due_date': '2026-10-01T00:00:00Z',
          'amount': 1000,
          'payment_amount': 1000,
        }
      ],
      'checks': [],
    };

Future<void> _tap(WidgetTester tester, String text) async {
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('bilgiler, dagitim satiri ve iptal akisi', (tester) async {
    final repo = MockPaymentRepository(details: {'p1': _pay()});
    await _pump(tester, PaymentDetailPage(id: 'p1', repository: repo));

    expect(find.text('THS-0012'), findsOneWidget);
    expect(find.text('Kesinleşti'), findsOneWidget);
    expect(find.text('Merkez Kasa'), findsOneWidget);
    expect(find.text('ORD-0042 · 1. taksit'), findsOneWidget);

    await _tap(tester, 'İptal et');
    expect(find.textContaining('ters kayıtla geri alınır'), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('cancel-reason')), 'yanlis tutar');
    await tester.tap(find.widgetWithText(FilledButton, 'İptal et'));
    await tester.pumpAndSettle();

    expect(repo.calls['cancel'], ['p1', 'yanlis tutar']);
    expect(find.text('İptal edildi'), findsOneWidget);
    expect(find.text('İptal et'), findsNothing);
  });

  testWidgets('iptal edilemezse dugme yok, neden gorunur', (tester) async {
    final repo = MockPaymentRepository(details: {'p1': _pay(canCancel: false)});
    await _pump(tester, PaymentDetailPage(id: 'p1', repository: repo));
    expect(find.text('İptal et'), findsNothing);
    expect(find.textContaining('alinan cek/senet portfoyde degil'),
        findsOneWidget);
  });

  testWidgets('acikta kalan: taksitlere bagla', (tester) async {
    final repo = MockPaymentRepository(details: {'p1': _pay(unalloc: 500)});
    await _pump(tester, PaymentDetailPage(id: 'p1', repository: repo));
    expect(find.text('Açıkta kalan: 500,00 TRY'), findsOneWidget);
    await _tap(tester, 'Taksitlere bağla (en eski vade)');
    expect(repo.calls['allocate'], ['p1', true, null]);
    expect(find.byKey(const ValueKey('unallocated-card')), findsNothing);
  });

  testWidgets('dagitim cozulur (onayla)', (tester) async {
    final repo = MockPaymentRepository(details: {'p1': _pay()});
    await _pump(tester, PaymentDetailPage(id: 'p1', repository: repo));
    await _tap(tester, 'Bağlantıyı kaldır');
    expect(find.text('Taksit bağlantısı kaldırılsın mı?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Bağlantıyı kaldır'));
    await tester.pumpAndSettle();
    expect(repo.calls['releaseAllocation'], ['p1', 'a1']);
  });

  testWidgets('tedarikciye bagli hesap: karsi kayit ve iptal uyarisi',
      (tester) async {
    final repo = MockPaymentRepository(details: {
      'p1': {
        ..._pay(),
        'linked_payment_id': 'p2',
        'linked_code': 'ODM-0003',
        'linked_partner_name': 'Medikal Tedarik',
      }
    });
    await _pump(tester, PaymentDetailPage(id: 'p1', repository: repo));

    expect(find.text('Tedarikçiye ödendi'), findsOneWidget);
    expect(find.text('ODM-0003 · Medikal Tedarik'), findsOneWidget);
    expect(find.byKey(const ValueKey('open-linked-payment')), findsOneWidget);

    await _tap(tester, 'İptal et');
    expect(find.textContaining('Bağlı ODM-0003 kaydı da iptal edilir'),
        findsOneWidget);
  });

  testWidgets('tedarikci odemesi: bizden dusulen vade farki gorunur',
      (tester) async {
    final repo = MockPaymentRepository(details: {
      'p1': {
        ..._pay(),
        'code': 'ODM-0004',
        'direction': 'out',
        'method': 'credit_card',
        'amount': 9200,
        'customer_name': 'Medikal Tedarik',
        'commission_rate': 8,
        'commission_amount': 800,
        'linked_payment_id': 'p0',
        'linked_code': 'THS-0007',
        'linked_partner_name': 'Hastane',
      }
    });
    await _pump(tester, PaymentDetailPage(id: 'p1', repository: repo));
    expect(find.text('Müşteri ödemesi'), findsOneWidget);
    expect(find.text('THS-0007 · Hastane'), findsOneWidget);
    expect(find.text('Vade farkı'), findsOneWidget);
    expect(find.text('800,00 TRY (%8)'), findsOneWidget);
  });
}
