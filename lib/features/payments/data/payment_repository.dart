import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class PaymentRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<List<Map<String, dynamic>>> list({String? customerId}) async {
    final resp = await _dio.get('/payments', queryParameters: {
      'limit': 100,
      if (customerId != null && customerId.isNotEmpty) 'customer_id': customerId,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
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
}
