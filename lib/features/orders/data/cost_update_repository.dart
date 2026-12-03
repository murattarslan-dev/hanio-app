import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../logic/cost_updates.dart';

/// Alis sonrasi kart maliyeti kisayolu: oneri (siparisten) ve toplu guncelleme.
class CostUpdateRepository {
  final Dio _dio = sl<DioClient>().dio;

  /// GET /orders/:id/cost-updates (yalniz onayli/teslim alinmis alis siparisi).
  Future<CostUpdatePlan> plan(String orderId) async {
    final resp = await _dio.get('/orders/$orderId/cost-updates');
    return CostUpdatePlan.fromJson(
        Map<String, dynamic>.from(resp.data['data'] as Map));
  }

  /// POST /products/costs; guncellenen urun sayisini doner.
  Future<int> apply(Map<String, dynamic> body) async {
    final resp = await _dio.post('/products/costs', data: body);
    return ((resp.data['data'] as Map?)?['updated'] as num?)?.toInt() ?? 0;
  }
}
