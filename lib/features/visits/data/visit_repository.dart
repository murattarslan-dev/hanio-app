import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../logic/visit_rules.dart';

class VisitRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> list({
    String? customerId,
    String? type,
    String? q,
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
      // Musteri adi, amac ya da notta arar (API).
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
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

  /// Musteri secici: sunucuda ada gore arar (ilk 100 kayitla sinirli degil).
  Future<List<Map<String, dynamic>>> searchPartners(String q) async {
    final resp = await _dio.get('/customers', queryParameters: {
      'limit': 30,
      'active': 'true',
      if (q.trim().isNotEmpty) 'q': q.trim(),
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return [for (final e in data) Map<String, dynamic>.from(e as Map)];
  }

  /// Yedek: satirda `customer_name` yoksa (eski API) gorunen kayitlarin
  /// musterileri tek tek okunur ([known]'da olanlar atlanir).
  Future<Map<String, String>> partnerNames(Iterable<String> ids,
      {Map<String, String> known = const {}}) async {
    final missing = visitNameIdsToFetch(ids, known);
    final out = {...known};
    await Future.wait(missing.map((id) async {
      try {
        final resp = await _dio.get('/customers/${Uri.encodeComponent(id)}');
        final d = resp.data['data'];
        if (d is Map) out[id] = (d['name'] ?? '').toString();
      } catch (_) {
        // Ad yalniz etiket: okunamazsa satir "Müşteri" olarak kalir, liste
        // yuklemesi bozulmaz.
      }
    }));
    return out;
  }
}
