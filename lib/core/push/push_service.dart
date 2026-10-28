import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../network/dio_client.dart';
import 'firebase_config.dart';

/// FCM push bildirimleri: Firebase'i baslatir, giristen sonra izin ister ve
/// cihaz token'ini API'ye kaydeder (POST /push/tokens). Cikista API
/// (/auth/logout) kullanicinin token'larini zaten siler.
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
  String? _registered; // "<userId>|<token>": ayni kaydi tekrar gonderme
  String? _userId;
  StreamSubscription<String>? _refreshSub;

  final _opened = StreamController<Map<String, String>>.broadcast();
  final _foreground = StreamController<Map<String, String>>.broadcast();

  /// Kullanicinin dokundugu bildirimin data alanlari.
  Stream<Map<String, String>> get opened => _opened.stream;

  /// Onplanda gelen bildirimin data alanlari (rozet yenileme icin).
  Stream<Map<String, String>> get foreground => _foreground.stream;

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

  /// Oturum acildiginda: izin iste, token al, API'ye kaydet.
  Future<void> onLoggedIn(String userId) async {
    if (!_ready) return;
    _userId = userId;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // Web: VAPID bossa SDK varsayilan FCM anahtarini kullanir.
      const vapid = FirebaseConfig.vapidKey;
      // firebase_messaging 17 getToken/onTokenRefresh'i kullanimdan kaldirdi;
      // onerilen register()/onRegistered FCM token'i degil Firebase Installation
      // ID (FID) verir. API (POST /push/send) FCM v1'e `token` ile gonderdigi icin
      // kayit token'i kullanilmaya devam eder. FID'e gecis API ile birlikte yapilir.
      // ignore: deprecated_member_use
      final token = await messaging.getToken(
          vapidKey: kIsWeb && vapid.isNotEmpty ? vapid : null);
      if (token != null) await _register(token);
      // ignore: deprecated_member_use
      _refreshSub ??= messaging.onTokenRefresh.listen(_register);
    } catch (e) {
      debugPrint('[push] token alinamadi: $e');
    }
  }

  /// Oturum kapandiginda: sonraki giriste token yeniden kaydedilsin.
  void onLoggedOut() {
    _userId = null;
    _registered = null;
  }

  Future<void> _register(String token) async {
    final uid = _userId;
    if (uid == null) return;
    final key = '$uid|$token';
    if (_registered == key) return;
    try {
      await _client.dio
          .post('/push/tokens', data: pushTokenBody(token, pushPlatform()));
      _registered = key;
    } catch (e) {
      debugPrint('[push] token kaydedilemedi: $e');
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
          : SnackBarAction(label: 'Aç', onPressed: () => _opened.add(data)),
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

/// POST /push/tokens govdesi.
Map<String, String> pushTokenBody(String token, String platform) =>
    {'token': token, 'platform': platform};
