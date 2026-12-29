import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/push/push_service.dart';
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
      final user = data['user'] as Map<String, dynamic>;
      final company = data['company'];
      // Eski API bayragi hic donmez: asistan kapali.
      final enabled = company is Map && company['assistant_enabled'] == true ||
          user['assistant_enabled'] == true;
      return User.fromJson(user, assistantEnabled: enabled);
    } on DioException catch (e) {
      // Yalniz yetki hatasi (401/403, yenileme basarisiz) oturumu yok sayar.
      // Ag/sunucu hatasinda oturum gecerli olabilir: cagirana iletilir,
      // acilis ekrani "Tekrar dene" gosterir (girise atmaz).
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) return null;
      rethrow;
    }
  }

  /// Cikis. Varsayilan yalniz bu oturumu kapatir ve bu cihazin push kaydini
  /// sildirir (`scope=current`); [allDevices] tum oturumlari kapatir. Web'de
  /// refresh cookie'sini API siler. Istek basarisiz olsa da yerel oturum
  /// temizlenir (cikis her zaman tamamlanir).
  Future<void> logout({bool allDevices = false}) async {
    try {
      await _dio.post('/auth/logout',
          data: logoutBody(allDevices: allDevices, fid: _currentFid()));
    } catch (_) {
      // Ag hatasinda da cikis yerelde tamamlanir; sunucu oturumu suresi
      // dolunca kendiliginden gecersizlesir.
    }
    await _storage.clear();
  }

  String? _currentFid() =>
      sl.isRegistered<PushService>() ? sl<PushService>().currentFid : null;

  Future<List<Map<String, dynamic>>> listSessions() async {
    final resp = await _dio.get('/auth/sessions');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> revokeSession(String id) async {
    await _dio.delete('/auth/sessions/$id');
  }

  /// Kullaniciya gosterilecek hata metni: ortak `apiErrorMessage`
  /// (no_credits, 426 surum, baglanti vb. eslemeleri dahil).
  String errorMessage(Object e) => apiErrorMessage(e);
}

/// `/auth/logout` govdesi: bu cihaz icin `scope=current` + (varsa) FID; tum
/// cihazlar icin `scope=all` (API varsayilani).
Map<String, dynamic> logoutBody({required bool allDevices, String? fid}) {
  if (allDevices) return {'scope': 'all'};
  final f = fid?.trim() ?? '';
  return {'scope': 'current', if (f.isNotEmpty) 'fid': f};
}
