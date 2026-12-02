import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/payments/presentation/collections_page.dart';

import '../../support/l10n_app.dart';
import 'mock_payment_repository.dart';

Map<String, dynamic> _item(String id, String name,
        {num overdue = 0, int days = 0, Map<String, dynamic>? promise}) =>
    {
      'customer_id': id,
      'name': name,
      'assigned_user_name': 'Ayşe',
      'open_amount': 5000,
      'overdue_amount': overdue,
      'due_week_amount': 1200,
      'days_overdue': days,
      'bucket': days > 60 ? '60_plus' : (days > 30 ? '31_60' : '0_30'),
      if (promise != null) 'promise': promise,
      'last_note': {
        'note': 'Cuma arayacak',
        'user_name': 'Ayşe',
        'kind': 'note'
      },
    };

Future<void> _pump(WidgetTester tester, MockPaymentRepository repo) async {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/x', routes: [
    GoRoute(path: '/x', builder: (_, __) => CollectionsPage(repository: repo)),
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
  testWidgets('kartlar, toplamlar ve varsayilan "vadesi gecen" filtresi',
      (tester) async {
    final repo = MockPaymentRepository()
      ..collectionItems = [
        _item('c1', 'Yildiz Yapi', overdue: 3000, days: 45, promise: {
          'id': 'n1',
          'date': '2026-10-28',
          'amount': 1500,
          'state': 'late'
        }),
      ]
      ..collectionTotals = {
        'customers': 1,
        'overdue_amount': 3000,
        'due_week_amount': 1200,
        'promises_today': 0,
        'late_promises': 1,
      };
    await _pump(tester, repo);

    expect(repo.calls['collections'], ['overdue', '', false]);
    expect(find.text('Yildiz Yapi'), findsOneWidget);
    expect(find.text('45 gün gecikmiş · Ayşe'), findsOneWidget);
    expect(find.text('31-60 gün'), findsWidgets);
    expect(find.text('Söz geçti'), findsOneWidget);
    expect(find.text('Söz: 28.10.2026 · 1.500,00 TRY'), findsOneWidget);
    expect(find.text('3.000,00 TRY'), findsWidgets);
    expect(find.text('0 / 1'), findsOneWidget);
    expect(find.text('Tahsilat al'), findsOneWidget);

    await tester.tap(find.text('7 gün'));
    await tester.pumpAndSettle();
    expect(repo.calls['collections'], ['week', '', false]);

    await tester.tap(find.byKey(const ValueKey('mine')));
    await tester.pumpAndSettle();
    expect(repo.calls['collections'], ['week', '', true]);
  });

  testWidgets('bos liste mesaji', (tester) async {
    await _pump(tester, MockPaymentRepository());
    expect(find.text('Takip edilecek alacak yok'), findsOneWidget);
  });

  testWidgets('soz formu: dogrulama ve kayit govdesi', (tester) async {
    final repo = MockPaymentRepository()
      ..collectionItems = [_item('c1', 'Yildiz Yapi', overdue: 100, days: 3)];
    await _pump(tester, repo);

    await tester.tap(find.text('Not / söz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sözü kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Söz tarihi seç'), findsOneWidget);
    expect(repo.countOf('createCollectionNote'), 0);

    await tester.tap(find.byKey(const ValueKey('promise-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sözü kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Tutar gir'), findsOneWidget);

    await tester.enterText(
        find.byKey(const ValueKey('promise-amount')), '2.500,50');
    await tester.enterText(
        find.byKey(const ValueKey('collection-note')), 'EFT yapacak');
    await tester.tap(find.text('Sözü kaydet'));
    await tester.pumpAndSettle();

    final body =
        repo.calls['createCollectionNote']!.single as Map<String, dynamic>;
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    expect(body, {
      'customer_id': 'c1',
      'kind': 'promise',
      'note': 'EFT yapacak',
      'promise_date': '${now.year}-${two(now.month)}-${two(now.day)}',
      'promise_amount': 2500.5,
    });
  });

  testWidgets(
      'acik soz tutuldu olarak isaretlenir (geri alinir), not geri cekilir',
      (tester) async {
    final repo = MockPaymentRepository()
      ..collectionItems = [_item('c1', 'Yildiz Yapi', overdue: 100, days: 3)]
      ..notes = {
        'c1': [
          {
            'id': 'n1',
            'kind': 'promise',
            'status': 'open',
            'state': 'upcoming',
            'promise_date': '2026-11-06',
            'promise_amount': 5000,
            'created_at': '2026-10-30T10:00:00Z',
            'user_name': 'Ayşe',
          },
          {
            'id': 'n2',
            'kind': 'note',
            'status': 'open',
            'state': 'open',
            'note': 'Muhasebe ile görüşüldü',
            'created_at': '2026-10-29T10:00:00Z',
          },
        ]
      };
    await _pump(tester, repo);

    await tester.tap(find.text('Yildiz Yapi'));
    await tester.pumpAndSettle();
    expect(find.text('Söz: 06.11.2026 · 5.000,00 TRY'), findsOneWidget);
    expect(find.text('Muhasebe ile görüşüldü'), findsOneWidget);

    await tester.ensureVisible(find.text('Tutuldu'));
    await tester.tap(find.text('Tutuldu'));
    await tester.pumpAndSettle();
    // Onay sorulmaz: hemen islenir, "Geri al" ile geri alinabilir.
    expect(find.text('Söz tutuldu olarak işaretlensin mi?'), findsNothing);
    expect(repo.calls['updateCollectionNote'], ['n1', 'kept']);
    expect(find.text('Söz tutuldu olarak işaretlendi'), findsOneWidget);
    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(repo.calls['updateCollectionNote'], ['n1', 'open']);

    await tester.ensureVisible(find.text('Geri çek').last);
    await tester.tap(find.text('Geri çek').last);
    await tester.pumpAndSettle();
    expect(repo.calls['updateCollectionNote'], ['n2', 'cancelled']);
    expect(find.text('Not geri çekildi'), findsOneWidget);
  });

  testWidgets(
      'beklenen duzenli tahsilatlar tahmin etiketiyle, toplama girmeden',
      (tester) async {
    final repo = MockPaymentRepository()
      ..collectionItems = []
      ..collectionTotals = {
        'overdue_amount': 0,
        'due_week_amount': 0,
        'customers': 0
      }
      ..forecastItems = [
        {
          'date': '2026-11-28',
          'label': 'Faiz geliri',
          'direction': 'in',
          'kind': 'income',
          'amount': 6400
        },
        {
          'date': '2026-11-05',
          'label': 'Kira',
          'direction': 'out',
          'kind': 'expense',
          'amount': 24000
        },
      ];
    await _pump(tester, repo);
    expect(repo.calls['forecast'], [30, 'in']);
    expect(find.byKey(const ValueKey('collections-forecast')), findsOneWidget);
    expect(find.text('28 Kas · Faiz geliri'), findsOneWidget);
    expect(find.text('Kira'), findsNothing);
    expect(find.text('Tahmin'), findsOneWidget);
    // Ust toplamlar degismez.
    expect(find.text('0,00 TRY'), findsWidgets);
  });
}
