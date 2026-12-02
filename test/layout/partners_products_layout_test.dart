import 'package:hanio_app/features/partners/presentation/partner_detail_page.dart';
import 'package:hanio_app/features/partners/presentation/partner_form_page.dart';
import 'package:hanio_app/features/partners/presentation/partners_list_page.dart';
import 'package:hanio_app/features/products/presentation/product_detail_page.dart';
import 'package:hanio_app/features/products/presentation/product_form_page.dart';
import 'package:hanio_app/features/products/presentation/products_list_page.dart';

import 'fake_api.dart';
import 'fixtures.dart';
import 'layout_matrix.dart';

Map<String, dynamic> _partner(String id,
        {bool supplier = false, double amount = kAmount}) =>
    {
      'id': id,
      'name': kLongName,
      'type': 'kurumsal',
      'is_customer': true,
      'is_supplier': supplier,
      'status': 'active',
      'is_active': true,
      'category': 'Özel diş klinikleri ve poliklinikler',
      'city': 'Kahramanmaraş',
      'district': 'Onikişubat',
      'address': 'Yenişehir Mahallesi Atatürk Bulvarı No: 123/45 Kat 6 ' * 2,
      'phone': '0500 000 00 00',
      'email': kLongEmail,
      'tax_office': 'Kahramanmaraş Vergi Dairesi Müdürlüğü',
      'tax_number': '1234567890',
      'current_balance': -amount,
      'overdue_amount': amount,
      'credit_limit': amount,
      'payment_term_days': 90,
      'notes': 'Uzun not ' * 20,
    };

/// [amount]: partner tutarlari; [overdue]: vadesi gecen taksit var mi.
FakeApi partnerApi({double amount = kAmount, bool overdue = true}) => FakeApi()
    .on('/customers',
        [for (var i = 0; i < 6; i++) _partner('c$i', amount: amount)],
        meta: {'total': 6, 'page': 1, 'limit': 20})
    .on('/customers/[^/]+', _partner('c1', supplier: true, amount: amount))
    .on('/customers/[^/]+/ledger', [
      for (var i = 0; i < 5; i++)
        {
          'id': 'l$i',
          'ref_type': i.isEven ? 'order' : 'payment',
          'direction': i.isEven ? 'debit' : 'credit',
          'amount': amount,
          'balance_after': -amount,
          'currency': 'TRY',
          'description': 'ORD-2026-0000042 satış siparişi teslimatı ' * 2,
          'occurred_at': kDate,
        }
    ])
    .on('/customers/[^/]+/overdue', {
      'today': '2026-11-05',
      'total_try': overdue ? amount : 0,
      'items': [
        if (overdue)
          {
            'installment_id': 'in1',
            'order_id': 'o1',
            'code': 'ORD-2026-0000042',
            'order_date': kDate,
            'currency': 'TRY',
            'grand_total': amount,
            'order_paid': amount / 3,
            'order_remaining': amount / 2,
            'seq': 12,
            'due_date': kDate,
            'amount': amount,
            'paid_amount': 0,
            'remaining': amount,
            'remaining_try': amount,
            'days_overdue': 365,
          }
      ],
    })
    .on('/customers/[^/]+/top-products', [
      for (var i = 0; i < 3; i++) {'name': kLongProduct, 'quantity': 12345}
    ])
    .on('/customers/[^/]+/stats', {'avg_collection_days': 142})
    .on('/orders', [
      for (var i = 0; i < 3; i++)
        {
          'id': 'o$i',
          'code': 'ORD-2026-000004$i',
          'direction': 'sale',
          'status': 'confirmed',
          'grand_total': amount,
          'fx_rate_to_try': 1,
          'currency': 'TRY',
          'order_date': kDate,
          'created_at': kDate,
        }
    ])
    .on('/payments', [
      for (var i = 0; i < 3; i++)
        {
          'id': 'p$i',
          'amount': amount,
          'fx_rate_to_try': 1,
          'received_at': kDate,
        }
    ])
    .on('/contacts', [
      for (var i = 0; i < 2; i++)
        {
          'id': 'ct$i',
          'name': kLongUser,
          'title': 'Satın alma ve lojistik müdürü',
          'phone': '0500 000 00 00',
          'email': kLongEmail,
        }
    ])
    .on('/companies', {'id': 'co1', 'name': kLongName})
    .on('/customers/facets', {
      'categories': ['Özel diş klinikleri ve poliklinikler', 'Hastane'],
      'cities': ['Kahramanmaraş'],
    });

Map<String, dynamic> _product(String id) => {
      'id': id,
      'name': kLongProduct,
      'sku': 'STK-0001234567',
      'barcode': '08806169127099',
      'brand': 'Straumann Dental Implant Systems',
      'category': 'Dental implant sistemleri',
      'unit': 'adet',
      'price': kAmount,
      'currency': 'EUR',
      'cost': kAmount / 2,
      'cost_currency': 'USD',
      'tax_rate': 20,
      'discount_rate': 12.5,
      'price_tiers': [
        {'min_qty': 1000, 'unit_price': kAmount * 0.9},
        {'min_qty': 250000, 'unit_price': kAmount * 0.75},
      ],
      'min_stock_level': 1000,
      'tracking': 'lot',
      'requires_expiry': true,
      'shelf_life_days': 1825,
      'is_active': true,
      'is_featured': true,
      'description': 'Uzun ürün açıklaması ' * 15,
      'stock_quantity': 123456,
      'image_url': null,
    };

FakeApi productApi() => FakeApi()
    .on('/products', [for (var i = 0; i < 6; i++) _product('p$i')],
        meta: {'total': 6, 'page': 1, 'limit': 20})
    .on('/products/facets', {
      'categories': ['Dental implant sistemleri', 'Hastane sarf malzemeleri'],
      'brands': ['Straumann Dental Implant Systems', 'Nobel Biocare'],
    })
    .on('/exchange-rates/latest', [
      {'currency': 'USD', 'quote_currency': 'TRY', 'rate': 41.2345},
      {'currency': 'EUR', 'quote_currency': 'TRY', 'rate': 47.8912},
    ])
    .on('/products/[^/]+', _product('p1'))
    .on('/products/[^/]+/stocks', [
      for (var i = 0; i < 3; i++)
        {
          'warehouse_id': 'w$i',
          'warehouse_name': 'Kahramanmaraş Merkez Ana Depo ve Sevkiyat Alanı',
          'quantity': 123456.5,
          'reserved_quantity': 12345,
          'available_quantity': 111111.5,
        }
    ])
    .on('/warehouses', [
      {'id': 'w1', 'name': 'Ana depo', 'is_active': true}
    ]);

// Partner detayindaki son siparis satiri, vadesi gecen basligi ve taksit
// satirlari dar ekranda tasiyordu; duzeltildi (7 haneli tutar regresyonu).

void main() {
  layoutMatrix('partner listesi', () => const PartnersListPage(),
      api: partnerApi, expectText: kLongName);
  layoutMatrix('partner detayi', () => const PartnerDetailPage(id: 'c1'),
      api: partnerApi, hub: false, expectText: kLongName);
  layoutMatrix('partner detayi (gecikme yok, 6 hane)',
      () => const PartnerDetailPage(id: 'c1'),
      api: () => partnerApi(amount: 123456.78, overdue: false),
      hub: false,
      expectText: kLongName);
  layoutMatrix('partner formu (yeni)', () => const PartnerFormPage(),
      api: partnerApi, hub: false, expectText: 'Kaydet');
  layoutMatrix(
      'partner formu (duzenleme)', () => const PartnerFormPage(id: 'c1'),
      api: partnerApi, hub: false, expectText: kLongName);

  layoutMatrix('urun listesi', () => const ProductsListPage(),
      api: productApi, expectText: kLongProduct);
  layoutMatrix('urun detayi', () => const ProductDetailPage(id: 'p1'),
      api: productApi, hub: false, expectText: kLongProduct);
  layoutMatrix('urun formu (yeni)', () => const ProductFormPage(),
      api: productApi, hub: false, expectText: 'Kaydet');
  layoutMatrix('urun formu (duzenleme)', () => const ProductFormPage(id: 'p1'),
      api: productApi, hub: false, expectText: kLongProduct);
}
