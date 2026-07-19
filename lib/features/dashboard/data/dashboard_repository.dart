import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class DashboardRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<Map<String, dynamic>> summary({String period = 'month'}) async {
    final resp = await _dio.get('/dashboard/summary', queryParameters: {'period': period});
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }
}
