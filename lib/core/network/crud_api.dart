import 'package:dio/dio.dart';

/// Tum moduller icin ortak CRUD istekleri (API zarfi: {success, data}).
class CrudApi {
  CrudApi(this._dio, this.path);

  final Dio _dio;
  final String path;

  Future<List<Map<String, dynamic>>> list({String? q}) async {
    final resp = await _dio.get('/$path', queryParameters: {
      'limit': 100,
      if (q != null && q.isNotEmpty) 'q': q,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final resp = await _dio.post('/$path', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> update(
      String id, Map<String, dynamic> body) async {
    final resp = await _dio.patch('/$path/$id', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<void> delete(String id) async {
    await _dio.delete('/$path/$id');
  }
}
