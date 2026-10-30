import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import 'stock_history.dart';

class WarehouseRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> list(
      {String? q,
      String? type,
      bool? active,
      int page = 1,
      int limit = 20}) async {
    final resp = await _dio.get('/warehouses', queryParameters: {
      'page': page,
      'limit': limit,
      if (active != null) 'active': '$active',
      if (q != null && q.isNotEmpty) 'q': q,
      if (type != null && type.isNotEmpty) 'type': type,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/warehouses/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Depodaki stoklar + urun bilgileri (product_name, product_sku, unit,
  /// category, brand, min_stock_level). Urun adina gore sirali.
  Future<List<Map<String, dynamic>>> stocks(String id) async {
    final resp = await _dio.get('/warehouses/$id/stocks');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Depodaki son stok hareketleri (giris/cikis/transfer/sayim), yeniden eskiye.
  Future<List<Map<String, dynamic>>> movements(String id,
      {int limit = 8}) async {
    final resp = await _dio.get('/stock-movements',
        queryParameters: {'warehouse_id': id, 'limit': limit});
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Zamana gore stok miktari serileri (rapor grafigi).
  Future<StockHistory> stockHistory(String id,
      {required StockGroup group, required StockRange range}) async {
    final to = DateTime.now();
    final from = to.subtract(Duration(days: range.days));
    String d(DateTime t) =>
        '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
    final resp = await _dio.get('/warehouses/$id/stock-history',
        queryParameters: {'group': group.api, 'from': d(from), 'to': d(to)});
    return StockHistory.fromJson(
        Map<String, dynamic>.from(resp.data['data'] as Map));
  }

  /// Stoklarda urun adini gostermek icin id -> ad haritasi.
  Future<Map<String, String>> productNames() async {
    final resp = await _dio.get('/products', queryParameters: {'limit': 100});
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['id'] ?? '').toString(): (e['name'] ?? '').toString(),
    };
  }

  Future<void> create(Map<String, dynamic> body) async =>
      _dio.post('/warehouses', data: body);
  Future<void> update(String id, Map<String, dynamic> body) async =>
      _dio.patch('/warehouses/$id', data: body);

  /// Depo silinmez, pasife alinir (stogu olan depo pasife alinamaz).
  Future<void> deactivate(String id) async => _dio.delete('/warehouses/$id');
  Future<void> activate(String id) async =>
      _dio.patch('/warehouses/$id', data: {'is_active': true});

  /// Stok hareketi: giris/cikis/transfer/sayim. Backend bakiye, parti ve
  /// ortalama maliyeti gunceller. [allowExpired]: SKT'si gecmis parti onayi.
  Future<void> moveStock(Map<String, dynamic> body,
          {bool allowExpired = false}) async =>
      _dio.post('/stock-movements',
          data: {...body, if (allowExpired) 'allow_expired': true});

  /// Depoda yeni sayim acar (acik sayim varsa API reddeder); sayim id'si.
  Future<String> createCount(String id) async {
    final resp = await _dio.post('/stock-counts', data: {'warehouse_id': id});
    return '${(resp.data['data']?['count'] as Map?)?['id'] ?? ''}';
  }

  /// Depoda SKT'si [days] gun icinde dolacak (gecmisler dahil) satir sayisi.
  Future<({int total, int expired})> expiringCount(String id,
      {int days = 30}) async {
    final resp = await _dio.get('/stock/expiring',
        queryParameters: {'warehouse_id': id, 'days': days});
    final meta = resp.data['meta'] as Map? ?? const {};
    return (
      total: (meta['total'] as num?)?.toInt() ?? 0,
      expired: (meta['expired_count'] as num?)?.toInt() ?? 0
    );
  }
}
