import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import 'task.dart';

class TaskRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Task> items, int total})> list(
      {String? status,
      String? q,
      bool overdue = false,
      int page = 1,
      int limit = 20}) async {
    final resp = await _dio.get('/tasks', queryParameters: {
      'page': page,
      'limit': limit,
      // Gecikmis: tamamlanmamis ve bitisi Istanbul gununden once (API).
      if (overdue) 'overdue': 1,
      if (status != null && status.isNotEmpty) 'status': status,
      if (q != null && q.isNotEmpty) 'q': q,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data
          .map((e) => Task.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      total: total
    );
  }

  /// {task, comments, attachments}
  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/tasks/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<void> create(Map<String, dynamic> body) async {
    await _dio.post('/tasks', data: body);
  }

  Future<void> update(String id, Map<String, dynamic> body) async {
    await _dio.patch('/tasks/$id', data: body);
  }

  Future<void> delete(String id) async {
    await _dio.delete('/tasks/$id');
  }

  Future<void> setStatus(String id, String status,
      {List<String> media = const []}) async {
    await _dio.patch('/tasks/$id/status', data: {
      'status': status,
      if (media.isNotEmpty)
        'media': [
          for (final u in media) {'url': u}
        ],
    });
  }

  Future<void> addComment(String id, String body) async {
    await _dio.post('/tasks/$id/comments', data: {'body': body});
  }

  Future<void> addMedia(String id, XFile file) async {
    final url = await _upload(file);
    await _dio.post('/tasks/$id/attachments',
        data: {'url': url, 'file_name': file.name, 'kind': 'gallery'});
  }

  /// DELETE /tasks/:id/attachments/:aid (owner ya da yukleyen).
  Future<void> deleteAttachment(String id, String attachmentId) async {
    await _dio.delete('/tasks/$id/attachments/$attachmentId');
  }

  Future<String> _upload(XFile file) async {
    final MultipartFile mf = kIsWeb
        ? MultipartFile.fromBytes(await file.readAsBytes(), filename: file.name)
        : await MultipartFile.fromFile(file.path, filename: file.name);
    final form = FormData.fromMap({'file': mf, 'folder': 'tasks'});
    final resp = await _dio.post('/uploads', data: form);
    return resp.data['data']['url'] as String;
  }
}
