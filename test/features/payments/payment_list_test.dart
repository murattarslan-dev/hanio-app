import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/payments/logic/payment_filter.dart';
import 'package:hanio_app/features/payments/presentation/payments_list_page.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

Future<void> _pump(WidgetTester tester, Widget page,
    {Size size = const Size(420, 1600)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/x', routes: [
    GoRoute(path: '/x', builder: (_, __) => page),
    GoRoute(
        path: '/home/m/payments/:id',
        builder: (_, s) => Text('ODEME ${s.pathParameters['id']}')),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

MockPaymentRepository _repo() => MockPaymentRepository()
  ..payments = [
    {
      'id': 'p1',
      'code': 'THS-0012',
      'direction': 'in',
      'method': 'eft',
      'amount': 1500,
      'currency': 'TRY',
      'status': 'cleared',
      'received_at': '2026-10-30T00:00:00Z',
      'customer_name': 'Yildiz Yapi',
      'user_name': 'Ali',
      'unallocated_amount': 500,
    },
    {
      'id': 'p2',
      'code': 'THS-0011',
      'direction': 'in',
      'method': 'cash',
      'amount': 200,
      'currency': 'TRY',
      'status': 'cancelled',
      'received_at': '2026-10-29T00:00:00Z',
      'customer_name': 'Ege Toptan',
      'unallocated_amount': 0,
    },
  ]
  ..summaryData = {
    'totals': {'in': 1500, 'out': 0, 'count': 1, 'unallocated': 500},
    'net': 1500,
    'by_method': [
      {'direction': 'in', 'method': 'eft', 'count': 1, 'amount': 1500}
    ],
    'by_account': [],
    'cancelled_count': 1,
  };

void main() {
  testWidgets('mobil: kod, cari adi, rozetler ve gun sonu ozeti',
      (tester) async {
    final repo = _repo();
    await _pump(tester, PaymentsListPage(repository: repo));

    expect(find.text('Yildiz Yapi'), findsOneWidget);
    expect(find.textContaining('THS-0012'), findsOneWidget);
    expect(find.textContaining('Ali'), findsWidgets);
    expect(find.text('Açıkta 500,00 TRY'), findsOneWidget);
    expect(find.text('İptal'), findsOneWidget);
    expect(find.text('Gün sonu · bugün'), findsOneWidget);
    expect(find.text('1 iptal (toplama girmez)', findRichText: true),
        findsNothing);
    expect(find.textContaining('1 iptal'), findsOneWidget);
    // Ozet bugune ait: from/to bugun.
    final f = repo.calls['summary']!.single as PaymentFilter;
    expect(f.from, isNotNull);
    expect(f.from, f.to);

    await tester.tap(find.text('Yildiz Yapi'));
    await tester.pumpAndSettle();
    expect(find.text('ODEME p1'), findsOneWidget);
  });

  testWidgets('hizli cipler filtreyi sunucuya gonderir', (tester) async {
    final repo = _repo();
    await _pump(tester, PaymentsListPage(repository: repo));

    await tester.ensureVisible(find.text('İptal edilen'));
    await tester.tap(find.text('İptal edilen'));
    await tester.pumpAndSettle();
    var f = repo.calls['list']!.first as PaymentFilter;
    expect(f.status, 'cancelled');

    await tester.ensureVisible(find.text('Açıkta kalan'));
    await tester.tap(find.text('Açıkta kalan'));
    await tester.pumpAndSettle();
    f = repo.calls['list']!.first as PaymentFilter;
    expect(f.unallocated, isTrue);
    expect(f.status, 'cancelled');

    await tester.enterText(
        find.byKey(const ValueKey('payment-search')), 'THS-0012');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    f = repo.calls['list']!.first as PaymentFilter;
    expect(f.q, 'THS-0012');
  });

  testWidgets('genis: tablo satirinda kod ve kaydeden', (tester) async {
    await _pump(tester, PaymentsListPage(repository: _repo()),
        size: const Size(1400, 1000));
    expect(find.text('THS-0012'), findsOneWidget);
    expect(find.text('KAYDEDEN'), findsOneWidget);
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Tahsilat takibi'), findsOneWidget);
  });
}
