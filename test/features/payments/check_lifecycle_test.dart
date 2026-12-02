import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/auth/data/models/user.dart';
import 'package:hanio_app/features/payments/presentation/cash_account_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/cash_accounts_page.dart';
import 'package:hanio_app/features/payments/presentation/check_detail_page.dart';
import 'package:hanio_app/features/payments/presentation/widgets/check_action_dialog.dart';
import 'package:hanio_app/features/payments/presentation/widgets/transfer_dialog.dart';
import 'package:hanio_app/l10n/l10n.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(800, 2600);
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
              builder: (_, s) => Text('ODEME ${s.pathParameters['id']}')),
        ]),
  ]);
  await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light(),
      locale: testLocale,
      supportedLocales: const [testLocale],
      localizationsDelegates: testLocalizationsDelegates,
      routerConfig: router));
  await tester.pumpAndSettle();
}

const _accounts = [
  {'id': 'pf', 'name': 'Portföy', 'type': 'check_portfolio'},
  {'id': 'k1', 'name': 'Merkez Kasa', 'type': 'cash', 'currency': 'TRY'},
  {'id': 'b1', 'name': 'Ziraat', 'type': 'bank', 'currency': 'TRY'},
  {'id': 'old', 'name': 'Eski', 'type': 'bank', 'is_active': false},
];

Map<String, dynamic> _detail(String status,
        {List<String> actions = const [],
        List<Map<String, dynamic>> events = const []}) =>
    {
      'check': {...sampleNote('1', status: status), 'deposit_account_id': 'b1'},
      'attachments': [],
      'events': events,
      'actions': actions,
    };

void main() {
  group('saf yardimcilar', () {
    final accs = checkActionAccounts(
        [for (final a in _accounts) Map<String, dynamic>.from(a)]);

    test('portfoy ve pasif hesaplar secilemez', () {
      expect(accs.map((a) => a['id']), ['k1', 'b1']);
    });

    test('tahsile vermede banka, tahsilde tahsile verilen hesap', () {
      expect(checkActionDefaultAccount('deposit', {}, accs), 'b1');
      expect(
          checkActionDefaultAccount(
              'collect', {'deposit_account_id': 'b1'}, accs),
          'b1');
      expect(checkActionDefaultAccount('collect', {}, accs), 'k1');
      expect(checkActionDefaultAccount('deposit', {}, const []), isNull);
    });

    test('teslim hedefi: sahipsiz kasa/banka, ayni para birimi', () {
      final src = {'id': 's', 'currency': 'TRY'};
      expect(isHandoverTarget({'id': 'k', 'type': 'cash'}, src), isTrue);
      expect(
          isHandoverTarget(
              {'id': 'k', 'type': 'cash', 'owner_user_id': 'u2'}, src),
          isFalse);
      expect(
          isHandoverTarget({'id': 'k', 'type': 'credit_card'}, src), isFalse);
      expect(isHandoverTarget({'id': 's', 'type': 'cash'}, src), isFalse);
      expect(
          isHandoverTarget({'id': 'k', 'type': 'bank', 'currency': 'USD'}, src),
          isFalse);
    });

    test('temsilci etiketi ve teslim izni', () {
      expect(
          cashOwnerLabel(lookupAppLocalizations(testLocale),
              {'owner_user_id': 'u1', 'owner_name': 'Ali'}),
          'Temsilci: Ali');
      expect(
          cashOwnerLabel(
              lookupAppLocalizations(testLocale), {'owner_user_id': null}),
          isNull);
      final acc = {'owner_user_id': 'u1', 'type': 'cash', 'balance': 500};
      expect(canHandOver(acc, 'u1'), isTrue);
      expect(canHandOver(acc, 'u2'), isFalse);
      expect(canHandOver({...acc, 'balance': 0}, 'u1'), isFalse);
      expect(canHandOver({...acc, 'type': 'bank'}, 'u1'), isFalse);
    });
  });

  group('CheckDetailPage aksiyonlari', () {
    testWidgets('tahsile ver: banka secili gelir, checkAction cagrilir',
        (tester) async {
      final repo = MockPaymentRepository(
        accounts: [for (final a in _accounts) Map<String, dynamic>.from(a)],
        details: {
          '1':
              _detail('in_portfolio', actions: ['deposit', 'collect', 'bounce'])
        },
      );
      await _pump(tester, CheckDetailPage(id: '1', repository: repo));

      expect(find.text('Bankaya tahsile ver'), findsOneWidget);
      expect(find.text('Tahsil edildi olarak işaretle'), findsOneWidget);
      expect(find.byKey(const ValueKey('check-action-return')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('check-action-deposit')));
      await tester.pumpAndSettle();
      expect(find.text('Tahsile verilen banka'), findsOneWidget);
      expect(find.text('Portföy'), findsNothing);
      await tester.enterText(
          find.widgetWithText(TextField, 'Not (isteğe bağlı)'), 'Ziraat şube');
      await tester
          .tap(find.widgetWithText(FilledButton, 'Bankaya tahsile ver'));
      await tester.pumpAndSettle();

      final call = repo.calls['checkAction']!;
      expect(call[0], '1');
      expect(call[1], 'deposit');
      expect(call[2], 'b1');
      expect(call[3], 'Ziraat şube');
    });

    testWidgets('karsiliksiz: onay metni gosterilir, vazgecince cagri yok',
        (tester) async {
      final repo = MockPaymentRepository(details: {
        '1': _detail('in_portfolio', actions: ['bounce'])
      });
      await _pump(tester, CheckDetailPage(id: '1', repository: repo));

      await tester.tap(find.byKey(const ValueKey('check-action-bounce')));
      await tester.pumpAndSettle();
      expect(find.textContaining('yeniden borçlanır'), findsOneWidget);
      expect(find.text('Tahsile verilen banka'), findsNothing);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(repo.countOf('checkAction'), 0);

      await tester.tap(find.byKey(const ValueKey('check-action-bounce')));
      await tester.pumpAndSettle();
      await tester.tap(
          find.widgetWithText(FilledButton, 'Karşılıksız olarak işaretle'));
      await tester.pumpAndSettle();
      expect(repo.calls['checkAction']![1], 'bounce');
      expect(repo.calls['checkAction']![2], isNull);
    });

    testWidgets('gecmis zaman cizelgesi', (tester) async {
      final repo = MockPaymentRepository(details: {
        '1': _detail('deposited', actions: [
          'collect',
          'bounce'
        ], events: [
          {
            'action': 'receive',
            'occurred_at': '2026-10-01T10:00:00Z',
            'user_name': 'Ayse'
          },
          {
            'action': 'deposit',
            'occurred_at': '2026-10-05T10:00:00Z',
            'user_name': 'Ali',
            'account_name': 'Ziraat',
            'note': 'şubeye verildi'
          },
        ])
      });
      await _pump(tester, CheckDetailPage(id: '1', repository: repo));

      expect(find.byType(CheckEventTimeline), findsOneWidget);
      expect(find.text('Portföye alındı'), findsOneWidget);
      expect(find.text('Bankaya tahsile verildi'), findsOneWidget);
      expect(find.text('5 Eki 2026 · Ali · Ziraat'), findsOneWidget);
      expect(find.text('şubeye verildi'), findsOneWidget);
      expect(find.text('Tahsilde'), findsOneWidget);
    });
  });

  group('Temsilci kasasi', () {
    const me = User(
        id: 'u1', companyId: 'c', email: 'a@b', name: 'Ali', role: 'employee');

    MockPaymentRepository repo(Map<String, dynamic> account) =>
        MockPaymentRepository(accounts: [
          account,
          {'id': 'merkez', 'name': 'Merkez Kasa', 'type': 'cash'},
        ])
          ..accountHead = {'account': account, 'summary': const {}};

    testWidgets('kendi kasasinda "Kasaya teslim et" acilir, komisyon yok',
        (tester) async {
      final r = repo({
        'id': 'tk',
        'name': 'Ali Kasası',
        'type': 'cash',
        'balance': 1200,
        'currency': 'TRY',
        'is_liquid': true,
        'owner_user_id': 'u1',
        'owner_name': 'Ali',
      });
      await _pump(tester,
          CashAccountDetailPage(id: 'tk', repository: r, currentUser: me));

      expect(
          find.text(
              'Ali · bu kullanıcının tahsilatları varsayılan olarak bu kasaya girer.'),
          findsOneWidget);
      expect(find.byKey(const ValueKey('assign-owner')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('handover')));
      await tester.pumpAndSettle();
      expect(find.text('Teslim edilen kasa'), findsOneWidget);
      expect(find.text('Oran (%)'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Teslim et'));
      await tester.pumpAndSettle();
      final body = r.calls['createTransfer']!.single as Map<String, dynamic>;
      expect(body['from_account_id'], 'tk');
      expect(body['to_account_id'], 'merkez');
      expect(body['amount'], 1200);
      expect(body['commission_rate'], 0);
    });

    testWidgets('baskasinin kasasinda teslim yok; sirket sahibi temsilci atar',
        (tester) async {
      final r = repo({
        'id': 'tk',
        'name': 'Ali Kasası',
        'type': 'cash',
        'balance': 1200,
        'currency': 'TRY',
        'is_liquid': true,
      })
        ..users_ = [
          {'id': 'u2', 'name': 'Veli'}
        ];
      const owner = User(
          id: 'o1', companyId: 'c', email: 'o@b', name: 'Sahip', role: 'owner');
      await _pump(tester,
          CashAccountDetailPage(id: 'tk', repository: r, currentUser: owner));

      expect(find.byKey(const ValueKey('handover')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('assign-owner')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('owner-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Veli').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(r.calls['updateCashAccount'], [
        'tk',
        {'owner_user_id': 'u2'}
      ]);
    });
  });
}
