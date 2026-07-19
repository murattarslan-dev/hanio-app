import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class OrderRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<List<Map<String, dynamic>>> list({
    String? status,
    String? paymentStatus,
    String? deliveryStatus,
    String? customerId,
    String? dateFrom,
    String? dateTo,
    double? minTotal,
    double? maxTotal,
  }) async {
    final resp = await _dio.get('/orders', queryParameters: {
      'limit': 100,
      if (status != null && status.isNotEmpty) 'status': status,
      if (paymentStatus != null && paymentStatus.isNotEmpty) 'payment_status': paymentStatus,
      if (deliveryStatus != null && deliveryStatus.isNotEmpty) 'delivery_status': deliveryStatus,
      if (customerId != null && customerId.isNotEmpty) 'customer_id': customerId,
      if (dateFrom != null && dateFrom.isNotEmpty) 'date_from': dateFrom,
      if (dateTo != null && dateTo.isNotEmpty) 'date_to': dateTo,
      if (minTotal != null) 'min_total': minTotal,
      if (maxTotal != null) 'max_total': maxTotal,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/orders/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final resp = await _dio.post('/orders', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<void> setStatus(String id, String status) async =>
      _dio.patch('/orders/$id/status', data: {'status': status});
  Future<void> delete(String id) async => _dio.delete('/orders/$id');

  /// Teslimat: kalemleri (order_item_id + warehouse_id + quantity) teslim eder,
  /// urunlu kalemlerde depodan stok cikisi yapar.
  Future<void> deliver(String id, List<Map<String, dynamic>> lines) async =>
      _dio.post('/orders/$id/deliver', data: {'lines': lines});

  /// Teslimat depo secimi icin: id -> ad.
  Future<Map<String, String>> warehouseNames() async {
    final resp = await _dio.get('/warehouses', queryParameters: {'limit': 100});
    final data = (resp.data['data'] as List?) ?? const [];
    return {for (final e in data) (e['id'] ?? '').toString(): (e['name'] ?? '').toString()};
  }

  /// Musteri secimi/gosterimi: id -> ad.
  Future<Map<String, String>> partnerNames() async {
    final resp = await _dio.get('/customers', queryParameters: {'limit': 100});
    final data = (resp.data['data'] as List?) ?? const [];
    return {for (final e in data) (e['id'] ?? '').toString(): (e['name'] ?? '').toString()};
  }

  /// Urun kalemleri icin: fiyat/kdv otomatik doldurma.
  Future<List<Map<String, dynamic>>> products() async {
    final resp = await _dio.get('/products', queryParameters: {'limit': 200});
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
