import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../logic/activity_filter.dart';
import '../logic/lifecycle_plan.dart';

List<Map<String, dynamic>> _list(dynamic data) => ((data as List?) ?? const [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();

/// Islem gecmisi (API: /activity). Liste tum modullerin islemlerini verir;
/// eylemler (iptal, yeniden aktif etme, kalici silme) yalniz owner'a aciktir
/// ve once [preview] ile etkiler/engeller okunur.
class ActivityRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> list(ActivityFilter f,
      {int page = 1, int limit = 20}) async {
    final resp = await _dio.get('/activity',
        queryParameters: {...f.toQuery(), 'page': page, 'limit': limit});
    final data = _list(resp.data['data']);
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (items: data, total: total);
  }

  /// Etki/zincir/engel onizlemesi (yazmaz).
  Future<LifePlan> preview(String module, String id, String action,
      {bool includeDependents = false}) async {
    final resp = await _dio.post(
        '/activity/${Uri.encodeComponent(module)}/${Uri.encodeComponent(id)}/preview',
        data: {'action': action, 'include_dependents': includeDependents});
    return LifePlan.fromJson(
        Map<String, dynamic>.from(resp.data['data'] as Map));
  }

  /// Eylemi uygular. Engel varsa [LifeBlockedException] firlatir.
  Future<void> apply(String module, String id, String action,
      {bool includeDependents = false, String? reason}) async {
    final path =
        '/activity/${Uri.encodeComponent(module)}/${Uri.encodeComponent(id)}';
    try {
      if (action == LifeAction.delete) {
        await _dio.delete(path);
      } else {
        await _dio.post('$path/$action', data: {
          if (includeDependents) 'include_dependents': true,
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        });
      }
    } on DioException catch (e) {
      final blocked = LifeBlockedException.fromDio(e);
      if (blocked != null) throw blocked;
      rethrow;
    }
  }

  /// Filtre: sirket kullanicilari.
  Future<List<Map<String, dynamic>>> users() async {
    final resp = await _dio.get('/companies/users');
    return _list(resp.data['data']);
  }

  /// Filtre: partner aramasi (musteri + tedarikci, pasifler dahil).
  Future<List<Map<String, dynamic>>> searchPartners(String q) async {
    final resp = await _dio.get('/customers', queryParameters: {
      'limit': 50,
      if (q.trim().isNotEmpty) 'q': q.trim(),
    });
    return _list(resp.data['data']);
  }
}
