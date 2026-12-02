import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/payments/presentation/payment_form_page.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/x', routes: [
    GoRoute(path: '/x', builder: (_, __) => Scaffold(body: page)),
    GoRoute(path: '/home/m/payments', builder: (_, __) => const Text('LISTE')),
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
        'id': 'linked',
        'name': 'Medikal - Garanti',
        'type': 'bank',
        'supplier_id': 's1',
        'supplier_name': 'Medikal Tedarik'
      },
      {'id': 'bank', 'name': 'Vadesiz Banka', 'type': 'bank'},
    ]);

void main() {
  testWidgets('tahsilat: bagli hesap secilince bilgi kutusu ve govde',
      (tester) async {
    final repo = _repo();
    await _pump(tester, PaymentFormPage(repository: repo, customerId: 'c1'));
    // Otomatik secim bagli hesabi atlar.
    expect(find.text('Vadesiz Banka'), findsOneWidget);
    expect(find.byKey(const ValueKey('supplier-account-info')), findsNothing);

    await tester.enterText(find.byType(TextField).first, '1000');
    final havale = find.text('Havale/EFT').last;
    await tester.ensureVisible(havale);
    await tester.tap(havale);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vadesiz Banka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medikal - Garanti').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('supplier-account-info')), findsOneWidget);
    expect(find.textContaining('Medikal Tedarik için aynı tutarda ödeme'),
        findsOneWidget);

    final save = find.text('Kaydet').last;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final body = repo.calls['create']!.single as Map<String, dynamic>;
    expect(body['target_account_id'], 'linked');
    expect(body['method'], 'eft');
  });

  testWidgets('odeme: bagli hesap listede yok', (tester) async {
    await _pump(
        tester,
        PaymentFormPage(
            repository: _repo(), customerId: 's1', direction: 'out'));
    await tester.tap(find.text('Vadesiz Banka'));
    await tester.pumpAndSettle();
    expect(find.text('Medikal - Garanti'), findsNothing);
  });

  testWidgets('kart: tedarikci POS secilir, komisyon onizlemesi yok',
      (tester) async {
    final repo = MockPaymentRepository(accounts: [
      {'id': 'bank', 'name': 'Vadesiz Banka', 'type': 'bank'},
      {
        'id': 'spos',
        'name': 'Medikal POS',
        'type': 'credit_card',
        'commission_rate': 3,
        'supplier_id': 's1',
        'supplier_name': 'Medikal Tedarik'
      },
    ]);
    await _pump(tester, PaymentFormPage(repository: repo, customerId: 'c1'));
    await tester.enterText(find.byType(TextField).first, '500');
    final kart = find.text('Kart').last;
    await tester.ensureVisible(kart);
    await tester.tap(kart);
    await tester.pumpAndSettle();
    // Kendi POS'u yok: bagli POS otomatik secilmez, kullanici secer.
    await tester.tap(find.text('Vadesiz Banka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medikal POS').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('supplier-account-info')), findsOneWidget);
    expect(find.text('Tek çekim'), findsNothing);

    final save = find.text('Kaydet').last;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final body = repo.calls['create']!.single as Map<String, dynamic>;
    expect(body['target_account_id'], 'spos');
    expect(body['method'], 'credit_card');
    expect(body.containsKey('card_installments'), isFalse);
  });
}
