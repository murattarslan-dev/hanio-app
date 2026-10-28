import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class VisitRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> list({
    String? customerId,
    String? type,
    bool open = false,
    int page = 1,
    int limit = 20,
  }) async {
    final resp = await _dio.get('/visits', queryParameters: {
      'page': page,
      'limit': limit,
      if (customerId != null && customerId.isNotEmpty)
        'customer_id': customerId,
      if (type != null && type.isNotEmpty) 'type': type,
      if (open) 'open': 1,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/visits/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<void> create(Map<String, dynamic> body) async =>
      _dio.post('/visits', data: body);
  Future<void> update(String id, Map<String, dynamic> body) async =>
      _dio.patch('/visits/$id', data: body);
  Future<void> delete(String id) async => _dio.delete('/visits/$id');

  Future<void> checkOut(String id, Map<String, dynamic> body) async =>
      _dio.post('/visits/$id/check-out', data: body);

  /// Musteri secimi/gosterimi icin id -> ad haritasi.
  Future<Map<String, String>> partnerNames() async {
    final resp = await _dio.get('/customers', queryParameters: {'limit': 100});
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['id'] ?? '').toString(): (e['name'] ?? '').toString(),
    };
  }
}
