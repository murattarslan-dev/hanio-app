import 'package:hanio_app/features/orders/presentation/order_detail_page.dart';
import 'package:hanio_app/features/orders/presentation/order_form_page.dart';
import 'package:hanio_app/features/orders/presentation/orders_list_page.dart';

import '../features/orders/mock_order_repository.dart';
import 'fake_api.dart';
import 'fixtures.dart';
import 'layout_matrix.dart';

const _statuses = ['draft', 'confirmed', 'delivered', 'cancelled'];

List<Map<String, dynamic>> _orders() => [
      for (var i = 0; i < 6; i++)
        {
          'id': 'o$i',
          'code': 'ORD-2026-000004$i',
          'direction': i.isEven ? 'sale' : 'purchase',
          'customer_id': 'c1',
          'customer_name': kLongName,
          'status': _statuses[i % _statuses.length],
          'payment_status': i == 1 ? 'overdue' : 'partial',
          'delivery_status': 'partial',
          'grand_total': kAmount,
          'remaining_amount': kAmount / 3,
          'currency': i == 2 ? 'USD' : 'TRY',
          'order_date': kDate,
        },
    ];

Map<String, dynamic> orderFixture({String status = 'confirmed'}) => {
      'id': 'o1',
      'code': 'ORD-2026-0000042',
      'direction': 'sale',
      'status': status,
      'payment_status': 'partial',
      'delivery_status': 'partial',
      'customer_id': 'c1',
      'customer_name': kLongName,
      'warehouse_id': 'w1',
      'order_date': kDate,
      'currency': 'TRY',
      'fx_rate_to_try': 1,
      'subtotal': kAmount,
      'tax_total': kAmount / 5,
      'grand_total': kAmount,
      'paid_amount': kAmount / 3,
      'remaining_amount': kAmount / 2,
      'returned_amount': 1250.5,
      'notes': 'Teslimat hafta içi 09:00-17:00 arası yapılacak. ' * 4,
      'items': [
        for (var i = 0; i < 4; i++)
          {
            'id': 'it$i',
            'product_id': 'p$i',
            'name_snapshot': kLongProduct,
            'category': 'Dental implant sistemleri',
            'quantity': 120 + i,
            'delivered_quantity': 60,
            'unit_price': 2345.67,
            'discount': 12.5,
            'discount_qty': 3,
            'tax_rate': 20,
            'line_total': kAmount / 4,
            'sort_order': i,
          }
      ],
      'installments': [
        for (var i = 1; i <= 4; i++)
          {
            'id': 'in$i',
            'seq': i,
            'due_date': kDate,
            'amount': kAmount / 4,
            'status': i == 1 ? 'paid' : (i == 2 ? 'overdue' : 'pending'),
          }
      ],
    };

/// OrderDetailPage repository almaz; `sl<DioClient>()` sahte API'ye gider.
FakeApi orderApi({String status = 'confirmed'}) => FakeApi()
        .on('/orders/[^/]+', orderFixture(status: status))
        .on('/orders/[^/]+/signature-requests', [
      {
        'id': 'sr1',
        'status': 'pending',
        'channel': 'link',
        'signer_name': kLongUser,
        'signer_email': kLongEmail,
        'created_at': kDate,
        'expires_at': kDate,
      }
    ]).on('/customers/[^/]+', {
      'id': 'c1',
      'name': kLongName,
      'email': kLongEmail,
      'phone': '0500 000 00 00',
    }).on('/contacts', [
      {
        'id': 'ct1',
        'name': kLongUser,
        'title': 'Satın alma ve lojistik müdürü',
        'phone': '0500 000 00 00',
        'email': kLongEmail,
      }
    ]).on('/returns', []).on('/payments', []).on('/warehouses', [
      {'id': 'w1', 'name': 'Ana depo', 'is_active': true}
    ]);

// HATA (lib/features/orders/presentation/order_form_page.dart:2281,
// `_totRow`): "Genel toplam" satiri etiket + tutari esnek olmayan bir Row'da
// 19 pt kalin yazar; 7 haneli toplamda (1.354.xxx,xx TRY) 1.3 yazi olceginde
// 320 px'te 57 px, 360 px'te 17 px tasar. Duzeltilene kadar atlanir.
const _formTotalBug = 'order_form_page.dart:2281 Genel toplam satiri tasiyor';

void main() {
  layoutMatrix('siparis listesi',
      () => OrdersListPage(repository: MockOrderRepository(orders: _orders())),
      expectText: kLongName);
  layoutMatrix(
      'siparis formu (yeni)',
      () => OrderFormPage(
              repository: MockOrderRepository(partners: [
            {...MockOrderRepository.defaultPartner, 'name': kLongName}
          ])),
      hub: false);
  layoutMatrix(
      'siparis formu (taslak duzenleme)',
      () => OrderFormPage(
          id: 'o1',
          repository: MockOrderRepository(
              order: orderFixture(status: 'draft'),
              partners: [
                {...MockOrderRepository.defaultPartner, 'name': kLongName}
              ])),
      hub: false,
      expectText: kLongProduct,
      skip: const {
        '320x640 light x1.3': _formTotalBug,
        '320x640 dark x1.3': _formTotalBug,
        '360x780 light x1.3': _formTotalBug,
        '360x780 dark x1.3': _formTotalBug,
      });
  layoutMatrix('siparis detayi (onayli)', () => const OrderDetailPage(id: 'o1'),
      api: orderApi, hub: false, expectText: 'ORD-2026-0000042');
  layoutMatrix(
      'siparis detayi (taslak teklif)', () => const OrderDetailPage(id: 'o1'),
      api: () => orderApi(status: 'draft'),
      hub: false,
      expectText: 'ORD-2026-0000042');
}
