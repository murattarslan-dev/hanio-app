import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/features/orders/presentation/order_form_page.dart';

import '../../support/l10n_app.dart';

import 'mock_order_repository.dart';

/// Genel toplam: (100*10 + 250*4) * 1.2 = 2400.
Map<String, dynamic> _draft({List<Map<String, dynamic>>? installments}) => {
      'direction': 'sale',
      'status': 'draft',
      'customer_id': 'c1',
      'order_date': '2026-10-03T00:00:00Z',
      'currency': 'TRY',
      'items': [
        {
          'product_id': 'p1',
          'name_snapshot': 'Seramik Karo',
          'quantity': 10,
          'unit_price': 100,
          'discount': 0,
          'tax_rate': 20,
          'line_total': 1000,
          'sort_order': 0
        },
        {
          'product_id': 'p2',
          'name_snapshot': 'Derz Dolgu',
          'quantity': 4,
          'unit_price': 250,
          'discount': 0,
          'tax_rate': 20,
          'line_total': 1000,
          'sort_order': 1
        },
      ],
      if (installments != null) 'installments': installments,
    };

Future<void> _pump(WidgetTester tester, MockOrderRepository repo) async {
  tester.view.physicalSize = const Size(700, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/form', routes: [
    GoRoute(
        path: '/form',
        builder: (_, __) => OrderFormPage(id: 'o1', repository: repo)),
    GoRoute(
      path: '/home/m/orders',
      builder: (_, __) => const Text('LISTE'),
      routes: [
        GoRoute(
            path: ':id',
            builder: (_, s) => Text('DETAY ${s.pathParameters['id']}'))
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
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) =>
    _tap(tester, find.text('Kaydet').last);

List<Map<String, dynamic>> _sentPlan(MockOrderRepository repo) {
  final body = repo.calls['update']!.last as Map<String, dynamic>;
  return (body['installments'] as List).cast<Map<String, dynamic>>();
}

/// Takvimdeki taksit tutari alanlari (TRY sonekli).
Finder _amountFields() => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.suffixText == 'TRY');

void main() {
  testWidgets(
      'tek cekim: tek taksit, vade siparis gunu (+1 ay degil), kayitta gonderilir',
      (tester) async {
    final repo = MockOrderRepository(order: _draft());
    await _pump(tester, repo);

    expect(find.text('Ödeme tarihi'), findsOneWidget);
    expect(find.text('03.10.2026'),
        findsNWidgets(3)); // siparis tarihi + odeme tarihi + takvim satiri
    expect(find.text('03.11.2026'), findsNothing);

    await _save(tester);
    expect(_sentPlan(repo), [
      {'seq': 1, 'due_date': '2026-10-03T00:00:00Z', 'amount': 2400.0},
    ]);
  });

  testWidgets('tek cekim tarihi secilebilir', (tester) async {
    final repo = MockOrderRepository(order: _draft());
    await _pump(tester, repo);

    await _tap(tester, find.text('03.10.2026').first);
    await tester.tap(find.text('20'));
    await tester.tap(find.text(_okLabel(tester)));
    await tester.pumpAndSettle();
    expect(find.text('20.10.2026'), findsWidgets);

    await _save(tester);
    expect(_sentPlan(repo).single['due_date'], '2026-10-20T00:00:00Z');
  });

  testWidgets('vadeli: ilk odeme gunu secilir, sonrakiler her ay o gun',
      (tester) async {
    final repo = MockOrderRepository(order: _draft());
    await _pump(tester, repo);
    await _tap(tester, find.text('Vadeli'));

    expect(find.text('İlk ödeme tarihi'), findsOneWidget);
    expect(find.text('03.11.2026'), findsWidgets); // varsayilan +1 ay

    await _tap(tester, find.text('03.11.2026').first);
    await tester.tap(find.text('15'));
    await tester.tap(find.text(_okLabel(tester)));
    await tester.pumpAndSettle();

    expect(find.text('15.11.2026'), findsWidgets);
    expect(find.text('15.12.2026'), findsOneWidget);
    expect(find.text('15.01.2027'), findsOneWidget);

    await _save(tester);
    final plan = _sentPlan(repo);
    expect(plan.map((e) => e['due_date']), [
      '2026-11-15T00:00:00Z',
      '2026-12-15T00:00:00Z',
      '2027-01-15T00:00:00Z'
    ]);
    expect(plan.map((e) => e['amount']), [800.0, 800.0, 800.0]);
  });

  testWidgets('vadeli: bir tutar elle girilince digerleri kalani paylasir',
      (tester) async {
    final repo = MockOrderRepository(order: _draft());
    await _pump(tester, repo);
    await _tap(tester, find.text('Vadeli'));

    await tester.enterText(_amountFields().at(0), '1000');
    await tester.pumpAndSettle();
    await _save(tester);
    expect(_sentPlan(repo).map((e) => e['amount']), [1000.0, 700.0, 700.0]);
  });

  testWidgets('kayitli ozel takvim (tarih + tutar) aynen geri yuklenir',
      (tester) async {
    final repo = MockOrderRepository(
        order: _draft(installments: [
      {'seq': 1, 'due_date': '2026-10-15T00:00:00Z', 'amount': 1500},
      {'seq': 2, 'due_date': '2026-11-28T00:00:00Z', 'amount': 900},
    ]));
    await _pump(tester, repo);

    expect(find.text('İlk ödeme tarihi'), findsOneWidget);
    expect(find.text('15.10.2026'), findsWidgets);
    expect(find.text('28.11.2026'), findsOneWidget);
    expect(find.text('Sıfırla'), findsOneWidget);

    await _save(tester);
    expect(_sentPlan(repo), [
      {'seq': 1, 'due_date': '2026-10-15T00:00:00Z', 'amount': 1500.0},
      {'seq': 2, 'due_date': '2026-11-28T00:00:00Z', 'amount': 900.0},
    ]);
  });

  testWidgets('esit bolunmus kayitli takvim yeni toplama gore yeniden bolunur',
      (tester) async {
    final repo = MockOrderRepository(
        order: _draft(installments: [
      {'seq': 1, 'due_date': '2026-11-03T00:00:00Z', 'amount': 1000},
      {'seq': 2, 'due_date': '2026-12-03T00:00:00Z', 'amount': 1000},
    ]));
    await _pump(tester, repo);
    await _save(tester);
    expect(_sentPlan(repo).map((e) => e['amount']), [1200.0, 1200.0]);
  });

  testWidgets('elle tutarlar toplami tutmazsa kaydedilmez; Esitle ile duzelir',
      (tester) async {
    // Kayitta ozel (esit olmayan) tutarlar 2000; urunler sonradan 2400 olmus.
    final repo = MockOrderRepository(
        order: _draft(installments: [
      {'seq': 1, 'due_date': '2026-11-03T00:00:00Z', 'amount': 1500},
      {'seq': 2, 'due_date': '2026-12-03T00:00:00Z', 'amount': 500},
    ]));
    await _pump(tester, repo);

    // Satir ici uyari (toplamlarla); kayit engellenir ve bildirim gosterilir.
    final inline = find.textContaining('eşit olmalı (');
    expect(inline, findsOneWidget);
    await _save(tester);
    expect(repo.countOf('update'), 0);
    expect(find.text('Taksitlerin toplamı genel toplama eşit olmalı'),
        findsOneWidget);

    // Esitle elle girilen tutarlari siler: once sorulur.
    await _tap(tester, find.text('Eşitle'));
    expect(find.text('Ödeme planı yeniden oluşturulsun mu?'), findsOneWidget);
    await _tap(tester, find.text('Yeniden oluştur'));
    expect(inline, findsNothing);
    await _save(tester);
    expect(_sentPlan(repo).map((e) => e['amount']), [1200.0, 1200.0]);
  });

  testWidgets('taksit sayisi degisince elle girilenler sifirlanir',
      (tester) async {
    final repo = MockOrderRepository(order: _draft());
    await _pump(tester, repo);
    await _tap(tester, find.text('Vadeli'));
    await tester.enterText(_amountFields().at(0), '1000');
    await tester.pumpAndSettle();

    // Vazgecilirse elle girilenler korunur.
    await _tap(tester, find.text('2 taksit'));
    expect(find.text('Ödeme planı yeniden oluşturulsun mu?'), findsOneWidget);
    await _tap(tester, find.text('Vazgeç').last);
    expect(find.text('Sıfırla'), findsOneWidget);

    await _tap(tester, find.text('2 taksit'));
    await _tap(tester, find.text('Yeniden oluştur'));
    expect(find.text('Sıfırla'), findsNothing);
    await _save(tester);
    expect(_sentPlan(repo).map((e) => e['amount']), [1200.0, 1200.0]);
  });

  testWidgets('elle tutar girilince plan toplami ve kalan fark canli gorunur',
      (tester) async {
    final repo = MockOrderRepository(order: _draft());
    await _pump(tester, repo);
    await _tap(tester, find.text('Vadeli'));
    await tester.enterText(_amountFields().at(0), '1000');
    await tester.pumpAndSettle();
    expect(find.textContaining('Kalan fark 0,00 TRY'), findsOneWidget);
  });

  testWidgets(
      'ozel toplam: fark genel iskonto, plan yeni toplama gore, govdede gider',
      (tester) async {
    final repo = MockOrderRepository(order: _draft());
    await _pump(tester, repo);

    final field = find.byWidgetPredicate((w) =>
        w is TextField &&
        (w.decoration?.hintText ?? '').startsWith('Hesaplanan'));
    await tester.ensureVisible(field);

    // Hesaplanandan buyuk toplam kaydedilmez.
    await tester.enterText(field, '2500');
    await tester.pumpAndSettle();
    expect(find.textContaining('büyük olamaz'), findsWidgets);
    await _save(tester);
    expect(repo.countOf('update'), 0);

    await tester.enterText(field, '2000');
    await tester.pumpAndSettle();
    // KDV dahil 2400 -> 2000: genel iskonto 400 / 1,2 = 333,33 (KDV haric).
    expect(find.text('Genel iskonto: 333,33 TRY'), findsOneWidget);

    await _save(tester);
    final body = repo.calls['update']!.last as Map<String, dynamic>;
    expect(body['custom_total'], 2000);
    expect(body['custom_total_includes_vat'], true);
    expect(_sentPlan(repo).single['amount'], 2000);
  });
}

/// Tarih secicinin onay dugmesi (Turkce yerelde "Tamam").
String _okLabel(WidgetTester tester) =>
    MaterialLocalizations.of(tester.element(find.byType(DatePickerDialog)))
        .okButtonLabel;
