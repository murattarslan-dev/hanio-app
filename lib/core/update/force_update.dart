import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'web_reload.dart';

/// Zorunlu guncelleme durumu. API eski surume 426 `upgrade_required` doner
/// (header'daki X-App-Version'a bakar); DioClient bunu [trigger]'a iletir,
/// `ForceUpdateGate` uygulamanin ustune engelleyici ekrani acar.
class ForceUpdate {
  ForceUpdate._();

  /// null degilse guncelleme gerekli; deger API'nin bildirdigi minimum surum
  /// (bilinmiyorsa bos string).
  static final ValueNotifier<String?> required = ValueNotifier<String?>(null);

  static void trigger(String minVersion) {
    if (required.value != null) return;
    required.value = minVersion;
    // Web: once sessizce onbellegi temizleyip yeniden yuklemeyi dene. Yakin
    // zamanda denendiyse (yeni build de eskiyse) dongu olmasin, ekranda kal.
    if (kIsWeb && !recentlyReloaded()) {
      clearCachesAndReload();
    }
  }

  /// Kullanicinin "Guncelle" / "Yeniden dene" aksiyonu.
  static Future<void> update() async {
    if (kIsWeb) {
      await clearCachesAndReload();
      return;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Play'den yuklendiyse Play'in kendi tam ekran guncelleme akisi.
      try {
        final info = await InAppUpdate.checkForUpdate();
        if (info.updateAvailability == UpdateAvailability.updateAvailable &&
            info.immediateUpdateAllowed) {
          await InAppUpdate.performImmediateUpdate();
          return;
        }
      } catch (_) {
        // Play disi kurulum / Play Services yok: magazaya yonlendir.
      }
      await _openPlayStore();
    }
  }

  static Future<void> _openPlayStore() async {
    var id = 'com.murattarslan.hanio';
    try {
      id = (await PackageInfo.fromPlatform()).packageName;
    } catch (_) {
      // Bilincli: paket adi okunamazsa varsayilan kimlik kullanilir.
    }
    final market = Uri.parse('market://details?id=$id');
    try {
      if (await launchUrl(market, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Bilincli: Play Store acilamazsa asagida web magazasi denenir.
    }
    await launchUrl(
        Uri.parse('https://play.google.com/store/apps/details?id=$id'),
        mode: LaunchMode.externalApplication);
  }
}

/// Hata 426 `upgrade_required` ise API'nin bildirdigi minimum surumu doner
/// (yoksa bos string); degilse null.
String? upgradeRequiredMinVersion(DioException e) {
  final r = e.response;
  if (r == null || r.statusCode != 426) return null;
  final d = r.data;
  if (d is Map && d['error'] is Map) {
    final err = d['error'] as Map;
    if (err['code'] != null && err['code'] != 'upgrade_required') return null;
    return (err['min_version'] ?? '').toString();
  }
  return '';
}
