import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/logic/cost_updates.dart';
import 'package:hanio_app/features/orders/presentation/widgets/cost_update_sheet.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/l10n_app.dart';

CostUpdatePlan _plan() => CostUpdatePlan.fromJson({
      'order_id': 'o1',
      'code': 'ALS-0007',
      'items': [
        {
          'product_id': 'a',
          'product_name': 'Eldiven',
          'quantity': 40,
          'unit': 'kutu',
          'unit_price': 0.25,
          'price_currency': 'USD',
          'current_cost': 9,
          'current_currency': 'TRY',
          'new_cost': 10,
          'new_currency': 'TRY',
          'fx_rate': 40,
          'converted': true,
          'rate_date': '2026-11-10',
          'diff': 1,
          'diff_pct': 11.11,
          'changed': true,
        },
        {
          'product_id': 'b',
          'product_name': 'Maske',
          'quantity': 2,
          'unit_price': 5,
          'price_currency': 'TRY',
          'current_cost': 5,
          'current_currency': 'TRY',
          'new_cost': 5,
          'new_currency': 'TRY',
          'diff': 0,
          'diff_pct': 0,
          'changed': false,
        },
      ],
    });

Widget _host(Widget sheet) =>
    testApp(Scaffold(body: SingleChildScrollView(child: sheet)));

void main() {
  testWidgets('farkli satir secili baslar, uygulama secileni gonderir',
      (tester) async {
    Map<String, dynamic>? sent;
    await tester.pumpWidget(_host(CostUpdateSheet(
      initial: _plan(),
      load: () async => _plan(),
      apply: (b) async {
        sent = b;
        return 1;
      },
    )));
    await tester.pumpAndSettle();

    expect(find.text('Eldiven'), findsOneWidget);
    expect(find.text('Kart: 9,00 TRY'), findsOneWidget);
    expect(find.text('Fatura: 10,00 TRY'), findsOneWidget);
    expect(find.text('+%11,11'), findsOneWidget);
    expect(find.text('Fark yok'), findsOneWidget);
    expect(
        find.text('Alış fiyatı 0,25 USD · 10.11.2026 kuru 40'), findsOneWidget);
    expect(find.text('Maliyetleri güncelle (1)'), findsOneWidget);

    await tester.tap(find.text('Maliyetleri güncelle (1)'));
    await tester.pumpAndSettle();
    expect(sent, {
      'items': [
        {'product_id': 'a', 'cost': 10.0, 'cost_currency': 'TRY'},
      ],
    });
  });

  testWidgets('tumunu sec / secimi temizle', (tester) async {
    await tester.pumpWidget(_host(CostUpdateSheet(
      initial: _plan(),
      load: () async => _plan(),
      apply: (b) async => 0,
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tümünü seç'));
    await tester.pump();
    expect(find.text('Maliyetleri güncelle (2)'), findsOneWidget);
    await tester.tap(find.text('Seçimi temizle'));
    await tester.pump();
    expect(find.text('Maliyetleri güncelle (0)'), findsOneWidget);
  });

  testWidgets('yukleme hatasi tekrar dene ile gosterilir', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_host(CostUpdateSheet(
      load: () async {
        calls++;
        if (calls == 1) throw Exception('ag');
        return _plan();
      },
      apply: (b) async => 0,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Tekrar dene'), findsOneWidget);
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Eldiven'), findsOneWidget);
  });

  testWidgets('kaydetme hatasi panelde gosterilir', (tester) async {
    await tester.pumpWidget(_host(CostUpdateSheet(
      initial: _plan(),
      load: () async => _plan(),
      apply: (b) async => throw Exception('olmadi'),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maliyetleri güncelle (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Maliyetleri güncelle (1)'), findsOneWidget);
    expect(find.byType(CostUpdateSheet), findsOneWidget);
  });

  testWidgets('kur metni: onay tarihinde kur yoksa ve tarih yoksa',
      (tester) async {
    Map<String, dynamic> line(String id, Map<String, dynamic> extra) => {
          'product_id': id,
          'product_name': 'Urun $id',
          'quantity': 1,
          'unit_price': 2,
          'price_currency': 'USD',
          'current_cost': 1,
          'current_currency': 'EUR',
          'new_cost': 1.6,
          'new_currency': 'EUR',
          'fx_rate': 0.8,
          'converted': true,
          'changed': true,
          ...extra,
        };
    final plan = CostUpdatePlan.fromJson({
      'order_id': 'o1',
      'items': [
        line('a', {'rate_date': '2026-12-01', 'rate_fallback': true}),
        line('b', {}),
      ],
    });
    await tester.pumpWidget(_host(CostUpdateSheet(
      initial: plan,
      load: () async => plan,
      apply: (_) async => 0,
    )));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Alış fiyatı 2,00 USD · kur 0,8 (01.12.2026; onay tarihinde kur yoktu)'),
        findsOneWidget);
    expect(find.text('Alış fiyatı 2,00 USD · kur 0,8'), findsOneWidget);
  });
}
