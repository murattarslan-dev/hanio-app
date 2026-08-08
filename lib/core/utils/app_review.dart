import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:in_app_review/in_app_review.dart';
import 'package:url_launcher/url_launcher.dart';

/// Uygulamayi puanlama akisi.
///
/// Once NATIVE akis denenir: Android'de Play In-App Review API, uygulamadan
/// cikmadan yerinde bir puanlama sayfasi acar. Kullanilamiyorsa (web, Play
/// Services yok, kota dolu) magaza sayfasina dusulur.
const kAndroidPackage = 'com.murattarslan.hanio';
const kPlayStoreUrl =
    'https://play.google.com/store/apps/details?id=$kAndroidPackage';

Future<void> rateApp() async {
  if (!kIsWeb) {
    final review = InAppReview.instance;
    if (await review.isAvailable()) {
      // Native akis: Play'in kendi puanlama sayfasi uygulama icinde acilir.
      await review.requestReview();
      return;
    }
  }
  // Yedek: magaza listesi (web'de yeni sekme, mobilde Play uygulamasi).
  await launchUrl(Uri.parse(kPlayStoreUrl),
      mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
}
