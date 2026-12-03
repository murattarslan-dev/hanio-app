import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/logic/cost_updates.dart';

Map<String, dynamic> _line(String id,
        {double cur = 10,
        String curCcy = 'TRY',
        double next = 10,
        String nextCcy = 'TRY',
        double? diff,
        double? pct,
        bool changed = false}) =>
    {
      'product_id': id,
      'product_name': 'Urun $id',
      'quantity': 4,
      'unit_price': next,
      'price_currency': nextCcy,
      'current_cost': cur,
      'current_currency': curCcy,
      'new_cost': next,
      'new_currency': nextCcy,
      'fx_rate': 1,
      if (diff != null) 'diff': diff,
      if (pct != null) 'diff_pct': pct,
      'changed': changed,
    };

void main() {
  test('offersCostUpdate yalniz onayli/teslim alis', () {
    expect(offersCostUpdate({'direction': 'purchase', 'status': 'confirmed'}),
        isTrue);
    expect(offersCostUpdate({'direction': 'purchase', 'status': 'delivered'}),
        isTrue);
    expect(offersCostUpdate({'direction': 'purchase', 'status': 'draft'}),
        isFalse);
    expect(offersCostUpdate({'direction': 'purchase', 'status': 'cancelled'}),
        isFalse);
    expect(offersCostUpdate({'direction': 'sale', 'status': 'confirmed'}),
        isFalse);
  });

  test('plan ayristirma, varsayilan secim ve govde', () {
    final plan = CostUpdatePlan.fromJson({
      'order_id': 'o1',
      'code': 'ALS-0001',
      'items': [
        _line('a', next: 9, diff: -1, pct: -10, changed: true),
        _line('b', diff: 0, pct: 0),
        _line('c', curCcy: 'TRY', next: 2.5, nextCcy: 'USD', changed: true),
      ],
    });
    expect(plan.code, 'ALS-0001');
    expect(plan.lines, hasLength(3));
    expect(plan.hasChanges, isTrue);
    expect(plan.lines[2].currencyChanges, isTrue);
    expect(plan.lines[0].rateDate, '');
    expect(plan.lines[0].rateFallback, isFalse);
    final dated = CostUpdateLine.fromJson(
        {..._line('d'), 'rate_date': '2026-11-10', 'rate_fallback': true});
    expect(dated.rateDate, '2026-11-10');
    expect(dated.rateFallback, isTrue);

    final sel = defaultCostSelection(plan.lines);
    expect(sel, {'a', 'c'});
    expect(costUpdateBody(plan.lines, sel), {
      'items': [
        {'product_id': 'a', 'cost': 9.0, 'cost_currency': 'TRY'},
        {'product_id': 'c', 'cost': 2.5, 'cost_currency': 'USD'},
      ],
    });
    expect(costUpdateBody(plan.lines, {}), {'items': <Map>[]});
  });

  test('fark yok: varsayilan secim bos', () {
    final plan = CostUpdatePlan.fromJson({
      'order_id': 'o1',
      'items': [_line('b', diff: 0, pct: 0)],
    });
    expect(plan.hasChanges, isFalse);
    expect(defaultCostSelection(plan.lines), isEmpty);
  });

  test('costTrend', () {
    CostUpdateLine l(Map<String, dynamic> j) => CostUpdateLine.fromJson(j);
    expect(costTrend(l(_line('a', diff: 1, changed: true))), 1);
    expect(costTrend(l(_line('a', diff: -0.5, changed: true))), -1);
    expect(costTrend(l(_line('a', diff: 0.001))), 0);
    expect(costTrend(l(_line('a'))), 0); // diff yok
    expect(costTrend(l(_line('a', nextCcy: 'USD', diff: 3))), 0);
  });
}
