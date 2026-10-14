// FCM web arka plan bildirimleri. Sekme kapali/arka plandayken gelen
// bildirimleri tarayici bu service worker ile gosterir. firebase_messaging
// getToken() cagrisinda bu dosyayi kendisi kaydeder.
//
// Degerler lib/core/push/firebase_config.dart ile AYNI olmali (Firebase
// Console -> Proje ayarlari -> Web uygulamasi -> firebaseConfig). Bos ise
// push kapali. JS SDK surumu firebase_core_web'in destekledigi surumle ayni.
const firebaseConfig = {
  apiKey: '',
  appId: '',
  messagingSenderId: '',
  projectId: '',
};

if (firebaseConfig.apiKey && firebaseConfig.projectId) {
  importScripts('https://www.gstatic.com/firebasejs/12.19.0/firebase-app-compat.js');
  importScripts('https://www.gstatic.com/firebasejs/12.19.0/firebase-messaging-compat.js');
  firebase.initializeApp(firebaseConfig);
  // notification iceren mesajlari SDK otomatik gosterir; tiklayinca
  // webpush.fcm_options.link adresine gider.
  firebase.messaging();
}
