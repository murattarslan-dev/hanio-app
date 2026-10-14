import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

/// Teklif imza sureci. Firma tarafi /orders/:id/signature-requests, musteri
/// tarafi (oturumsuz) /public/sign/:token uclarini kullanir.
class SigningRepository {
  final Dio _dio = sl<DioClient>().dio;

  Map<String, dynamic> _data(Response r) => Map<String, dynamic>.from(r.data['data'] as Map);

  // ---- firma ----
  Future<List<Map<String, dynamic>>> requests(String orderId) async {
    final resp = await _dio.get('/orders/$orderId/signature-requests');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// method: 'link' (musteriye imza maili) | 'pdf' (islak imza icin belge).
  Future<Map<String, dynamic>> create(String orderId,
          {required String method, String? email, String? name}) async =>
      _data(await _dio.post('/orders/$orderId/signature-requests', data: {
        'method': method,
        if (email != null) 'recipient_email': email,
        if (name != null && name.trim().isNotEmpty) 'recipient_name': name.trim(),
      }));

  Future<Map<String, dynamic>> cancel(String orderId, String requestId) async =>
      _data(await _dio.post('/orders/$orderId/signature-requests/$requestId/cancel'));

  /// Islak imzali belgeyi yukler ve teklifi onaylatir.
  Future<Map<String, dynamic>> uploadSigned(
      String orderId, String requestId, Uint8List bytes, String name, String mime) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: name, contentType: DioMediaType.parse(mime)),
      'folder': 'signed',
    });
    final up = await _dio.post('/uploads', data: form);
    final url = (up.data['data']?['url'] ?? '').toString();
    return _data(await _dio.post('/orders/$orderId/signature-requests/$requestId/complete',
        data: {'file_url': url, 'file_name': name}));
  }

  /// Gonderenin profil imzasi (yoksa null).
  Future<String?> mySignature() async {
    final resp = await _dio.get('/auth/me/signature');
    return resp.data['data']?['signature'] as String?;
  }

  Future<void> saveMySignature(String png) async => _dio.put('/auth/me/signature', data: {'signature': png});

  Future<Map<String, dynamic>> customer(String id) async => _data(await _dio.get('/customers/$id'));

  // ---- musteri (oturumsuz) ----
  Future<Map<String, dynamic>> publicGet(String token) async => _data(await _dio.get('/public/sign/$token'));

  Future<Map<String, dynamic>> publicSign(String token,
          {required String name, String title = '', required String signature}) async =>
      _data(await _dio.post('/public/sign/$token/sign', data: {
        'signer_name': name,
        'signer_title': title,
        'signature': signature,
        'accept_terms': true,
        'accept_kvkk': true,
      }));

  /// Imza sayfasinda gosterilen KVKK aydinlatma metni (veri sorumlusu: teklifi gonderen sirket).
  Future<Map<String, dynamic>> publicNotice(String token) async =>
      _data(await _dio.get('/public/sign/$token/privacy-notice'));

  /// Sirketin herkese acik aydinlatma metni (mail/PDF baglantisi).
  Future<Map<String, dynamic>> companyNotice(String companyId) async =>
      _data(await _dio.get('/public/privacy-notice/$companyId'));

  Future<Map<String, dynamic>> publicDecline(String token, String reason) async =>
      _data(await _dio.post('/public/sign/$token/decline', data: {'reason': reason}));
}
