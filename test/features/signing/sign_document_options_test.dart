import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/signing/data/sign_document.dart';

void main() {
  Map<String, dynamic> req({String? selected}) => {
        'method': 'link',
        'status': selected == null ? 'viewed' : 'signed',
        if (selected != null) 'selected_option_id': selected,
        'document': {
          'order': {'code': 'ORD-1', 'grand_total': 24, 'currency': 'USD'},
          'contract': {'name': 'Söz', 'body': 'toplam 24 USD'},
          'options': [
            {
              'id': 'a',
              'label': 'Premium',
              'is_recommended': true,
              'order': {
                'code': 'ORD-1',
                'grand_total': 1200,
                'currency': 'TRY'
              },
              'contract': {'name': 'Söz', 'body': 'toplam 1200 TRY'},
            },
            {
              'id': 'c',
              'label': 'Taksitli',
              'order': {
                'code': 'ORD-1',
                'grand_total': 1080,
                'currency': 'TRY'
              },
              'contract': {'name': 'Söz', 'body': 'toplam 1080 TRY'},
            },
          ],
        },
      };

  test('secim yokken belgenin kendi siparisi gosterilir', () {
    final d = SignDocument(req());
    expect(d.options, hasLength(2));
    expect(d.option, isNull);
    expect(d.order['grand_total'], 24);
  });

  test('musterinin secimi siparis ve sozlesmeyi degistirir', () {
    final d = SignDocument(req(), optionId: 'c');
    expect(d.option?['label'], 'Taksitli');
    expect(d.order['grand_total'], 1080);
    expect(d.contract?.body, 'toplam 1080 TRY');
  });

  test('imzali talepte secilen opsiyon esastir', () {
    final d = SignDocument(req(selected: 'a'), optionId: 'c');
    expect(d.optionId, 'a');
    expect(d.order['grand_total'], 1200);
  });

  test('opsiyonsuz belge eskisi gibi', () {
    final d = SignDocument({
      'document': {
        'order': {'grand_total': 5}
      }
    }, optionId: 'x');
    expect(d.options, isEmpty);
    expect(d.order['grand_total'], 5);
  });
}
