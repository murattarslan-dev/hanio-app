// Galeri ve render testleri icin ornek metrikler (yalniz test). Sekiller
// GET /dashboard/metrics yanitiyla aynidir; uygulamada kullanilmaz.

final _days = [for (var i = 1; i <= 15; i++) '$i'];

final Map<String, Map<String, dynamic>> kSampleMetrics = {
  'sales.revenue': {
    'value': 1284500.0,
    'prev': 1092300.0,
    'series': {
      'labels': _days,
      'values': [
        42e3,
        61e3,
        38e3,
        0,
        0,
        120e3,
        94e3,
        77e3,
        105e3,
        63e3,
        0,
        0,
        148e3,
        212e3,
        124.5e3
      ],
    },
  },
  'sales.trend': {
    'labels': _days,
    'revenue': [
      42e3,
      61e3,
      38e3,
      0,
      0,
      120e3,
      94e3,
      77e3,
      105e3,
      63e3,
      0,
      0,
      148e3,
      212e3,
      124.5e3
    ],
    'collected': [
      12e3,
      28e3,
      48e3,
      0,
      7e3,
      45e3,
      50e3,
      70e3,
      40e3,
      52e3,
      0,
      28e3,
      75e3,
      105e3,
      82e3
    ],
  },
  'sales.payment_status': {
    'paid': {'count': 18, 'amount': 642000.0},
    'partial': {'count': 7, 'amount': 381500.0},
    'unpaid': {'count': 5, 'amount': 261000.0},
  },
  'sales.open_quotes': {'count': 12, 'amount': 486300.0},
  'sales.conversion': {'created': 41, 'confirmed': 30, 'rate': 0.7317},
  'sales.avg_order': {'value': 42816.0, 'prev': 39710.0, 'count': 30},
  'sales.top_products': {
    'items': [
      {
        'name': 'İmplant Seti Pro',
        'quantity': 64,
        'amount': 384000.0,
        'returned': 3
      },
      {'name': 'Abutment Titanyum', 'quantity': 210, 'amount': 231000.0},
      {'name': 'Kemik Grefti 0,5cc', 'quantity': 120, 'amount': 168000.0},
      {'name': 'Cerrahi Kit', 'quantity': 18, 'amount': 97200.0},
      {'name': 'İyileşme Başlığı', 'quantity': 340, 'amount': 61200.0},
      {'name': 'Membran 15x20', 'quantity': 45, 'amount': 40500.0},
    ],
  },
  'sales.top_customers': {
    'items': [
      {
        'id': '1',
        'name': 'Gülüş Ağız ve Diş Sağlığı',
        'amount': 312000.0,
        'count': 6
      },
      {'id': '2', 'name': 'Dt. Ayşe Kara', 'amount': 198400.0, 'count': 4},
      {'id': '3', 'name': 'Beyaz Klinik', 'amount': 176000.0, 'count': 3},
      {'id': '4', 'name': 'Dentart Kadıköy', 'amount': 121500.0, 'count': 3},
      {'id': '5', 'name': 'Dt. Mehmet Öz', 'amount': 88200.0, 'count': 2},
    ],
  },
  'sales.delivery_status': {'pending': 9, 'partial': 6, 'delivered': 15},
  'sales.recent': {
    'items': [
      {
        'id': 'a',
        'code': 'ORD-0142',
        'customer_name': 'Gülüş Ağız ve Diş',
        'grand_total': 84200.0,
        'currency': 'TRY',
        'payment_status': 'unpaid',
        'status': 'draft',
        'order_date': '2026-10-15'
      },
      {
        'id': 'b',
        'code': 'ORD-0141',
        'customer_name': 'Dt. Ayşe Kara',
        'grand_total': 46800.0,
        'currency': 'TRY',
        'payment_status': 'paid',
        'status': 'confirmed',
        'order_date': '2026-10-14'
      },
      {
        'id': 'c',
        'code': 'ORD-0140',
        'customer_name': 'Beyaz Klinik',
        'grand_total': 3250.0,
        'currency': 'USD',
        'payment_status': 'partial',
        'status': 'confirmed',
        'order_date': '2026-10-14'
      },
      {
        'id': 'd',
        'code': 'ORD-0139',
        'customer_name': 'Dentart Kadıköy',
        'grand_total': 21900.0,
        'currency': 'TRY',
        'payment_status': 'unpaid',
        'status': 'confirmed',
        'order_date': '2026-10-13'
      },
      {
        'id': 'e',
        'code': 'ORD-0138',
        'customer_name': 'Dt. Mehmet Öz',
        'grand_total': 12400.0,
        'currency': 'TRY',
        'payment_status': 'paid',
        'status': 'delivered',
        'order_date': '2026-10-12'
      },
      {
        'id': 'f',
        'code': 'ORD-0137',
        'customer_name': 'Smile Studio',
        'grand_total': 58700.0,
        'currency': 'TRY',
        'payment_status': 'paid',
        'status': 'delivered',
        'order_date': '2026-10-10'
      },
    ],
  },
  'signing.pending': {'count': 7, 'viewed': 3},
  'signing.funnel': {'sent': 24, 'viewed': 19, 'signed': 14, 'declined': 2},
  'credits.balance': {'balance': 146, 'used': 41},
  'finance.collected': {
    'value': 642000.0,
    'prev': 702500.0,
    'series': {
      'labels': _days,
      'values': [
        12e3,
        28e3,
        48e3,
        0,
        7e3,
        45e3,
        50e3,
        70e3,
        40e3,
        52e3,
        0,
        28e3,
        75e3,
        105e3,
        82e3
      ],
    },
  },
  'finance.overdue': {'amount': 218400.0, 'count': 9},
  'finance.upcoming': {
    'total_7': 96500.0,
    'total_30': 412800.0,
    'items': [
      {
        'order_id': 'a',
        'code': 'ORD-0121',
        'customer_name': 'Beyaz Klinik',
        'due_date': '2026-10-16',
        'amount': 32000.0
      },
      {
        'order_id': 'b',
        'code': 'ORD-0118',
        'customer_name': 'Dt. Ayşe Kara',
        'due_date': '2026-10-18',
        'amount': 24500.0
      },
      {
        'order_id': 'c',
        'code': 'ORD-0109',
        'customer_name': 'Smile Studio',
        'due_date': '2026-10-21',
        'amount': 40000.0
      },
      {
        'order_id': 'd',
        'code': 'ORD-0130',
        'customer_name': 'Dentart Kadıköy',
        'due_date': '2026-10-27',
        'amount': 18300.0
      },
      {
        'order_id': 'e',
        'code': 'ORD-0102',
        'customer_name': 'Gülüş Ağız ve Diş',
        'due_date': '2026-11-04',
        'amount': 66000.0
      },
    ],
  },
  'finance.aging': {
    'buckets': [
      {'label': 'Vadesi gelmedi', 'amount': 412800.0},
      {'label': '1-30', 'amount': 128400.0},
      {'label': '31-60', 'amount': 52000.0},
      {'label': '61-90', 'amount': 26000.0},
      {'label': '90+', 'amount': 12000.0},
    ],
  },
  'finance.accounts': {
    'total_try': 1874250.0,
    'items': [
      {
        'id': '1',
        'name': 'İş Bankası Ticari',
        'type': 'bank',
        'currency': 'TRY',
        'balance': 1124000.0
      },
      {
        'id': '2',
        'name': 'Garanti USD',
        'type': 'bank',
        'currency': 'USD',
        'balance': 14250.0
      },
      {
        'id': '3',
        'name': 'POS (Vadeli)',
        'type': 'credit_card',
        'currency': 'TRY',
        'balance': 186400.0
      },
      {
        'id': '4',
        'name': 'Merkez Kasa',
        'type': 'cash',
        'currency': 'TRY',
        'balance': 42300.0
      },
      {
        'id': '5',
        'name': 'Çek Portföyü',
        'type': 'check_portfolio',
        'currency': 'TRY',
        'balance': 28000.0
      },
    ],
  },
  'finance.checks': {
    'count': 11,
    'amount': 356000.0,
    'due_30_count': 4,
    'due_30_amount': 128000.0
  },
  'finance.bounced': {'count': 2, 'amount': 46000.0},
  'finance.top_debtors': {
    'items': [
      {'id': '1', 'name': 'Gülüş Ağız ve Diş', 'balance': 148000.0},
      {'id': '2', 'name': 'Dentart Kadıköy', 'balance': 96400.0},
      {'id': '3', 'name': 'Smile Studio', 'balance': 71200.0},
      {'id': '4', 'name': 'Dt. Mehmet Öz', 'balance': 38500.0},
      {'id': '5', 'name': 'Beyaz Klinik', 'balance': 21000.0},
    ],
  },
  'finance.payment_methods': {
    'items': [
      {'method': 'eft', 'amount': 352000.0, 'count': 14},
      {'method': 'credit_card', 'amount': 168000.0, 'count': 21},
      {'method': 'check', 'amount': 84000.0, 'count': 3},
      {'method': 'cash', 'amount': 38000.0, 'count': 9},
    ],
  },
  'stock.critical': {
    'count': 6,
    'items': [
      {
        'name': 'Abutment Titanyum 4.1',
        'warehouse': 'Merkez Depo',
        'quantity': 4,
        'min': 20
      },
      {
        'name': 'Membran 15x20',
        'warehouse': 'Merkez Depo',
        'quantity': 3,
        'min': 10
      },
      {
        'name': 'Kemik Grefti 0,5cc',
        'warehouse': 'Araç - 34 ABC 12',
        'quantity': 2,
        'min': 5
      },
      {
        'name': 'Sutur 4-0',
        'warehouse': 'Merkez Depo',
        'quantity': 12,
        'min': 30
      },
      {
        'name': 'İyileşme Başlığı 5mm',
        'warehouse': 'Mağaza',
        'quantity': 9,
        'min': 15
      },
    ],
  },
  'stock.summary': {
    'total_quantity': 12480.0,
    'product_count': 186,
    'value_try': 2864000.0,
    'top': [
      {'name': 'İyileşme Başlığı', 'quantity': 1840.0},
      {'name': 'Abutment Titanyum', 'quantity': 1210.0},
      {'name': 'Vida Seti', 'quantity': 960.0},
    ],
  },
  'stock.by_warehouse': {
    'items': [
      {'name': 'Merkez Depo', 'quantity': 9420.0},
      {'name': 'Mağaza', 'quantity': 1860.0},
      {'name': 'Araç - 34 ABC 12', 'quantity': 740.0},
      {'name': 'Araç - 34 XYZ 98', 'quantity': 460.0},
    ],
  },
  'stock.movements': {
    'labels': _days,
    'in': [0, 400, 0, 0, 0, 120, 0, 860, 0, 0, 0, 0, 300, 0, 150],
    'out': [80, 120, 60, 0, 0, 140, 110, 90, 160, 70, 0, 0, 210, 260, 130],
  },
  'stock.bundles': {
    'items': [
      {'name': 'Başlangıç İmplant Paketi', 'quantity': 14, 'amount': 238000.0},
      {'name': 'Klinik Aylık Sarf', 'quantity': 22, 'amount': 154000.0},
      {'name': 'Cerrahi Set + Grefti', 'quantity': 6, 'amount': 87000.0},
      {'name': 'Protetik Paket', 'quantity': 5, 'amount': 42500.0},
    ],
  },
  'crm.partners': {'customers': 248, 'suppliers': 31, 'leads': 64},
  'crm.new_customers': {
    'value': 17,
    'prev': 12,
    'series': {
      'labels': _days,
      'values': [1, 2, 0, 0, 0, 3, 1, 1, 2, 0, 0, 0, 4, 2, 1]
    },
  },
  'crm.lead_funnel': {
    'new': 26,
    'contacted': 18,
    'qualified': 11,
    'proposal': 7,
    'won': 4,
    'lost': 5
  },
  'crm.lead_sources': {
    'items': [
      {'source': 'Fuar', 'count': 14},
      {'source': 'Web sitesi', 'count': 9},
      {'source': 'Referans', 'count': 7},
      {'source': 'Instagram', 'count': 4},
      {'source': 'Belirtilmemiş', 'count': 3},
    ],
  },
  'crm.dormant': {
    'days': 60,
    'count': 23,
    'items': [
      {'id': '1', 'name': 'Dt. Kemal Yıldız', 'last_order_date': '2026-03-02'},
      {
        'id': '2',
        'name': 'Ağız Bakım Merkezi',
        'last_order_date': '2026-05-11'
      },
      {'id': '3', 'name': 'Dt. Elif Şahin', 'last_order_date': '2026-06-20'},
      {'id': '4', 'name': 'Parlak Gülüş', 'last_order_date': '2026-07-29'},
      {'id': '5', 'name': 'Dt. Can Arslan', 'last_order_date': '2026-08-09'},
    ],
  },
  'field.visits': {
    'value': 86,
    'prev': 74,
    'open': 3,
    'series': {
      'labels': _days,
      'values': [6, 8, 7, 0, 0, 9, 8, 7, 6, 8, 1, 0, 9, 10, 7]
    },
  },
  'field.heatmap': {
    'cells': [
      for (var d = 0; d < 7; d++)
        [
          for (var h = 0; h < 24; h++)
            d >= 5
                ? (d == 5 && h >= 10 && h <= 13 ? 1.0 : 0.0)
                : (h < 9 || h > 18
                    ? 0.0
                    : (h == 12
                        ? 1.0
                        : ((h * 7 + d * 3) % 5 + (h >= 10 && h <= 11 ? 3 : 0))
                            .toDouble())),
        ],
    ],
  },
  'field.by_user': {
    'items': [
      {'name': 'Selin Aydın', 'count': 28},
      {'name': 'Burak Demir', 'count': 22},
      {'name': 'Zeynep Koç', 'count': 19},
      {'name': 'Emre Çelik', 'count': 12},
      {'name': 'Deniz Yalçın', 'count': 5},
    ],
  },
  'field.survey': {
    'items': [
      {
        'question': 'Ürün memnuniyeti',
        'type': 'rating',
        'avg': 4.4,
        'count': 61
      },
      {
        'question': 'Teslimat hızından memnun mu?',
        'type': 'boolean',
        'avg': 0.82,
        'count': 58
      },
      {
        'question': 'Temsilci ilgisi',
        'type': 'rating',
        'avg': 4.7,
        'count': 61
      },
      {'question': 'Fiyat algısı', 'type': 'rating', 'avg': 3.6, 'count': 55},
      {
        'question': 'Rakip ürün kullanıyor mu?',
        'type': 'boolean',
        'avg': 0.35,
        'count': 57
      },
    ],
  },
  'tasks.status': {'todo': 14, 'in_progress': 6, 'done': 38},
  'tasks.mine': {
    'items': [
      {
        'id': '1',
        'title': 'Beyaz Klinik teklif takibi',
        'priority': 'high',
        'due_date': '2026-10-13T10:00:00',
        'status': 'todo'
      },
      {
        'id': '2',
        'title': 'Fuar adaylarını ara',
        'priority': 'normal',
        'due_date': '2026-10-15T14:00:00',
        'status': 'in_progress'
      },
      {
        'id': '3',
        'title': 'Ekim kampanya listesi',
        'priority': 'normal',
        'due_date': '2026-10-16T09:00:00',
        'status': 'todo'
      },
      {
        'id': '4',
        'title': 'Depo sayımı - Mağaza',
        'priority': 'low',
        'due_date': '2026-10-18T09:00:00',
        'status': 'todo'
      },
      {
        'id': '5',
        'title': 'Dt. Ayşe Kara numune teslimi',
        'priority': 'high',
        'due_date': '2026-10-20T11:00:00',
        'status': 'todo'
      },
      {
        'id': '6',
        'title': 'Cari mutabakat mailleri',
        'priority': 'normal',
        'due_date': null,
        'status': 'todo'
      },
      {
        'id': '7',
        'title': 'Araç stoklarını güncelle',
        'priority': 'low',
        'due_date': null,
        'status': 'todo'
      },
      {
        'id': '8',
        'title': 'Yeni katalog PDF',
        'priority': 'low',
        'due_date': null,
        'status': 'todo'
      },
    ],
  },
  'tasks.overdue': {'count': 4, 'high': 1},
  'tasks.completed': {
    'value': 38,
    'prev': 41,
    'series': {
      'labels': _days,
      'values': [2, 3, 4, 0, 0, 3, 2, 4, 3, 2, 0, 1, 5, 6, 3]
    },
  },
};
