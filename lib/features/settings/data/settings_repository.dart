import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../logic/credit_packages.dart';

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

  /// Teklif hakki hareketleri (en yeni once).
  Future<({List<Map<String, dynamic>> items, int total})> creditHistory(
      {int page = 1, int limit = 30}) async {
    final resp = await _dio.get('/credits/history',
        queryParameters: {'page': page, 'limit': limit});
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  /// Hak paketi katalogu (`GET /credits/packages`).
  Future<CreditCatalog> creditPackages() async {
    final resp = await _dio.get('/credits/packages');
    return CreditCatalog.fromJson(
        Map<String, dynamic>.from(resp.data['data'] as Map));
  }

  /// Play satin almasini API'ye dogrulatir; hak API'de yazilir.
  Future<CreditVerifyResult> verifyPlayPurchase(
      String productId, String purchaseToken) async {
    final resp = await _dio.post('/credits/play/verify',
        data: {'product_id': productId, 'purchase_token': purchaseToken});
    return CreditVerifyResult.fromJson(
        Map<String, dynamic>.from(resp.data['data'] as Map));
  }

  /// Hesap silme iki adimli: once e-postaya kod, sonra kodla silme.
  Future<void> requestDeleteCode() async => _dio.post('/auth/me/delete-code');

  Future<void> deleteAccount(String code) async =>
      _dio.delete('/auth/me', data: {'code': code});

  // ---- KVKK aydinlatma metni (musterilere gosterilen) ----
  Future<Map<String, dynamic>> privacyNotice() async {
    final resp = await _dio.get('/privacy-notice');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// [custom] null = varsayilan sablona don.
  Future<Map<String, dynamic>> savePrivacyNotice(String? custom) async {
    final resp = await _dio.put('/privacy-notice', data: {'custom': custom});
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  // ---- profil imzasi (uzaktan imza linkinde firma adina belgeye eklenir) ----
  Future<String?> signature() async {
    final resp = await _dio.get('/auth/me/signature');
    return resp.data['data']?['signature'] as String?;
  }

  Future<void> saveSignature(String pngDataUrl) async =>
      _dio.put('/auth/me/signature', data: {'signature': pngDataUrl});

  Future<void> deleteSignature() async => _dio.delete('/auth/me/signature');

  // ---- ekip / calisanlar ----
  Future<List<Map<String, dynamic>>> teamUsers() async {
    final resp = await _dio.get('/companies/users');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> inviteUser(
          {required String name, required String email}) async =>
      _dio.post('/companies/invite', data: {'name': name, 'email': email});

  Future<void> removeUser(String id) async =>
      _dio.delete('/companies/users/$id');

  /// Bekleyen davetler (kabul edilmemis; kisi kodla ilk giriste calisan olur).
  Future<List<Map<String, dynamic>>> teamInvitations() async {
    final resp = await _dio.get('/companies/invitations');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> revokeInvitation(String id) async =>
      _dio.delete('/companies/invitations/$id');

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
