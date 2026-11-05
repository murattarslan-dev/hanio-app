import 'package:hanio_app/core/utils/barcode.dart';
import 'package:hanio_app/features/returns/data/return_repository.dart';

/// Testler icin bellek ici [ReturnRepository]. Cagrilari [calls]'a kaydeder.
class MockReturnRepository implements ReturnRepository {
  MockReturnRepository({
    List<Map<String, dynamic>>? orders,
    Map<String, dynamic>? returnableData,
    List<Map<String, dynamic>>? products,
    this.openDelivery = const [],
  })  : orders = orders ?? [defaultOrder],
        returnableData = returnableData ?? defaultReturnable,
        products = products ?? defaultProducts;

  static const defaultOrder = {
    'id': 'o1',
    'code': 'ORD-1',
    'customer_id': 'c1',
    'order_date': '2026-10-01T00:00:00Z',
    'grand_total': 1200,
    'currency': 'TRY',
  };

  static const defaultReturnable = {
    'order': {
      'id': 'o1',
      'code': 'ORD-1',
      'currency': 'TRY',
      'warehouse_id': 'w1',
      'open_amount': 100
    },
    'items': [
      {
        'order_item_id': 'i1',
        'product_id': 'p1',
        'name': 'Vida',
        'tracking': 'none',
        'quantity': 10,
        'delivered': 5,
        'returned': 0,
        'returnable': 5,
        'unit_price': 100,
        'tax_rate': 20,
        'unit_gross': 120,
      },
      {
        'order_item_id': 'i2',
        'product_id': 'p2',
        'name': 'Implant',
        'tracking': 'serial',
        'quantity': 2,
        'delivered': 0,
        'returned': 0,
        'returnable': 0,
        'unit_price': 500,
        'tax_rate': 0,
        'unit_gross': 500,
      },
    ],
  };

  static const defaultProducts = [
    {
      'id': 'p1',
      'name': 'Vida',
      'barcode': '8806169127099',
      'price': 100,
      'currency': 'TRY',
      'tax_rate': 20,
      'tracking': 'none'
    },
  ];

  List<Map<String, dynamic>> orders;
  Map<String, dynamic> returnableData;
  List<Map<String, dynamic>> products;
  List<Map<String, dynamic>> openDelivery;

  final Map<String, List<Object?>> calls = {};

  Future<T> _run<T>(String m, List<Object?> args, T Function() r) async {
    calls[m] = args;
    return r();
  }

  /// list() sonucu (kind filtresi uygulanir) ve detail() kaydi.
  List<Map<String, dynamic>> records = [];
  Map<String, dynamic> record = {};

  @override
  Future<({List<Map<String, dynamic>> items, int total})> list(
          {String kind = '',
          String direction = '',
          String status = '',
          String? customerId,
          String? orderId,
          String q = '',
          int page = 1,
          int limit = 20}) =>
      _run('list', [kind, direction, status, page], () {
        final items = [
          for (final r in records)
            if ((kind.isEmpty || r['kind'] == kind) &&
                (direction.isEmpty ||
                    (r['direction'] ?? 'sale') == direction) &&
                (status.isEmpty || (r['status'] ?? 'active') == status))
              r
        ];
        return (items: items, total: items.length);
      });

  @override
  Future<Map<String, dynamic>> detail(String id) =>
      _run('detail', [id], () => {'id': id, ...record});

  @override
  Future<Map<String, dynamic>> cancel(String id, {String? reason}) => _run(
      'cancel',
      [id, reason],
      () => {'id': id, 'status': 'cancelled', 'cancel_reason': reason});

  @override
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) =>
      _run('create', [body], () => {'id': 'r1', 'code': 'IAD-0001'});

  @override
  Future<Map<String, dynamic>> returnable(String orderId) =>
      _run('returnable', [orderId], () => returnableData);

  @override
  Future<List<Map<String, dynamic>>> returnableOrders(String customerId,
          {String? productId, String direction = 'sale'}) =>
      _run(
          'returnableOrders', [customerId, productId, direction], () => orders);

  @override
  Future<List<Map<String, dynamic>>> openDeliveryOrders(String productId) =>
      _run('openDeliveryOrders', [productId], () => openDelivery);

  /// Arama: ada gore suzulur; role=supplier icin tedarikci listesi.
  List<Map<String, dynamic>> partners = [
    {'id': 'c1', 'name': 'Acme Klinik', 'is_customer': true},
    {'id': 'c2', 'name': 'Beta Dis', 'is_customer': true},
    {'id': 's1', 'name': 'Implant Tedarik', 'is_supplier': true},
  ];

  @override
  Future<List<Map<String, dynamic>>> searchPartners(
          {String q = '', String role = 'customer'}) =>
      _run(
          'searchPartners',
          [q, role],
          () => [
                for (final p in partners)
                  if ((role == 'supplier'
                          ? p['is_supplier'] == true
                          : p['is_customer'] == true) &&
                      '${p['name']}'.toLowerCase().contains(q.toLowerCase()))
                    p
              ]);

  @override
  Future<Map<String, dynamic>> partner(String id) async =>
      partners.firstWhere((p) => p['id'] == id);

  @override
  Future<Map<String, String>> partnerNames() async => {'c1': 'Acme Klinik'};

  @override
  Future<Map<String, String>> warehouseNames({bool activeOnly = false}) async =>
      {'w1': 'Ana depo'};

  @override
  Future<List<Map<String, dynamic>>> cashAccounts() async => [
        {'id': 'a1', 'name': 'Merkez Kasa', 'type': 'cash', 'currency': 'TRY'},
      ];

  @override
  Future<Map<String, dynamic>> product(String id) async =>
      products.firstWhere((p) => p['id'] == id);

  @override
  Future<Map<String, dynamic>?> productByBarcode(String code,
          {bool active = true}) =>
      _run('productByBarcode', [code, active], () {
        return products
            .where((p) =>
                (p['is_active'] != false) == active &&
                sameBarcode(p['barcode'], code))
            .firstOrNull;
      });

  @override
  Future<List<Map<String, dynamic>>> productStocks(String id) async => [
        {'warehouse_id': 'w1', 'quantity': 7},
      ];

  @override
  Future<Map<String, double>> latestRates() async => {'USD': 40, 'EUR': 50};
}
