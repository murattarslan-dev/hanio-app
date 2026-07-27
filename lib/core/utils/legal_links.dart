import 'package:url_launcher/url_launcher.dart';

/// Yasal sayfalar artik uygulama icinde degil; statik HTML olarak yayinlanir
/// (SEO + tek kaynak). Web'de yeni sekmede, mobilde tarayicida acilir.
const kPrivacyUrl = 'https://www.hanio.app/gizlilik/';
const kTermsUrl = 'https://www.hanio.app/sozlesme/';

Future<void> openLegal(String url) async {
  final uri = Uri.parse(url);
  await launchUrl(uri, webOnlyWindowName: '_blank');
}
