import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../config/env.dart';
import '../storage/token_storage.dart';
import '../update/force_update.dart';

/// Dio + interceptor: access token ekler, 401'de refresh_token ile yeniler,
/// refresh de basarisizsa onSessionExpired'i tetikler. 426 upgrade_required
/// gelirse onUpgradeRequired'i tetikler (zorunlu guncelleme).
class DioClient {
  DioClient(this._storage, [Map<String, String> deviceHeaders = const {}]) {
    final options = BaseOptions(
      baseUrl: Env.baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      headers: {
        'Content-Type': 'application/json',
        ...deviceHeaders,
        // Web: refresh token govdede degil HttpOnly cookie'de gelsin
        // (localStorage'daki token XSS ile okunabilirdi). API bu header'i
        // X-Device-Os: web ile birlikte gorunce cookie verir.
        if (kIsWeb) 'X-Auth-Cookie': '1',
      },
      // Web: cookie'nin api.hanio.app'e gidip gelmesi icin (CORS credentials).
      // IO platformlarinda yok sayilir.
      extra: kIsWeb ? const {'withCredentials': true} : const {},
    );
    dio = Dio(options);
    _bare = Dio(options);
    dio.interceptors
        .add(InterceptorsWrapper(onRequest: _onRequest, onError: _onError));
  }

  late final Dio dio;
  late final Dio _bare; // refresh ve herkese acik uclar icin (interceptor'suz)

  /// Oturumsuz (herkese acik) uclar icin istemci: Authorization eklemez,
  /// 401'de refresh denemez. `/public/*` cagrilari bunu kullanmali; aksi halde
  /// musterinin actigi imza linkine giris yapmis kullanicinin token'i gider.
  Dio get public => _bare;
  final TokenStorage _storage;

  /// Refresh basarisiz olunca (oturum bitti) cagrilir.
  void Function()? onSessionExpired;

  /// API istemci surumunu eski bulunca (426) minimum surumle cagrilir.
  void Function(String minVersion)? onUpgradeRequired;

  Future<bool>? _refreshing;

  // Sadece bu (public) uclar token/refresh mekanizmasi disinda kalir.
  // Dikkat: /auth/me ve token gerektiren digerleri BURADA DEGIL.
  static const _skipAuthPaths = [
    '/auth/request-otp',
    '/auth/verify-otp',
    '/auth/register-company',
    '/auth/refresh',
  ];

  bool _skipAuth(String path) => _skipAuthPaths.any((p) => path.contains(p));

  Future<void> _onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    if (!_skipAuth(options.path)) {
      final token = await _storage.accessToken;
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  Future<void> _onError(
      DioException err, ErrorInterceptorHandler handler) async {
    final minVersion = upgradeRequiredMinVersion(err);
    if (minVersion != null) {
      onUpgradeRequired?.call(minVersion);
      return handler.next(err);
    }
    final opts = err.requestOptions;
    final retried = opts.extra['retried'] == true;
    if (err.response?.statusCode == 401 && !_skipAuth(opts.path) && !retried) {
      final ok = await _refreshOnce();
      if (ok) {
        try {
          final token = await _storage.accessToken;
          opts.headers['Authorization'] = 'Bearer $token';
          opts.extra['retried'] = true;
          final clone = await dio.fetch(opts);
          return handler.resolve(clone);
        } on DioException catch (e) {
          // Asil sonuc ikinci denemeninkidir: ilk 401 donerse cagiran gercek
          // hatayi (baglanti, 409, 502 ...) goremez, oturum bitmis sanir.
          return handler.next(e);
        }
      } else {
        onSessionExpired?.call();
      }
    }
    handler.next(err);
  }

  Future<bool> _refreshOnce() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    final refresh = await _storage.refreshToken;
    if (refresh == null || refresh.isEmpty) return false;
    try {
      // Web'de refresh token cookie'de: govde bos gider, API cookie'yi okur.
      final body = refresh == TokenStorage.cookieMarker
          ? const <String, dynamic>{}
          : {'refresh_token': refresh};
      final resp = await _bare.post('/auth/refresh', data: body);
      final data = resp.data['data'] as Map<String, dynamic>;
      await _storage.save(
        access: data['access_token'] as String,
        refresh: (data['refresh_token'] as String?) ?? '',
      );
      return true;
    } on DioException catch (e) {
      // Yalniz API'nin reddettigi refresh oturumu kapatir; ag hatasi/5xx'te
      // token'lar durur, bir sonraki istek yeniden dener.
      final code = e.response?.statusCode;
      if (code == 400 || code == 401) await _storage.clear();
      return false;
    } catch (_) {
      return false;
    }
  }
}
