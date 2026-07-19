import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class SettingsRepository {
  final Dio _dio = sl<DioClient>().dio;

  /// Kullanici + sirket bilgisi.
  Future<Map<String, dynamic>> me() async {
    final resp = await _dio.get('/auth/me');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<void> updateProfile(Map<String, dynamic> body) async =>
      _dio.patch('/auth/me', data: body);

  Future<void> updateCompany(Map<String, dynamic> body) async =>
      _dio.patch('/companies', data: body);

  Future<void> updatePlan(String plan) async =>
      _dio.patch('/companies/plan', data: {'plan': plan});

  Future<void> deleteAccount() async => _dio.delete('/auth/me');

  // ---- ekip / calisanlar ----
  Future<List<Map<String, dynamic>>> teamUsers() async {
    final resp = await _dio.get('/companies/users');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> inviteUser({required String name, required String email}) async =>
      _dio.post('/companies/invite', data: {'name': name, 'email': email});

  Future<void> removeUser(String id) async => _dio.delete('/companies/users/$id');

  /// Gorsel yukler, public URL doner.
  Future<String> uploadImage(XFile file, String folder) async {
    final MultipartFile mf = kIsWeb
        ? MultipartFile.fromBytes(await file.readAsBytes(), filename: file.name)
        : await MultipartFile.fromFile(file.path, filename: file.name);
    final form = FormData.fromMap({'file': mf, 'folder': folder});
    final resp = await _dio.post('/uploads', data: form);
    return resp.data['data']['url'] as String;
  }
}
