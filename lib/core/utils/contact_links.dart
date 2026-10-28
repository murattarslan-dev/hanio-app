import 'package:url_launcher/url_launcher.dart';

/// Kisiye mesaj acan baglantilar: WhatsApp sohbeti (wa.me) ve cihazdaki
/// e-posta uygulamasi (mailto:). Sunucuya bir sey gitmez; alici ve metin
/// dolu olarak ilgili uygulama acilir, gonderimi kullanici tamamlar.

/// WhatsApp (wa.me) icin numara: yalniz rakam, ulke kodlu. TR yerel
/// formatlari (05xx..., 5xx...) 90 ile tamamlanir.
String whatsappNumber(String raw) {
  var d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('00')) d = d.substring(2);
  if (d.length == 11 && d.startsWith('0')) d = '90${d.substring(1)}';
  if (d.length == 10 && d.startsWith('5')) d = '90$d';
  return d;
}

final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// wa.me sohbet adresi. [phone] ham numara olabilir ([whatsappNumber] uygulanir).
Uri whatsappUri(String phone, String text) => Uri.parse(
    'https://wa.me/${whatsappNumber(phone)}?text=${Uri.encodeComponent(text)}');

/// mailto: adresi. Sorguda '+' yerine %20 (bazi istemciler '+' yi bosluk saymaz).
Uri mailtoUri(String to, {String subject = '', String body = ''}) => Uri(
      scheme: 'mailto',
      path: to,
      query: {'subject': subject, 'body': body}
          .entries
          .where((e) => e.value.isNotEmpty)
          .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
          .join('&'),
    );

/// Kisinin WhatsApp sohbetini mesajla acar. Acilamazsa false.
Future<bool> openWhatsAppChat(String phone, String text) =>
    launchUrl(whatsappUri(phone, text),
        mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');

/// Cihazdaki e-posta uygulamasini alici/konu/mesaj dolu acar. Acilamazsa false.
Future<bool> openMailto(String to, {String subject = '', String body = ''}) =>
    launchUrl(mailtoUri(to, subject: subject, body: body));
