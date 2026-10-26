import 'package:url_launcher/url_launcher.dart';

/// Sunucudan/kayittan gelen bir adresi disarida acmadan once dogrular:
/// yalniz http(s). `javascript:`, `intent:`, `file:` gibi semalar ve bozuk
/// degerler acilmaz (kayitlara yazilan URL'ler baska kullanicilardan gelir).
Uri? safeExternalUri(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null || !u.hasScheme || u.host.isEmpty) return null;
  if (u.scheme != 'https' && u.scheme != 'http') return null;
  return u;
}

/// Adres gecerliyse harici uygulamada acar; degilse false doner.
Future<bool> openExternalUrl(String url) async {
  final u = safeExternalUri(url);
  if (u == null) return false;
  return launchUrl(u, mode: LaunchMode.externalApplication);
}
