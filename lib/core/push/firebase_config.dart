import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase (FCM) proje ayarlari. Bu degerler gizli DEGIL (istemciye gomulur);
/// Firebase Console -> Proje ayarlari -> Genel'den doldurulur:
/// - Android uygulamasi (com.murattarslan.hanio): "App ID" + google-services.json
///   icindeki "current_key" (androidApiKey).
/// - Web uygulamasi: firebaseConfig'teki apiKey / appId.
/// - Cloud Messaging -> Web Push sertifikalari: "Key pair" (vapidKey, istege
///   bagli; bossa Firebase JS SDK'nin varsayilan FCM anahtari kullanilir).
/// Ayni degerler web/firebase-messaging-sw.js icinde de olmali (web arka plan).
/// Bos kalan platformda push kapali; uygulama normal calisir.
class FirebaseConfig {
  FirebaseConfig._();

  static const projectId = 'hanio-a5157';
  static const messagingSenderId = '653251622614';

  static const androidApiKey = 'AIzaSyBeuP0yP8fRBwiOMwD4Qfp4a3YeA9_Ok4s';
  static const androidAppId = '1:653251622614:android:985ddac6b71d9503c03b77';

  static const webApiKey = 'AIzaSyAwCkLdwUn1Vd6gwoVlXs6QBLUfHH-KzUA';
  static const webAppId = '1:653251622614:web:00e10bdad04c7bfcc03b77';
  static const vapidKey =
      'BOMZvsYiwGbQtAdHy1lqDqLg7M6jNsgGJcPvIfnlY-tu6Inosr9XbgYG1igyO8Y7P3UJqGKPDroucJtl53YjdQU';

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
    if (!filled([webApiKey, webAppId])) return null;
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
