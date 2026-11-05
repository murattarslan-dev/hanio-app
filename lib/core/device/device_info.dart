import 'dart:ui' as ui;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Cihaz/uygulama metadatasini toplar ve HTTP header map'i olarak doner.
/// Header'lar backend'de auth_tokens'a kaydedilir (oturum/cihaz bilgisi).
Future<Map<String, String>> collectDeviceHeaders() async {
  final headers = <String, String>{};

  // Uygulama versiyonu
  try {
    final pkg = await PackageInfo.fromPlatform();
    headers['X-App-Version'] = pkg.version;
    headers['X-Build-Number'] = pkg.buildNumber;
  } catch (_) {
    // Bilincli: surum bilgisi istege bagli baslik; okunamazsa gonderilmez.
  }

  // Dil
  headers['X-Language'] = ui.PlatformDispatcher.instance.locale.toLanguageTag();

  // Cihaz / OS
  final info = DeviceInfoPlugin();
  try {
    if (kIsWeb) {
      final w = await info.webBrowserInfo;
      headers['X-Device-Os'] = 'web';
      headers['X-Device-Name'] = w.browserName.name;
      headers['X-Device-Model'] = w.platform ?? '';
      headers['X-Os-Version'] = w.appVersion ?? '';
    } else {
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final a = await info.androidInfo;
          headers['X-Device-Os'] = 'android';
          headers['X-Os-Version'] =
              'Android ${a.version.release} (SDK ${a.version.sdkInt})';
          headers['X-Device-Model'] = '${a.manufacturer} ${a.model}';
          headers['X-Device-Name'] = a.model;
        case TargetPlatform.iOS:
          final i = await info.iosInfo;
          headers['X-Device-Os'] = 'ios';
          headers['X-Os-Version'] = '${i.systemName} ${i.systemVersion}';
          headers['X-Device-Model'] = i.utsname.machine;
          headers['X-Device-Name'] = i.name;
        default:
          headers['X-Device-Os'] = defaultTargetPlatform.name;
      }
    }
  } catch (_) {
    // Bilincli: cihaz bilgisi istege bagli baslik; okunamazsa gonderilmez.
  }

  // Bos degerleri at + header'da satir sonu olmasin (ASCII guvenligi)
  headers.removeWhere((_, v) => v.trim().isEmpty);
  headers.updateAll(
      (_, v) => v.replaceAll('\n', ' ').replaceAll('\r', ' ').trim());
  return headers;
}
