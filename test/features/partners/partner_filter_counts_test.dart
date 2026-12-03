import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/partners/data/partner_insights.dart';

void main() {
  test('GET /customers/stats yaniti cip sayaclarina donusur', () {
    final c = PartnerFilterCounts.fromJson(
        {'all': 128, 'customer': 112, 'supplier': 21, 'overdue': 9});
    expect(c.of('all'), 128);
    expect(c.of('customer'), 112);
    expect(c.of('supplier'), 21);
    expect(c.of('debtor'), 9); // Borclu cipi = API overdue
  });

  test('eksik ya da bos alan 0 sayilir', () {
    final c = PartnerFilterCounts.fromJson({'all': 3, 'customer': null});
    expect(c.all, 3);
    expect(c.customer, 0);
    expect(c.supplier, 0);
    expect(c.debtor, 0);
  });
}
