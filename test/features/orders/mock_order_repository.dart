import 'package:hanio_app/core/utils/barcode.dart';
import 'package:hanio_app/features/orders/data/order_repository.dart';

/// Testler icin bellek ici [OrderRepository]. API'ye gitmez; cagrilari
/// kaydeder, donecek veriyi alanlardan okur. [failOn] icindeki metotlar
/// [error] firlatir.
class MockOrderRepository implements OrderRepository {
  MockOrderRepository({
    List<Map<String, dynamic>>? orders,
    List<Map<String, dynamic>>? partners,
    List<Map<String, dynamic>>? products,
    Map<String, dynamic>? order,
    this.total,
    this.rates = const {'USD': 40, 'EUR': 50},
  })  : orders = orders ?? [],
        partners = partners ?? [defaultPartner],
        productList = products ?? List.of(defaultProducts),
        order = order ?? {};

  static const defaultPartner = {
    'id': 'c1',
    'name': 'Yildiz Yapi',
    'is_customer': true,
    'is_supplier': false
  };
  static const defaultProducts = [
    {
      'id': 'p1',
      'name': 'Seramik Karo',
      'unit': 'adet',
      'price': 100,
      'currency': 'TRY',
      'tax_rate': 20
    },
    {
      'id': 'p2',
      'name': 'Derz Dolgu',
      'unit': 'adet',
      'price': 250,
      'currency': 'TRY',
      'tax_rate': 20
    },
  ];

  List<Map<String, dynamic>> orders;
  List<Map<String, dynamic>> partners;
  List<Map<String, dynamic>> productList;
  Map<String, dynamic> order;
  int? total;
  Map<String, double> rates;

  /// Sunucuda barkodla bulunabilen urunler (productByBarcode; form listesinde
  /// olmayan urunler icin).
  List<Map<String, dynamic>> barcodeProducts = [];

  final Set<String> failOn = {};
  Object error = Exception('mock hata');

  /// Cagri kaydi: metot adi -> son argumanlar.
  final Map<String, List<Object?>> calls = {};
  int countOf(String m) => _counts[m] ?? 0;
  final Map<String, int> _counts = {};

  Future<T> _run<T>(String m, List<Object?> args, T Function() result) async {
    calls[m] = args;
    _counts[m] = countOf(m) + 1;
    if (failOn.contains(m)) throw error;
    return result();
  }

  @override
  Future<({List<Map<String, dynamic>> items, int total})> list({
    String? status,
    String? paymentStatus,
    String? deliveryStatus,
    String? customerId,
    String? direction,
    String? dateFrom,
    String? dateTo,
    double? minTotal,
    double? maxTotal,
    int page = 1,
    int limit = 20,
    String? query,
  }) =>
      _run(
          'list',
          [
            status,
            paymentStatus,
            deliveryStatus,
            customerId,
            dateFrom,
            dateTo,
            minTotal,
            maxTotal,
            page,
            limit,
            query
          ],
          () => (items: orders, total: total ?? orders.length));

  @override
  Future<List<Map<String, dynamic>>> searchPartners(String q,
      {String? role, bool activeOnly = false}) {
    lastPartnerRole = role;
    return _run('searchPartners', [q], () => partners);
  }

  /// Son partner aramasinin rol filtresi (customer | supplier | null).
  String? lastPartnerRole;

  @override
  Future<Map<String, dynamic>> detail(String id) =>
      _run('detail', [id], () => {'id': id, ...order});

  @override
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) =>
      _run('create', [body], () => {'id': 'new', ...body});

  @override
  Future<Map<String, dynamic>> update(String id, Map<String, dynamic> body) =>
      _run('update', [id, body], () => {'id': id, ...body});

  @override
  Future<void> setStatus(String id, String status) =>
      _run('setStatus', [id, status], () {});

  /// openQuotes donusu (musterinin taslak satis teklifleri).
  List<Map<String, dynamic>> openQuoteList = [];

  @override
  Future<List<Map<String, dynamic>>> openQuotes(String customerId) =>
      _run('openQuotes', [customerId], () => openQuoteList);

  @override
  Future<void> cancelQuotes(List<String> ids) =>
      _run('cancelQuotes', [ids], () {});

  @override
  Future<void> deleteQuotes(List<String> ids) =>
      _run('deleteQuotes', [ids], () {});

  @override
  Future<void> deliver(String id, List<Map<String, dynamic>> lines,
          {DateTime? deliveredAt,
          String? contactId,
          bool allowExpired = false}) =>
      _run('deliver', [id, lines, deliveredAt], () {});

  @override
  Future<Map<String, dynamic>> stockLots(
          String warehouseId, String productId) =>
      _run('stockLots', [warehouseId, productId],
          () => {'lots': [], 'serials': [], 'lotless': 0});

  @override
  Future<List<Map<String, dynamic>>> contacts(String customerId) =>
      _run('contacts', [customerId], () => []);

  @override
  Future<List<Map<String, dynamic>>> products() =>
      _run('products', [], () => [for (final p in productList) Map.of(p)]);

  @override
  Future<Map<String, dynamic>> product(String id) => _run(
      'product',
      [id],
      () => Map<String, dynamic>.of(productList
          .firstWhere((p) => '${p['id']}' == id, orElse: () => {'id': id})));

  @override
  Future<List<Map<String, dynamic>>> categoryProducts(String category) => _run(
      'categoryProducts',
      [category],
      () => [
            for (final p in productList)
              if ('${p['category'] ?? ''}' == category)
                Map<String, dynamic>.of(p)
          ]);

  @override
  Future<Map<String, dynamic>?> productByBarcode(String code) => _run(
      'productByBarcode',
      [code],
      () => barcodeProducts
          .where((p) => sameBarcode(p['barcode'], code))
          .firstOrNull);

  @override
  Future<Map<String, double>> latestRates() =>
      _run('latestRates', [], () => rates);

  @override
  Future<Map<String, String>> warehouseNames() =>
      _run('warehouseNames', [], () => {});

  @override
  Future<Map<String, dynamic>> company() => _run('company', [], () => {});

  @override
  Future<Map<String, dynamic>> customerDetail(String id) => _run(
      'customerDetail',
      [id],
      () => {
            'id': id,
            ...?partners
                .cast<Map<String, dynamic>?>()
                .firstWhere((p) => '${p?['id']}' == id, orElse: () => null)
          });

  @override
  Future<List<Map<String, dynamic>>> teamUsers() =>
      _run('teamUsers', [], () => []);
}
