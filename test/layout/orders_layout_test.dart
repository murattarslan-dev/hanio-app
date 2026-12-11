import 'package:hanio_app/features/orders/presentation/order_detail_page.dart';
import 'package:hanio_app/features/orders/presentation/order_form_page.dart';
import 'package:hanio_app/features/orders/logic/cost_updates.dart';
import 'package:hanio_app/features/orders/presentation/orders_list_page.dart';
import 'package:hanio_app/features/orders/presentation/widgets/cost_update_sheet.dart';
import 'package:material_ui/material_ui.dart';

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

/// Ozel toplamli (genel iskontolu) siparis: satir tutari iskonto oncesi,
/// toplamlarda "Genel iskonto" + "KDV matrahi" satirlari.
Map<String, dynamic> discountedOrderFixture({String status = 'confirmed'}) {
  final o = orderFixture(status: status);
  return {
    ...o,
    'discount_total': 123456.7891,
    'custom_total': 250,
    'custom_total_includes_vat': true,
    'items': [
      for (final it in o['items'] as List)
        {...(it as Map<String, dynamic>), 'general_discount': 30864.1973},
    ],
  };
}

/// Alis taslagi: fatura toplami hesaplanandan buyuk (fatura farki = negatif
/// genel iskonto); eski formdan kalma satir iskontosu korunur.
Map<String, dynamic> purchaseOrderFixture({String status = 'draft'}) {
  final o = orderFixture(status: status);
  return {
    ...o,
    'direction': 'purchase',
    'discount_total': -12345.6789,
    'custom_total': kAmount * 1.3,
    'custom_total_includes_vat': true,
    'items': [
      for (final it in o['items'] as List)
        {...(it as Map<String, dynamic>), 'general_discount': -3086.4197},
    ],
  };
}

/// Imzali talep (uzaktan: `link`; islak: `pdf` + yuklenen dosya).
Map<String, dynamic> signedRequest({String method = 'link'}) => {
      'id': 'sr1',
      'order_id': 'o1',
      'method': method,
      'status': 'signed',
      'recipient_email': kLongEmail,
      'sent_at': '2026-11-02T08:00:00Z',
      'signed_at': '2026-11-03T09:30:00Z',
      'signer_name': 'Ayşe Kaya',
      if (method == 'pdf') ...{
        'file_url':
            'https://api.hanio.app/api/v1/files/co1/signed/0b8c3f1e-1111-4a4a-9b9b-222222222222.pdf',
        'file_name': 'imzali-satis-sozlesmesi-ve-teklif-son-hali.pdf',
      },
      'document': {
        'order': {'code': 'ORD-2026-0000042'},
        'company': {'name': 'Hanio Medikal'},
        'customer': {'name': kLongName},
        'contract': {'name': 'Satış sözleşmesi', 'body': 'Madde 1'},
      },
    };

/// OrderDetailPage repository almaz; `sl<DioClient>()` sahte API'ye gider.
FakeApi orderApi(
        {String status = 'confirmed', Map<String, dynamic>? request}) =>
    FakeApi()
        .on('/orders/[^/]+', orderFixture(status: status))
        .on('/orders/[^/]+/signature-requests', [
      request ??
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

/// Alis sonrasi maliyet paneli: uzun urun adi, kurlu satir (tarihli; biri en
/// guncel kura dusmus), para birimi
/// degisimi ve fark yok rozetleri.
CostUpdatePlan _costPlan() => CostUpdatePlan.fromJson({
      'order_id': 'o1',
      'code': 'ORD-2026-0000042',
      'items': [
        for (var i = 0; i < 4; i++)
          {
            'product_id': 'p$i',
            'product_name': kLongProduct,
            'sku': 'STK-0000$i',
            'unit': 'adet',
            'quantity': 1200 + i,
            'unit_price': 2345.6789,
            'price_currency': i == 2 ? 'USD' : 'EUR',
            'current_cost': kAmount / 10,
            'current_currency': 'TRY',
            'new_cost': i == 2 ? 2345.6789 : kAmount / 9,
            'new_currency': i == 2 ? 'USD' : 'TRY',
            'fx_rate': 47.123456,
            'converted': i != 2,
            if (i != 2) 'rate_date': '2026-11-10',
            if (i == 1) 'rate_fallback': true,
            if (i != 2) 'diff': i == 3 ? 0 : kAmount / 90,
            if (i != 2) 'diff_pct': i == 3 ? 0 : 11.11,
            'changed': i != 3,
            'is_active': i != 1,
          }
      ],
    });

// Not: "Genel toplam" satiri 7 haneli toplamda dar ekran + 1.3 olcekte
// tasiyordu; tutar artik FittedBox ile sigdiriliyor (regresyon testi).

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
      expectText: kLongProduct);
  layoutMatrix('siparis detayi (onayli)', () => const OrderDetailPage(id: 'o1'),
      api: orderApi, hub: false, expectText: 'ORD-2026-0000042');
  layoutMatrix('siparis detayi (teslim alinmis alis)',
      () => const OrderDetailPage(id: 'o1'),
      api: () => orderApi()
        ..routes.insert(
            0,
            FakeRoute(
                'GET',
                RegExp(r'^/orders/[^/]+$'),
                (_) => {
                      ...orderFixture(status: 'delivered'),
                      'direction': 'purchase'
                    },
                null)),
      hub: false,
      expectText: 'Maliyetleri güncelle');
  layoutMatrix(
      'siparis formu (ozel toplam, maliyet alti uyarisi)',
      () => OrderFormPage(
          id: 'o1',
          repository: MockOrderRepository(
              order: discountedOrderFixture(status: 'draft'),
              partners: [
                {...MockOrderRepository.defaultPartner, 'name': kLongName}
              ])),
      hub: false,
      expectText: kLongProduct);
  layoutMatrix(
      'siparis detayi (genel iskonto)', () => const OrderDetailPage(id: 'o1'),
      api: () => orderApi()
        ..routes.insert(
            0,
            FakeRoute('GET', RegExp(r'^/orders/[^/]+$'),
                (_) => discountedOrderFixture(), null)),
      hub: false,
      expectText: 'Genel iskonto');
  layoutMatrix(
      'alis formu (duzenleme, fatura farki)',
      () => OrderFormPage(
          id: 'o1',
          repository:
              MockOrderRepository(order: purchaseOrderFixture(), partners: [
            {
              ...MockOrderRepository.defaultPartner,
              'name': kLongName,
              'is_supplier': true
            }
          ])),
      hub: false,
      expectText: 'Fatura genel toplamı (KDV dahil)');
  layoutMatrix('siparis detayi (alis, fatura farki)',
      () => const OrderDetailPage(id: 'o1'),
      api: () => orderApi()
        ..routes.insert(
            0,
            FakeRoute('GET', RegExp(r'^/orders/[^/]+$'),
                (_) => purchaseOrderFixture(status: 'confirmed'), null)),
      hub: false,
      expectText: 'Fatura farkı');
  layoutMatrix(
      'alis maliyet paneli',
      () => Scaffold(
          body: CostUpdateSheet(
              initial: _costPlan(),
              load: () async => _costPlan(),
              apply: (_) async => 0)),
      shell: false,
      hub: false,
      expectText: kLongProduct);
  layoutMatrix(
      'siparis detayi (taslak teklif)', () => const OrderDetailPage(id: 'o1'),
      api: () => orderApi(status: 'draft'),
      hub: false,
      expectText: 'ORD-2026-0000042');
  layoutMatrix('siparis detayi (teslim edildi, imzali belgeler)',
      () => const OrderDetailPage(id: 'o1'),
      api: () =>
          orderApi(status: 'delivered', request: signedRequest(method: 'pdf')),
      hub: false,
      expectText: 'İmzaya Gönderilen Teklif ve Sözleşme');
}
