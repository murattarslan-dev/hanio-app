import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class StockRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<List<Map<String, dynamic>>> movements(
      {String? warehouseId, String? productId}) async {
    final resp = await _dio.get('/stock-movements', queryParameters: {
      if (warehouseId != null && warehouseId.isNotEmpty)
        'warehouse_id': warehouseId,
      if (productId != null && productId.isNotEmpty) 'product_id': productId,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, String>> productNames() async {
    final resp = await _dio.get('/products', queryParameters: {'limit': 200});
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['id'] ?? '').toString(): (e['name'] ?? '').toString()
    };
  }

  Future<Map<String, String>> warehouseNames() async {
    final resp = await _dio.get('/warehouses', queryParameters: {'limit': 100});
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['id'] ?? '').toString(): (e['name'] ?? '').toString()
    };
  }

  Future<Map<String, String>> userNames() async {
    final resp = await _dio.get('/companies/users');
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['id'] ?? '').toString(): (e['name'] ?? '').toString()
    };
  }
}
