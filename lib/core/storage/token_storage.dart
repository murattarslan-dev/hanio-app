import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Access/refresh token'lari kalici saklar.
///
/// - Android (ve diger native platformlar): flutter_secure_storage (Keystore ile
///   sifreli). Duz SharedPreferences XML'i cihaz yedegine/aktarimina girer ve
///   root'lu cihazda okunur; refresh token 7 gun gecerli oldugu icin burada tutulmaz.
/// - Web: localStorage (SharedPreferences). Tarayicida daha guvenli bir secenek
///   icin API'nin HttpOnly cookie vermesi gerekir; simdilik ayni origin'deki
///   script'lerden korunma CSP/_headers ile saglanir.
///
/// Eski surumden kalan SharedPreferences token'lari ilk okumada guvenli alana
/// tasinir ve eski kopya silinir (kullanici yeniden giris yapmaz).
class TokenStorage {
  /// [secureEnabled] false: her platformda SharedPreferences (testler; plugin
  /// kanali olmayan ortamda secure storage cagrisi askida kalir).
  TokenStorage({FlutterSecureStorage? secure, bool? secureEnabled})
      : _secure = secure ?? const FlutterSecureStorage(),
        _useSecure = secureEnabled ?? !kIsWeb;

  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';

  final FlutterSecureStorage _secure;
  final bool _useSecure;
  bool _migrated = false;

  Future<void> save({required String access, required String refresh}) async {
    if (_useSecure) {
      await _secure.write(key: _kAccess, value: access);
      await _secure.write(key: _kRefresh, value: refresh);
      return;
    }
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAccess, access);
    await p.setString(_kRefresh, refresh);
  }

  Future<String?> get accessToken => _read(_kAccess);

  Future<String?> get refreshToken => _read(_kRefresh);

  Future<String?> _read(String key) async {
    if (!_useSecure) return (await SharedPreferences.getInstance()).getString(key);
    await _migrateFromPrefs();
    try {
      return await _secure.read(key: key);
    } catch (_) {
      // Keystore okunamadi (cihaz kilidi/anahtar bozuldu): oturum yok say.
      return null;
    }
  }

  Future<void> clear() async {
    if (_useSecure) {
      await _secure.delete(key: _kAccess);
      await _secure.delete(key: _kRefresh);
    }
    final p = await SharedPreferences.getInstance();
    await p.remove(_kAccess);
    await p.remove(_kRefresh);
  }

  /// Eski (duz) depodaki token'lari bir kez guvenli alana tasir.
  Future<void> _migrateFromPrefs() async {
    if (_migrated) return;
    _migrated = true;
    try {
      final p = await SharedPreferences.getInstance();
      final access = p.getString(_kAccess);
      final refresh = p.getString(_kRefresh);
      if (access != null && refresh != null && (await _secure.read(key: _kRefresh)) == null) {
        await _secure.write(key: _kAccess, value: access);
        await _secure.write(key: _kRefresh, value: refresh);
      }
      await p.remove(_kAccess);
      await p.remove(_kRefresh);
    } catch (_) {
      // Tasima basarisizsa kullanici en kotu yeniden giris yapar.
    }
  }
}
