import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class PaymentRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> list({String? customerId, int page = 1, int limit = 20}) async {
    final resp = await _dio.get('/payments', queryParameters: {
      'page': page,
      'limit': limit,
      if (customerId != null && customerId.isNotEmpty) 'customer_id': customerId,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(), total: total);
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/payments/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final resp = await _dio.post('/payments', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Musterinin acik (odenmemis) taksitleri.
  Future<List<Map<String, dynamic>>> openInstallments(String customerId) async {
    final resp = await _dio
        .get('/wallet/open-installments', queryParameters: {'customer_id': customerId});
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, String>> partnerNames() async {
    final resp = await _dio.get('/customers', queryParameters: {'limit': 100});
    final data = (resp.data['data'] as List?) ?? const [];
    return {for (final e in data) (e['id'] ?? '').toString(): (e['name'] ?? '').toString()};
  }

  // ---- kasalar ----
  Future<List<Map<String, dynamic>>> cashAccounts() async {
    final resp = await _dio.get('/cash-accounts');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> createCashAccount(Map<String, dynamic> body) async =>
      _dio.post('/cash-accounts', data: body);

  /// Guncel kurlar: {'USD': 34.2, 'EUR': 37.1}
  Future<Map<String, double>> latestRates() async {
    final resp = await _dio.get('/exchange-rates/latest');
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['currency'] ?? '').toString(): (e['rate'] as num?)?.toDouble() ?? 0,
    };
  }
}
