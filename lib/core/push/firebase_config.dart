import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase (FCM) proje ayarlari. Bu degerler gizli DEGIL (istemciye gomulur);
/// Firebase Console -> Proje ayarlari -> Genel'den doldurulur:
/// - Android uygulamasi (com.murattarslan.hanio): "App ID" + google-services.json
///   icindeki "current_key" (androidApiKey).
/// - Web uygulamasi: firebaseConfig'teki apiKey / appId.
/// - Cloud Messaging -> Web Push sertifikalari: "Key pair" (vapidKey).
/// Ayni degerler web/firebase-messaging-sw.js icinde de olmali (web arka plan).
/// Bos kalan platformda push kapali; uygulama normal calisir.
class FirebaseConfig {
  FirebaseConfig._();

  static const projectId = '';
  static const messagingSenderId = '';

  static const androidApiKey = '';
  static const androidAppId = '';

  static const webApiKey = '';
  static const webAppId = '';
  static const vapidKey = '';

  /// Bu platform icin ayarlar; eksikse null (push devre disi).
  static FirebaseOptions? get current => optionsFor(
        isWeb: kIsWeb,
        platform: defaultTargetPlatform,
        projectId: projectId,
        messagingSenderId: messagingSenderId,
        androidApiKey: androidApiKey,
        androidAppId: androidAppId,
        webApiKey: webApiKey,
        webAppId: webAppId,
        vapidKey: vapidKey,
      );
}

/// Platforma gore FirebaseOptions; zorunlu alanlardan biri bossa null.
/// Web'de VAPID anahtari olmadan token alinamaz, o da zorunlu.
@visibleForTesting
FirebaseOptions? optionsFor({
  required bool isWeb,
  required TargetPlatform platform,
  required String projectId,
  required String messagingSenderId,
  required String androidApiKey,
  required String androidAppId,
  required String webApiKey,
  required String webAppId,
  required String vapidKey,
}) {
  bool filled(List<String> v) => v.every((s) => s.trim().isNotEmpty);
  if (!filled([projectId, messagingSenderId])) return null;
  if (isWeb) {
    if (!filled([webApiKey, webAppId, vapidKey])) return null;
    return FirebaseOptions(
      apiKey: webApiKey,
      appId: webAppId,
      messagingSenderId: messagingSenderId,
      projectId: projectId,
      authDomain: '$projectId.firebaseapp.com',
    );
  }
  if (platform == TargetPlatform.android) {
    if (!filled([androidApiKey, androidAppId])) return null;
    return FirebaseOptions(
      apiKey: androidApiKey,
      appId: androidAppId,
      messagingSenderId: messagingSenderId,
      projectId: projectId,
    );
  }
  return null; // iOS henuz yok
}
