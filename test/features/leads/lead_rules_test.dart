import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/leads/logic/lead_rules.dart';

void main() {
  test('leadValueText: bos/0 deger gosterilmez, para birimi eklenir', () {
    expect(leadValueText({}), isNull);
    expect(leadValueText({'estimated_value': 0}), isNull);
    expect(leadValueText({'estimated_value': null, 'currency': 'USD'}), isNull);
    expect(leadValueText({'estimated_value': 1250}), '1.250,00 TRY');
    expect(leadValueText({'estimated_value': '99.5', 'currency': 'EUR'}),
        '99,50 EUR');
  });

  test('leadStatusTone: kaybedildi her yerde olumsuz', () {
    expect(leadStatusTone('lost'), LeadTone.negative);
    expect(leadStatusTone('won'), LeadTone.positive);
    expect(leadStatusTone('proposal'), LeadTone.proposal);
    expect(leadStatusTone('new'), LeadTone.neutral);
  });
}
