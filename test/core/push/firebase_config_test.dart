import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/push/firebase_config.dart';
import 'package:hanio_app/core/push/push_service.dart';

void main() {
  FirebaseOptions? build({
    bool isWeb = false,
    TargetPlatform platform = TargetPlatform.android,
    String projectId = 'hanio',
    String sender = '123',
    String androidKey = 'ak',
    String androidApp = '1:123:android:x',
    String webKey = 'wk',
    String webApp = '1:123:web:x',
    String vapid = 'vk',
  }) =>
      optionsFor(
        isWeb: isWeb,
        platform: platform,
        projectId: projectId,
        messagingSenderId: sender,
        androidApiKey: androidKey,
        androidAppId: androidApp,
        webApiKey: webKey,
        webAppId: webApp,
        vapidKey: vapid,
      );

  test('android: tam ayarla android anahtarlari kullanilir', () {
    final o = build()!;
    expect(o.apiKey, 'ak');
    expect(o.appId, '1:123:android:x');
    expect(o.projectId, 'hanio');
  });

  test('web: VAPID istege bagli', () {
    expect(build(isWeb: true, vapid: ''), isNotNull);
  });

  test('web: web anahtarlari ve authDomain', () {
    final o = build(isWeb: true)!;
    expect(o.apiKey, 'wk');
    expect(o.appId, '1:123:web:x');
    expect(o.authDomain, 'hanio.firebaseapp.com');
  });

  test('eksik ayarda push kapali', () {
    expect(build(projectId: ''), isNull);
    expect(build(androidApp: ' '), isNull);
    expect(build(isWeb: true, webApp: ''), isNull);
    expect(build(platform: TargetPlatform.iOS), isNull);
  });

  test('token govdesi', () {
    expect(
        pushTokenBody('t', 'android'), {'token': 't', 'platform': 'android'});
  });
}
