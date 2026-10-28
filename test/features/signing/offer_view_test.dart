import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/signing/logic/offer_view.dart';

void main() {
  final order = <String, dynamic>{
    'currency': 'TRY',
    'items': [
      {
        'name_snapshot': 'İmplant Seti',
        'quantity': 4,
        'unit_price': 4200,
        'discount': 1200,
        'discount_qty': 1,
        'tax_rate': 20,
        'line_total': 15600,
        'sort_order': 0
      },
      {
        'name_snapshot': 'Abutment',
        'quantity': 2,
        'unit_price': 500,
        'discount': 0,
        'tax_rate': 10,
        'line_total': 1000,
        'sort_order': 1
      },
      {
        'name_snapshot': 'Greft',
        'quantity': 2,
        'unit_price': 100,
        'tax_rate': 20,
        'line_total': 200,
        'group_id': 'g1',
        'sort_order': 2
      },
      {
        'category': 'Abutment',
        'quantity': 4,
        'unit_price': 50,
        'tax_rate': 10,
        'line_total': 200,
        'group_id': 'g1',
        'sort_order': 3
      },
    ],
    'groups': [
      {
        'id': 'g1',
        'name_snapshot': 'Başlangıç Paketi',
        'quantity': 2,
        'package_price': 200
      },
    ],
    'installments': [
      {'seq': 2, 'due_date': '2026-12-15T00:00:00Z', 'amount': 500},
      {'seq': 1, 'due_date': '2026-11-15T00:00:00Z', 'amount': 1000.5},
    ],
  };

  test('satirlar: iskonto, KDV, paket icerigi', () {
    final lines = offerLines(order);
    expect(lines.length, 3);
    expect(lines[0].name, 'İmplant Seti');
    expect(lines[0].detail, '4 × 4.200,00 TRY');
    expect(lines[0].discount, 'İskonto −1.200,00 TRY (1 adet)');
    expect(lines[0].tax, 'KDV %20');
    expect(lines[0].total, '15.600,00 TRY');
    expect(lines[1].discount, '');
    final pack = lines.firstWhere((l) => l.name.contains('paket'));
    expect(pack.detail, '2 paket × 200,00 TRY');
    expect(pack.total, '400,00 TRY');
    expect(pack.tax, 'KDV %20 / %10');
    expect(pack.components, ['Greft × 2', 'Abutment × 4']);
  });

  test('toplam iskonto', () => expect(offerDiscountTotal(order), 1200));

  test('odeme plani sira numarasina gore', () {
    final rows = paymentRows(order);
    expect(rows.map((r) => r.label), ['1. taksit', '2. taksit']);
    expect(rows.first.due, '15.11.2026');
    expect(rows.first.amount, '1.000,50 TRY');
    expect(
        paymentRows({
          'installments': [
            {'seq': 1, 'due_date': '2026-11-15T00:00:00Z', 'amount': 10}
          ]
        }).single.label,
        'Tek ödeme');
    expect(paymentRows(const {}), isEmpty);
  });

  test('taraf satirlari bos alanlari atlar', () {
    final lines = partyLines(
      {
        'name': 'Beta',
        'company_name': 'Beta A.Ş.',
        'tax_office': 'Kadıköy',
        'tax_number': '123',
        'city': 'İstanbul',
        'phone': '+90 1'
      },
      contact: {'name': 'Dr. Ayşe', 'title': 'Müdür'},
    );
    expect(lines, [
      'Beta A.Ş.',
      'VD: Kadıköy 123',
      'İstanbul',
      'Tel: +90 1',
      'Yetkili: Dr. Ayşe, Müdür'
    ]);
  });
}
