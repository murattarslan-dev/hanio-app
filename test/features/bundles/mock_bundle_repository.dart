import 'package:hanio_app/features/bundles/data/bundle_pricing.dart';
import 'package:hanio_app/features/bundles/data/bundle_repository.dart';

/// Testler icin bellek ici [BundleRepository]. API'ye gitmez; cagrilari
/// kaydeder. [failOn] icindeki metotlar [error] firlatir.
class MockBundleRepository implements BundleRepository {
  MockBundleRepository({
    List<Map<String, dynamic>>? bundles,
    Map<String, dynamic>? bundle,
    this.total,
    this.fx = const FxTable({'USD': 40, 'EUR': 50}),
  })  : bundles = bundles ?? [],
        bundle = bundle ?? {};

  List<Map<String, dynamic>> bundles;
  Map<String, dynamic> bundle;
  int? total;
  FxTable fx;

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
  Future<({List<Map<String, dynamic>> items, int total})> listPaged({
    String? q,
    bool? active,
    int page = 1,
    int limit = 20,
  }) =>
      _run('listPaged', [q, active, page, limit],
          () => (items: bundles, total: total ?? bundles.length));

  @override
  Future<Map<String, dynamic>> detail(String id) =>
      _run('detail', [id], () => {...bundle, 'id': id});

  @override
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) =>
      _run('create', [body], () => {...body, 'id': 'b-new'});

  @override
  Future<void> update(String id, Map<String, dynamic> body) =>
      _run('update', [id, body], () {});

  @override
  Future<void> setActive(String id, bool active) =>
      _run('setActive', [id, active], () {
        bundle = {...bundle, 'is_active': active};
      });

  @override
  Future<({List<Map<String, dynamic>> items, int total})> searchProducts(
    String q, {
    int page = 1,
    int limit = 20,
    String? customerId,
    String direction = 'sale',
  }) =>
      _run('searchProducts', [q, page],
          () => (items: <Map<String, dynamic>>[], total: 0));

  @override
  Future<List<Map<String, dynamic>>> productsByBarcode(String code) =>
      _run('productsByBarcode', [code], () => <Map<String, dynamic>>[]);

  @override
  Future<List<Map<String, dynamic>>> categories() =>
      _run('categories', [], () => <Map<String, dynamic>>[]);

  @override
  Future<FxTable> rates() => _run('rates', [], () => fx);
}

/// Ornek paket: bir urun + bir kategori bileseni.
Map<String, dynamic> sampleBundle({
  String name = 'Implant Seti',
  bool active = true,
  bool passiveProduct = false,
}) =>
    {
      'name': name,
      'code': 'SET-1',
      'price': 900,
      'currency': 'TRY',
      'is_active': active,
      'items': [
        {
          'product_id': 'p1',
          'quantity': 2,
          'product': {
            'id': 'p1',
            'name': 'Implant',
            'price': 300,
            'currency': 'TRY',
            'tax_rate': 10,
            'unit': 'adet',
            'is_active': !passiveProduct,
          },
        },
        {
          'category': 'Abutment',
          'quantity': 1,
          'category_info': {
            'name': 'Abutment',
            'avg_price': 400,
            'currency': 'TRY',
            'unit': 'adet',
            'tax_rate': 10,
            'product_count': 3,
          },
        },
      ],
    };
