import 'dart:js_interop';

import 'package:web/web.dart' as web;

const _key = 'hanio_force_update_reload';
const _window = Duration(minutes: 5);

/// Son [_window] icinde guncelleme icin yeniden yukleme yapildi mi? Yeni build
/// de API minimumunun altindaysa sonsuz yeniden yukleme dongusunu engeller.
bool recentlyReloaded() {
  try {
    final v = web.window.sessionStorage.getItem(_key);
    final at = int.tryParse(v ?? '');
    if (at == null) return false;
    return DateTime.now().millisecondsSinceEpoch - at < _window.inMilliseconds;
  } catch (_) {
    return false;
  }
}

/// Service worker kayitlarini ve Cache Storage'i temizleyip sayfayi yeniden
/// yukler; tarayici yeni main.dart.js'i ceker.
Future<void> clearCachesAndReload() async {
  try {
    web.window.sessionStorage
        .setItem(_key, '${DateTime.now().millisecondsSinceEpoch}');
  } catch (_) {
    // Bilincli: tarayici depolamasi kapali olabilir; yenileme yine yapilir.
  }
  try {
    final regs =
        await web.window.navigator.serviceWorker.getRegistrations().toDart;
    for (final r in regs.toDart) {
      await r.unregister().toDart;
    }
  } catch (_) {
    // Bilincli: tarayici depolamasi kapali olabilir; yenileme yine yapilir.
  }
  try {
    final caches = web.window.caches;
    final keys = await caches.keys().toDart;
    for (final k in keys.toDart) {
      await caches.delete(k.toDart).toDart;
    }
  } catch (_) {
    // Bilincli: tarayici depolamasi kapali olabilir; yenileme yine yapilir.
  }
  web.window.location.reload();
}
