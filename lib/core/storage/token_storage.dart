import 'package:shared_preferences/shared_preferences.dart';

/// Access/refresh token'lari kalici saklar (web'de localStorage).
/// Klasik SharedPreferences.getInstance() ornegi dahili olarak cache'lenir.
class TokenStorage {
  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';

  Future<void> save({required String access, required String refresh}) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAccess, access);
    await p.setString(_kRefresh, refresh);
  }

  Future<String?> get accessToken async =>
      (await SharedPreferences.getInstance()).getString(_kAccess);

  Future<String?> get refreshToken async =>
      (await SharedPreferences.getInstance()).getString(_kRefresh);

  Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kAccess);
    await p.remove(_kRefresh);
  }
}
