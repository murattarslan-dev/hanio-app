import 'package:dio/dio.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/storage/token_storage.dart';
import 'models/user.dart';

class AuthRepository {
  AuthRepository(this._client, this._storage);

  final DioClient _client;
  final TokenStorage _storage;

  Dio get _dio => _client.dio;

  Future<void> requestOtp(String email) async {
    await _dio.post('/auth/request-otp', data: {'email': email});
  }

  Future<void> registerCompany({
    required String companyName,
    required String ownerName,
    required String email,
  }) async {
    await _dio.post('/auth/register-company', data: {
      'company_name': companyName,
      'owner_name': ownerName,
      'email': email,
    });
  }

  Future<User> verifyOtp({required String email, required String code}) async {
    final resp = await _dio
        .post('/auth/verify-otp', data: {'email': email, 'code': code});
    final data = resp.data['data'] as Map<String, dynamic>;
    await _storage.save(
      access: data['access_token'] as String,
      // Web'de refresh token HttpOnly cookie'de gelir, govdede yoktur.
      refresh: (data['refresh_token'] as String?) ?? '',
    );
    return User.fromJson(data['user'] as Map<String, dynamic>);
  }

  /// Kayitli oturum var mi? Varsa kullaniciyi doner.
  Future<User?> me() async {
    final refresh = await _storage.refreshToken;
    if (refresh == null || refresh.isEmpty) return null;
    try {
      final resp = await _dio.get('/auth/me');
      final data = resp.data['data'] as Map<String, dynamic>;
      return User.fromJson(data['user'] as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> logout() async {
    try {
      await _dio
          .post('/auth/logout'); // access token ile; tum oturumlari iptal eder
    } catch (_) {}
    await _storage.clear();
  }

  Future<List<Map<String, dynamic>>> listSessions() async {
    final resp = await _dio.get('/auth/sessions');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> revokeSession(String id) async {
    await _dio.delete('/auth/sessions/$id');
  }

  /// API hata zarfindan ({error:{message}}) okunabilir mesaj cikarir.
  String errorMessage(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map &&
          data['error'] is Map &&
          data['error']['message'] != null) {
        return data['error']['message'].toString();
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.receiveTimeout) {
        return 'Baglanti kurulamadi. Tekrar dene.';
      }
      return 'Bir seyler ters gitti. Tekrar dene.';
    }
    return 'Bir seyler ters gitti. Tekrar dene.';
  }
}
