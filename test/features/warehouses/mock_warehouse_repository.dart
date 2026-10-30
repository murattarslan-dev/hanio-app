import 'package:hanio_app/features/warehouses/data/stock_history.dart';
import 'package:hanio_app/features/warehouses/data/warehouse_repository.dart';

/// Testler icin bellek ici [WarehouseRepository]. Cagrilari kaydeder;
/// [failOn] icindeki metotlar hata firlatir.
class MockWarehouseRepository implements WarehouseRepository {
  MockWarehouseRepository({
    Map<String, dynamic>? warehouse,
    List<Map<String, dynamic>>? stockList,
    List<Map<String, dynamic>>? movementList,
    Map<String, String>? names,
    Map<StockGroup, StockHistory>? histories,
  })  : warehouse =
            warehouse ?? {'id': 'w1', 'name': 'Merkez Depo', 'type': 'main'},
        stockList = stockList ?? [],
        movementList = movementList ?? [],
        names = names ?? {},
        histories = histories ?? {};

  Map<String, dynamic> warehouse;
  List<Map<String, dynamic>> stockList;
  List<Map<String, dynamic>> movementList;
  Map<String, String> names;
  Map<StockGroup, StockHistory> histories;

  final Set<String> failOn = {};
  final Map<String, List<Object?>> calls = {};
  final Map<String, int> _counts = {};
  int countOf(String m) => _counts[m] ?? 0;

  Future<T> _run<T>(String m, List<Object?> args, T Function() result) async {
    calls[m] = args;
    _counts[m] = countOf(m) + 1;
    if (failOn.contains(m)) throw Exception('mock hata');
    return result();
  }

  @override
  Future<Map<String, dynamic>> detail(String id) =>
      _run('detail', [id], () => {'id': id, ...warehouse});

  @override
  Future<List<Map<String, dynamic>>> stocks(String id) =>
      _run('stocks', [id], () => stockList);

  @override
  Future<List<Map<String, dynamic>>> movements(String id, {int limit = 8}) =>
      _run('movements', [id, limit], () => movementList);

  @override
  Future<StockHistory> stockHistory(String id,
          {required StockGroup group, required StockRange range}) =>
      _run('stockHistory', [id, group, range],
          () => histories[group] ?? StockHistory.empty);

  @override
  Future<Map<String, String>> productNames() =>
      _run('productNames', [], () => names);

  @override
  Future<void> deactivate(String id) => _run('deactivate', [id], () {
        warehouse = {...warehouse, 'is_active': false};
      });

  @override
  Future<void> activate(String id) => _run('activate', [id], () {
        warehouse = {...warehouse, 'is_active': true};
      });

  ({int total, int expired}) expiring = (total: 0, expired: 0);

  @override
  Future<({int total, int expired})> expiringCount(String id,
          {int days = 30}) =>
      _run('expiringCount', [id, days], () => expiring);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('mock: ${invocation.memberName}');
}

/// [n] serili ornek gecmis: seri i'nin guncel miktari (n - i) * 10.
StockHistory sampleHistory(int n, {String prefix = 'p'}) => StockHistory(
      interval: 'week',
      dates: [
        DateTime(2026, 9, 7),
        DateTime(2026, 9, 14),
        DateTime(2026, 9, 21)
      ],
      series: [
        for (var i = 0; i < n; i++)
          StockSeries(
            key: '$prefix$i',
            label: 'Seri $i',
            values: [0, 5, (n - i) * 10.0],
            current: (n - i) * 10.0,
          ),
      ],
    );
