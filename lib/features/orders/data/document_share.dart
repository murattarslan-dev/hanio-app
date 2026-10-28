import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:printing/printing.dart' show Printing;
import 'package:url_launcher/url_launcher.dart';

/// Belgeyi (PDF) cihazdaki e-posta uygulamasi ya da WhatsApp ile paylasir.
/// Sunucuya bir sey gitmez: PDF cihazda uretilir ve intent ile eklenir.
///
///   - Android: yerel kopru (MainActivity, kanal "hanio/document_share").
///     E-posta: alici/konu/mesaj + PDF eki dolu, yalniz e-posta uygulamalari.
///     WhatsApp: secilen numaranin sohbeti PDF eki + mesajla acilir.
///   - Web: tarayici dosya ekleyemez; PDF indirilir, ardindan mailto: /
///     wa.me alici ve mesajla acilir (dosya elle eklenir).
class DocumentShare {
  const DocumentShare();

  static const _channel = MethodChannel('hanio/document_share');

  /// Uygulama acildiysa true (gonderimi kullanici o uygulamada tamamlar).
  Future<bool> email({
    required Uint8List pdf,
    required String fileName,
    required String to,
    String subject = '',
    String text = '',
  }) async {
    if (kIsWeb) {
      await Printing.sharePdf(bytes: pdf, filename: fileName);
      final uri = Uri(
        scheme: 'mailto',
        path: to,
        query: _query({'subject': subject, 'body': text}),
      );
      return launchUrl(uri);
    }
    return await _channel.invokeMethod<bool>('email', {
          'bytes': pdf,
          'fileName': fileName,
          'to': to,
          'subject': subject,
          'text': text,
        }) ??
        false;
  }

  /// [phone]: ulke kodlu, yalniz rakam (bkz. whatsappNumber).
  Future<bool> whatsapp({
    required Uint8List pdf,
    required String fileName,
    required String phone,
    String text = '',
  }) async {
    if (kIsWeb) {
      await Printing.sharePdf(bytes: pdf, filename: fileName);
      return launchUrl(
          Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(text)}'),
          webOnlyWindowName: '_blank');
    }
    return await _channel.invokeMethod<bool>('whatsapp', {
          'bytes': pdf,
          'fileName': fileName,
          'phone': phone,
          'text': text,
        }) ??
        false;
  }

  // mailto: sorgusu — '+' yerine %20 (bazi istemciler '+' yi bosluk saymaz).
  static String _query(Map<String, String> p) => p.entries
      .where((e) => e.value.isNotEmpty)
      .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
      .join('&');
}
