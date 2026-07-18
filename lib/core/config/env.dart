import 'package:flutter/foundation.dart';

/// API hedefi.
/// - Override:  --dart-define=API_BASE_URL=...  (her zaman oncelikli)
/// - Release:   prod
/// - Debug:     web -> localhost, Android emulator -> 10.0.2.2
class Env {
  Env._();

  static const _override = String.fromEnvironment('API_BASE_URL', defaultValue: '');

  static const prod = 'https://mio-api-production-068b.up.railway.app/api/v1';
  static const _localAndroid = 'http://10.0.2.2:8080/api/v1';
  static const _localWeb = 'http://localhost:8080/api/v1';

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    if (kReleaseMode) return prod;
    return kIsWeb ? _localWeb : _localAndroid;
  }
}
