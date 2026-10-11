import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import 'bundle_pricing.dart';

class BundleRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> listPaged({
    String? q,
    bool? active,
    int page = 1,
    int limit = 20,
  }) async {
    final resp = await _dio.get('/bundles', queryParameters: {
      'page': page,
      'limit': limit,
      if (q != null && q.isNotEmpty) 'q': q,
      if (active != null) 'active': active,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(), total: total);
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/bundles/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Body: {name, code?, description?, price, currency, is_active,
  ///        items:[{product_id, quantity}]}
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final resp = await _dio.post('/bundles', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// PUT: paketi ve bilesen listesini tamamen degistirir.
  Future<void> update(String id, Map<String, dynamic> body) async => _dio.put('/bundles/$id', data: body);

  Future<void> delete(String id) async => _dio.delete('/bundles/$id');

  /// Urun secici icin arama (ad / SKU / barkod).
  Future<List<Map<String, dynamic>>> searchProducts(String q) async {
    final resp = await _dio.get('/products', queryParameters: {
      'limit': 50,
      if (q.isNotEmpty) 'q': q,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<FxTable> rates() async {
    try {
      final resp = await _dio.get('/exchange-rates/latest');
      final data = (resp.data['data'] as List?) ?? const [];
      return FxTable({
        for (final e in data) (e['currency'] ?? '').toString(): (e['rate'] as num?)?.toDouble() ?? 0,
      });
    } catch (_) {
      return const FxTable.empty();
    }
  }
}

/// API yanitindaki bilesenleri (items[].product + quantity) satirlara cevirir.
List<BundleLine> bundleLinesOf(Map<String, dynamic> bundle) => [
      for (final it in (bundle['items'] as List? ?? const []))
        if (it is Map && it['product'] is Map)
          BundleLine(Map<String, dynamic>.from(it['product'] as Map), parseQty(it['quantity'])),
    ];

double parseQty(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
