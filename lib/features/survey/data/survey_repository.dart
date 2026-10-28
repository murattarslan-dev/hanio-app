import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class SurveyRepository {
  final Dio _dio = sl<DioClient>().dio;

  /// Anket sorulari. all=true -> pasifler de gelir (yonetim ekrani).
  Future<List<Map<String, dynamic>>> questions({bool all = false}) async {
    final resp = await _dio
        .get('/visit-survey-questions', queryParameters: {if (all) 'all': '1'});
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> createQuestion(Map<String, dynamic> body) async =>
      _dio.post('/visit-survey-questions', data: body);
  Future<void> updateQuestion(String id, Map<String, dynamic> body) async =>
      _dio.patch('/visit-survey-questions/$id', data: body);
  Future<void> deleteQuestion(String id) async =>
      _dio.delete('/visit-survey-questions/$id');

  /// Ziyaretin cevaplari: questionId -> value.
  Future<Map<String, String>> answers(String visitId) async {
    final resp = await _dio.get('/visits/$visitId/survey');
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['question_id'] ?? '').toString(): (e['value'] ?? '').toString(),
    };
  }

  Future<void> saveAnswers(String visitId, Map<String, String?> values) async {
    final answers = [
      for (final e in values.entries) {'question_id': e.key, 'value': e.value},
    ];
    await _dio.put('/visits/$visitId/survey', data: {'answers': answers});
  }
}
