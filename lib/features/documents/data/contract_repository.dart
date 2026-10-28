import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

/// Sozlesme sablonlari (/contract-templates). Teklife eklenen sablonun metni,
/// teklif imzaya gonderilirken sunucuda doldurulup dondurulur.
class ContractRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<List<Map<String, dynamic>>> list({bool activeOnly = false}) async {
    final resp = await _dio.get('/contract-templates',
        queryParameters: {if (activeOnly) 'active': 1});
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Metinde kullanilabilecek {alan}'lar: [{key, label}].
  Future<List<Map<String, dynamic>>> fields() async {
    final resp = await _dio.get('/contract-templates/fields');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> get(String id) async {
    final resp = await _dio.get('/contract-templates/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> save(
      {String? id,
      required String name,
      required String body,
      required bool active}) async {
    final data = {'name': name, 'body': body, 'is_active': active};
    final resp = id == null
        ? await _dio.post('/contract-templates', data: data)
        : await _dio.put('/contract-templates/$id', data: data);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }
}
