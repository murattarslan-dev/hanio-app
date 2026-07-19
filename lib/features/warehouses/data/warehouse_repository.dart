import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class WarehouseRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> list({String? q, String? type, int page = 1, int limit = 20}) async {
    final resp = await _dio.get('/warehouses', queryParameters: {
      'page': page,
      'limit': limit,
      if (q != null && q.isNotEmpty) 'q': q,
      if (type != null && type.isNotEmpty) 'type': type,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(), total: total);
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/warehouses/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<List<Map<String, dynamic>>> stocks(String id) async {
    final resp = await _dio.get('/warehouses/$id/stocks');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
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

  Future<void> create(Map<String, dynamic> body) async => _dio.post('/warehouses', data: body);
  Future<void> update(String id, Map<String, dynamic> body) async =>
      _dio.patch('/warehouses/$id', data: body);
  Future<void> delete(String id) async => _dio.delete('/warehouses/$id');

  /// Stok hareketi: giris/cikis/transfer. Backend stocks bakiyesini gunceller.
  Future<void> moveStock(Map<String, dynamic> body) async =>
      _dio.post('/stock-movements', data: body);
}
