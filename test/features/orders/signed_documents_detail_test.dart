import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/presentation/order_detail_page.dart';

import '../../layout/app_fonts.dart';
import '../../layout/fake_api.dart';
import '../../layout/layout_matrix.dart';
import '../../layout/orders_layout_test.dart' show orderFixture, signedRequest;

/// Regresyon: satis bitince (teslim edildi) imzali sozlesme karti kayboluyordu;
/// kart yalniz taslak ve onayli sipariste ciziliyordu. Imzali belge her
/// durumda (onayli, teslim edildi, iptal) siparis detayinda gorunmeli.
FakeApi _api(String status, {String method = 'link'}) => FakeApi()
    .on('/orders/[^/]+', orderFixture(status: status))
    .on('/orders/[^/]+/signature-requests', [signedRequest(method: method)]).on(
        '/returns', []).on('/payments', []).on('/warehouses', []);

void main() {
  setUp(loadAppFonts);
  const narrow = LayoutCase(Size(360, 780), false, 1.0);
  const wide = LayoutCase(Size(1280, 800), false, 1.0);
  for (final status in ['confirmed', 'delivered', 'cancelled']) {
    for (final c in [narrow, wide]) {
      testWidgets('uzaktan imzali belge: $status ${c.id}', (tester) async {
        await pumpLayoutCase(tester, c, const OrderDetailPage(id: 'o1'),
            api: _api(status), hub: false, expectText: 'İmzalı Teklif');
      });
      testWidgets('islak imzali belge: $status ${c.id}', (tester) async {
        await pumpLayoutCase(tester, c, const OrderDetailPage(id: 'o1'),
            api: _api(status, method: 'pdf'),
            hub: false,
            expectText: 'İmzalı Belge');
      });
    }
  }

  testWidgets('teslim edilmis sipariste belge dugmeleri', (tester) async {
    await pumpLayoutCase(tester, narrow, const OrderDetailPage(id: 'o1'),
        api: _api('delivered', method: 'pdf'),
        hub: false,
        expectText: 'İmzaya Gönderilen Teklif', interact: (tester, _) async {
      await tester.scrollUntilVisible(
          find.text('İmzaya Gönderilen Teklif ve Sözleşme'), 150,
          scrollable: find
              .byWidgetPredicate((w) =>
                  w is Scrollable && w.axisDirection == AxisDirection.down)
              .first);
      await tester.drag(find.text('İmzaya Gönderilen Teklif ve Sözleşme'),
          const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(find.text('Görüntüle'), findsNWidgets(2));
      expect(find.text('Gönder'), findsNWidgets(2));
    });
  });
}
