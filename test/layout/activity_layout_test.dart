import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/activity/activity_module.dart';
import 'package:hanio_app/features/activity/presentation/activity_page.dart';

import 'fake_api.dart';
import 'fixtures.dart';
import 'layout_matrix.dart';

Map<String, dynamic> _row(String id, String module, String kind,
        {String status = 'confirmed', bool cancelled = false}) =>
    {
      'module': module,
      'id': id,
      'code': 'SIP-2026-0000042',
      'kind': kind,
      'title': kLongProduct,
      'partner_id': 'c1',
      'partner_name': kLongName,
      'amount': kAmount,
      'currency': 'TRY',
      'at': kDate,
      'created_at': kDate,
      'user_id': 'u1',
      'user_name': kLongUser,
      'status': cancelled ? 'cancelled' : status,
      'state': cancelled ? 'cancelled' : 'active',
      'can_cancel': !cancelled,
      'can_reactivate': cancelled,
      'can_delete': cancelled,
    };

final _rows = [
  _row('o1', 'order', 'sale', status: 'delivered'),
  _row('o2', 'order', 'quote', cancelled: true),
  _row('p1', 'payment', 'out:expense', status: 'cleared'),
  _row('r1', 'return', 'exchange:sale', status: 'active'),
  _row('s1', 'receipt', 'receipt', status: 'active'),
  _row('v1', 'visit', 'planned', status: 'planned'),
  _row('pr1', 'product', 'Implant', status: 'passive', cancelled: true),
  _row('m1', 'movement', 'adjustment', status: 'active'),
];

FakeApi _api({Map<String, dynamic>? preview, List<String>? posted}) =>
    FakeApi().on('/activity', _rows,
        meta: {'total': 45, 'page': 1, 'limit': 20}).on('/companies/users', [
      {'id': 'u1', 'name': kLongUser}
    ]).onWith('/activity/[^/]+/[^/]+/preview', (o) {
      return preview ??
          {
            'action': 'cancel',
            'allowed': true,
            'effects': [
              {
                'kind': 'cancel',
                'message': 'IAD-0001 iade/degisim kaydi da iptal edilir',
                'ref': {'module': 'return', 'id': 'r9', 'code': 'IAD-0001'}
              },
              {'kind': 'stock', 'message': '1 teslimat geri alinir'},
            ],
            'blockers': [],
            'notes': [],
            'optional': [],
          };
    }, method: 'POST').onWith('/activity/[^/]+/[^/]+/cancel', (o) {
      posted?.add(o.path);
      return {'action': 'cancel'};
    }, method: 'POST');

void main() {
  layoutMatrix('islem gecmisi', () => const ActivityPage(),
      api: _api, expectText: kLongName);

  layoutMatrix('islem gecmisi: filtre paneli', () => const ActivityPage(),
      api: _api,
      sizes: const [Size(320, 640), Size(1280, 800)],
      expectText: kLongName, interact: (tester, c) async {
    await tester.tap(find.byKey(const ValueKey('activity-filter')));
    await settle(tester);
    expect(find.text('Filtrele'), findsOneWidget);
  });

  testWidgets('iptal: onizlemedeki zincir onay penceresinde, onayda istek',
      (tester) async {
    final posted = <String>[];
    await pumpLayoutCase(
      tester,
      const LayoutCase(Size(360, 780), false, 1.0),
      const ActivityPage(),
      api: _api(posted: posted),
      expectText: kLongName,
      interact: (tester, c) async {
        await tester.tap(find.byKey(const ValueKey('activity-menu-o1')));
        await settle(tester);
        await tester.tap(find.text('İptal et').last);
        await settle(tester);
        expect(find.textContaining('IAD-0001 iade/degisim'), findsOneWidget);
        expect(find.text('Birlikte etkilenecek kayıtlar'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'İptal et'));
        await settle(tester);
      },
    );
    expect(posted, ['/activity/order/o1/cancel']);
  });

  testWidgets('engel: gerekceler gosterilir, istek atilmaz', (tester) async {
    final posted = <String>[];
    await pumpLayoutCase(
      tester,
      const LayoutCase(Size(360, 780), false, 1.0),
      const ActivityPage(),
      api: _api(posted: posted, preview: {
        'action': 'cancel',
        'allowed': false,
        'effects': [],
        'blockers': [
          {
            'code': 'insufficient_stock',
            'message': 'Vida: Merkez deposunda 12 adet var, 20 gerekiyor'
          }
        ],
      }),
      expectText: kLongName,
      interact: (tester, c) async {
        await tester.tap(find.byKey(const ValueKey('activity-menu-o1')));
        await settle(tester);
        await tester.tap(find.text('İptal et').last);
        await settle(tester);
        expect(find.text('İşlem yapılamıyor'), findsOneWidget);
        expect(
            find.textContaining('12 adet var, 20 gerekiyor'), findsOneWidget);
        await tester.tap(find.text('Kapat'));
        await settle(tester);
      },
    );
    expect(posted, isEmpty);
  });

  testWidgets('detay karti: iptal edilmis kayitta owner kalici siler',
      (tester) async {
    var deleted = false;
    final api = FakeApi()
        .onWith(
            '/activity/payment/p1/preview',
            (o) => {
                  'action': 'delete',
                  'allowed': true,
                  'effects': [
                    {'kind': 'delete', 'message': 'kayit kalici olarak silinir'}
                  ],
                },
            method: 'POST')
        .onWith('/activity/payment/p1', (o) {
      deleted = true;
      return {'action': 'delete'};
    }, method: 'DELETE');
    var gone = false;
    await pumpLayoutCase(
      tester,
      const LayoutCase(Size(360, 780), false, 1.0),
      Scaffold(
        body: LifecycleActionsCard(
          module: 'payment',
          id: 'p1',
          status: 'cancelled',
          label: 'ODM-0001',
          onChanged: () {},
          onDeleted: () => gone = true,
        ),
      ),
      api: api,
      expectText: 'Yeniden aktif et',
      interact: (tester, c) async {
        await tester.tap(find.byKey(const ValueKey('life-delete')));
        await settle(tester);
        expect(find.textContaining('Bu işlem geri alınamaz'), findsOneWidget);
        await tester
            .tap(find.widgetWithText(FilledButton, 'Kalıcı olarak sil'));
        await settle(tester);
      },
    );
    expect(deleted, isTrue);
    expect(gone, isTrue);
  });
}
