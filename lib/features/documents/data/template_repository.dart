import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import 'pdf_template.dart';

/// Belge sablonu, sirket kaydinin bir parcasidir (`companies.document_layout`).
/// Ayri bir endpoint yok; mevcut sirket GET/PATCH'i uzerinden tasinir.
class TemplateRepository {
  final Dio _dio = sl<DioClient>().dio;

  /// Sirket kaydini ham haliyle getirir (logo/unvan onizleme icin de lazim).
  Future<Map<String, dynamic>> company() async {
    final resp = await _dio.get('/companies');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Sirket kaydindan sablonu cozer. Kolon NULL ise varsayilan doner.
  static PdfTemplate templateOf(Map<String, dynamic> company) {
    final raw = company['document_layout'];
    if (raw is Map) return PdfTemplate.fromJson(Map<String, dynamic>.from(raw));
    return PdfTemplate.defaults();
  }

  Future<PdfTemplate> load() async => templateOf(await company());

  Future<void> save(PdfTemplate tpl) async =>
      _dio.patch('/companies', data: {'document_layout': tpl.toJson()});

  /// Sablonu siler; sirket yeniden gomulu varsayilana doner.
  Future<void> reset() async =>
      _dio.patch('/companies', data: {'document_layout': null});
}
