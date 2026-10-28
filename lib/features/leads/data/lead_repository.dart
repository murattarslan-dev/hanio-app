import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class LeadRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> list(
      {String? q, String? status, int page = 1, int limit = 20}) async {
    final resp = await _dio.get('/leads', queryParameters: {
      'page': page,
      'limit': limit,
      if (q != null && q.isNotEmpty) 'q': q,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/leads/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<void> create(Map<String, dynamic> body) async =>
      _dio.post('/leads', data: body);
  Future<void> update(String id, Map<String, dynamic> body) async =>
      _dio.patch('/leads/$id', data: body);
  Future<void> delete(String id) async => _dio.delete('/leads/$id');

  Future<void> setStatus(String id, String status, {String? lostReason}) async {
    await _dio.patch('/leads/$id/status', data: {
      'status': status,
      if (lostReason != null && lostReason.isNotEmpty)
        'lost_reason': lostReason,
    });
  }

  /// Adayi partnere cevirir; olusturulan partner (customer) verisini dondurur.
  Future<Map<String, dynamic>> convert(String id) async {
    final resp = await _dio.post('/leads/$id/convert');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }
}
