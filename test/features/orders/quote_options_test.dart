import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/logic/quote_options.dart';

void main() {
  test('etiket bossa harf, bosluklar kirpilir', () {
    expect(optionDisplayLabel('  Premium   set ', 0), 'Premium set');
    expect(optionDisplayLabel('', 1), 'B');
    expect(optionDisplayLabel(null, 3), 'D');
  });

  test('en dusuk opsiyon TRY karsiligina gore, esitlikte ilk', () {
    expect(lowestOptionIndex([48240, 34680, 39900]), 1);
    expect(lowestOptionIndex([100, 100]), 0);
    expect(lowestOptionIndex(const []), -1);
  });

  final order = <String, dynamic>{
    'id': 'o1',
    'currency': 'USD',
    'grand_total': 24,
    'selected_option_id': 'a',
    'options': [
      {
        'id': 'b',
        'sort_order': 1,
        'label': 'B',
        'status': 'declined',
        'currency': 'USD',
        'fx_rate_to_try': 40,
        'grand_total': 24,
        'lines': {
          'items': [
            {'name_snapshot': 'Implant B'}
          ],
          'installments': [{}, {}],
        },
      },
      {
        'id': 'a',
        'sort_order': 0,
        'label': 'Premium',
        'status': 'selected',
        'currency': 'TRY',
        'grand_total': 1200,
        'lines': {
          'items': [],
          'installments': [{}]
        },
      },
    ],
  };

  test('opsiyonlar siraya dizilir, secilen/secilmeyen ayrilir', () {
    expect(orderOptions(order).map((o) => o['id']), ['a', 'b']);
    expect(hasQuoteOptions(order), isTrue);
    expect(hasQuoteOptions({'options': []}), isFalse);
    expect(selectedOption(order)?['label'], 'Premium');
    expect(declinedOptions(order).map((o) => o['id']), ['b']);
  });

  test('opsiyon siparis bicimine cevrilir', () {
    final b = orderOptions(order)[1];
    final m = optionAsOrder(order, b);
    expect(m['currency'], 'USD');
    expect(m['grand_total'], 24);
    expect((m['items'] as List).single['name_snapshot'], 'Implant B');
    expect(optionTotalTry(b), 960);
    expect(optionItemCount(b), 1);
    expect(optionInstallmentCount(b), 2);
  });
}
