import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../network/dio_client.dart';
import 'firebase_config.dart';

/// FCM push bildirimleri: Firebase'i baslatir, giristen sonra izin ister,
/// cihazi FCM'e kaydeder (register) ve gelen Firebase Installation ID'yi
/// (onRegistered) API'ye yazar (POST /push/tokens, `fid`). API gonderimde
/// FCM v1 message.fid kullanir. Cikista API (/auth/logout) kullanicinin
/// kayitlarini zaten siler.
///
/// Uygulama arka plandayken/kapaliyken bildirimi sistem gosterir (Android
/// bildirim cubugu, web'de firebase-messaging-sw.js). Onplandayken FCM
/// bildirim gostermez; [messengerKey] ile SnackBar olarak gosterilir.
///
/// Dokunulan bildirimin `data`'si [opened] akisina duser (Android: arka
/// plandan/kapali uygulamadan acilis, onplanda SnackBar "Aç"). Web'de arka
/// plan tiklamasi SW'de `fcm_options.link` adresini acar. Hedefe yonlendirme
/// core'da degil, main.dart'ta (notifications modulu) yapilir.
class PushService {
  PushService(this._client);

  final DioClient _client;

  /// MaterialApp.scaffoldMessengerKey; onplan bildirimleri buraya duser.
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

  bool _ready = false;
  String? _registered; // "<userId>|<fid>": ayni kaydi tekrar gonderme
  String? _userId;
  StreamSubscription<String>? _registeredSub;

  final _opened = StreamController<Map<String, String>>.broadcast();
  final _foreground = StreamController<Map<String, String>>.broadcast();

  /// Kullanicinin dokundugu bildirimin data alanlari.
  Stream<Map<String, String>> get opened => _opened.stream;

  /// Onplanda gelen bildirimin data alanlari (rozet yenileme icin).
  Stream<Map<String, String>> get foreground => _foreground.stream;

  /// Bu cihazin API'ye kaydedilmis Firebase Installation ID'si (yoksa null).
  /// "Bu cihazdan cik" yalniz bu kaydi sildirmek icin gonderir.
  String? get currentFid {
    final r = _registered;
    if (r == null) return null;
    final i = r.indexOf('|');
    return i < 0 || i == r.length - 1 ? null : r.substring(i + 1);
  }

  /// main()'de bir kez. Ayar yoksa ya da Firebase baslamazsa sessizce kapali kalir.
  Future<void> init() async {
    final options = FirebaseConfig.current;
    if (options == null) return;
    try {
      await Firebase.initializeApp(options: options);
      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.onMessageOpenedApp
          .listen((m) => _opened.add(pushDataOf(m.data)));
      _ready = true;
    } catch (e) {
      debugPrint('[push] Firebase baslatilamadi: $e');
    }
  }

  /// Uygulama kapaliyken dokunulan bildirim (Android). [opened] dinlenmeye
  /// baslandiktan sonra bir kez cagrilir; varsa akisa ekler.
  Future<void> deliverInitialMessage() async {
    if (!_ready || kIsWeb) return;
    try {
      final m = await FirebaseMessaging.instance.getInitialMessage();
      if (m != null) _opened.add(pushDataOf(m.data));
    } catch (e) {
      debugPrint('[push] ilk mesaj okunamadi: $e');
    }
  }

  /// Oturum acildiginda: izin iste, cihazi FCM'e kaydet; FID geldikce
  /// (ilk kayit ve her degisim) API'ye yaz.
  Future<void> onLoggedIn(String userId) async {
    if (!_ready) return;
    _userId = userId;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // Once dinle, sonra kaydet: onRegistered kayit tamamlaninca ve FID her
      // degistiginde Firebase Installation ID'yi verir.
      _registeredSub ??= messaging.onRegistered.listen(_register);
      // Web: VAPID bossa SDK varsayilan FCM anahtarini kullanir.
      const vapid = FirebaseConfig.vapidKey;
      await messaging.register(
          vapidKey: kIsWeb && vapid.isNotEmpty ? vapid : null);
    } catch (e) {
      debugPrint('[push] kayit yapilamadi: $e');
    }
  }

  /// Cihazin bildirim izni: true (izinli / gecici), false (reddedilmis),
  /// null (push kapali ya da durum okunamadi). Tercihler ekrani uyari icin.
  Future<bool?> notificationsAllowed() async {
    if (!_ready) return null;
    try {
      final s = await FirebaseMessaging.instance.getNotificationSettings();
      switch (s.authorizationStatus) {
        case AuthorizationStatus.authorized:
        case AuthorizationStatus.provisional:
          return true;
        case AuthorizationStatus.denied:
        case AuthorizationStatus.deniedPermanently:
          return false;
        case AuthorizationStatus.notDetermined:
          return null;
      }
    } catch (_) {
      return null;
    }
  }

  /// Izni yeniden ister ve verildiyse cihazi kaydeder. Sonucu dondurur.
  /// Android 13+ / tarayici izni bir kez reddedilince sistem penceresi
  /// yeniden acilmaz; o durumda kullanici cihaz ayarlarindan izin vermeli.
  Future<bool?> requestNotificationPermission() async {
    final uid = _userId;
    if (!_ready) return null;
    if (uid != null) {
      _registered = null;
      await onLoggedIn(uid);
    } else {
      try {
        await FirebaseMessaging.instance.requestPermission();
      } catch (_) {
        // Bilincli: izin penceresi acilamazsa durum asagida yeniden okunur.
      }
    }
    return notificationsAllowed();
  }

  /// Oturum kapandiginda: sonraki giriste token yeniden kaydedilsin.
  void onLoggedOut() {
    _userId = null;
    _registered = null;
  }

  Future<void> _register(String fid) async {
    final uid = _userId;
    if (uid == null) return;
    final key = '$uid|$fid';
    if (_registered == key) return;
    try {
      await _client.dio
          .post('/push/tokens', data: pushTokenBody(fid, pushPlatform()));
      _registered = key;
    } catch (e) {
      debugPrint('[push] FID kaydedilemedi: $e');
    }
  }

  void _showForeground(RemoteMessage m) {
    final data = pushDataOf(m.data);
    _foreground.add(data);
    final n = m.notification;
    if (n == null) return;
    final text =
        [n.title, n.body].where((s) => s != null && s.isNotEmpty).join('\n');
    if (text.isEmpty) return;
    messengerKey.currentState?.showSnackBar(SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 6),
      action: data.isEmpty
          ? null
          : SnackBarAction(
              label: l10nCurrent.corePushOpen,
              onPressed: () => _opened.add(data)),
    ));
  }
}

/// API'nin bekledigi platform adi.
String pushPlatform() {
  if (kIsWeb) return 'web';
  return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
}

/// FCM data haritasini string haritaya cevirir (bos degerler atilir).
Map<String, String> pushDataOf(Map<String, dynamic> data) => {
      for (final e in data.entries)
        if (e.value != null && '${e.value}'.isNotEmpty) e.key: '${e.value}',
    };

/// POST /push/tokens govdesi: Firebase Installation ID + platform.
Map<String, String> pushTokenBody(String fid, String platform) =>
    {'fid': fid, 'platform': platform};
