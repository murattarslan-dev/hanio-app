import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/network/file_links.dart';
import '../../../l10n/l10n.dart';
import '../logic/signing_status.dart';
import 'sign_document.dart';

/// Imzali talepten acilabilen tek bir belge (PDF): onizleme, e-posta /
/// WhatsApp ile gonderme ve indirme ayni icerigi kullanir. Icerik ilk
/// istekte uretilir/indirilir ve saklanir; hata olursa sonraki istek yeniden
/// dener.
class SignedPdf {
  SignedPdf({
    required this.kind,
    required this.title,
    required this.phrase,
    required this.fileName,
    required Future<Uint8List> Function() load,
    this.subtitle = '',
    this.sourceUrl = '',
  }) : _load = load;

  final SignedDocKind kind;

  /// Ekrandaki ad ("Imzali Teklif ve Sozlesme").
  final String title;

  /// Mesaj metnindeki ad, kucuk harfle ("imzali teklif ve sozlesme").
  final String phrase;
  final String fileName;
  final String subtitle;

  /// Islak imzada yuklenen dosyanin kayittaki adresi (disarida acmak icin).
  final String sourceUrl;

  final Future<Uint8List> Function() _load;
  Future<Uint8List>? _bytes;

  Future<Uint8List> bytes() => _bytes ??= _load().catchError((Object e) {
        _bytes = null;
        throw e;
      });
}

/// Talebin belgeleri ([signedDocuments] sirasiyla). Opsiyonlu teklifte
/// [SignDocument] talepteki `selected_option_id`'yi (imzalanan opsiyon)
/// gosterir.
List<SignedPdf> signedPdfs(Map<String, dynamic> request,
    {Future<Uint8List> Function(String url)? download}) {
  final l = l10nCurrent;
  final doc = SignDocument(request);
  final withContract = doc.contract != null;
  final code = (doc.order['code'] ?? '').toString();
  String name(String base) => code.isEmpty ? '$base.pdf' : '$base-$code.pdf';
  final optionLabel = (doc.option?['label'] ?? '').toString().trim();
  final option = optionLabel.isEmpty ? '' : l.signingDocsOption(optionLabel);
  return [
    for (final kind in signedDocuments(request))
      switch (kind) {
        SignedDocKind.signedOffer => SignedPdf(
            kind: kind,
            title: withContract
                ? l.signingDocsSignedOfferContract
                : l.signingDocsSignedOffer,
            phrase: withContract
                ? l.signingDocsSignedOfferContractPhrase
                : l.signingDocsSignedOfferPhrase,
            fileName: doc.fileName,
            subtitle: option,
            load: doc.pdf,
          ),
        SignedDocKind.signedFile => SignedPdf(
            kind: kind,
            title: l.signingDocsSignedFile,
            phrase: l.signingDocsSignedFilePhrase,
            fileName: name('imzali-belge'),
            subtitle: (request['file_name'] ?? '').toString(),
            sourceUrl: '${request['file_url']}',
            load: () async => signedFilePdf(await (download ??
                FileLinks.instance.bytes)('${request['file_url']}')),
          ),
        SignedDocKind.sentOffer => SignedPdf(
            kind: kind,
            title: withContract
                ? l.signingDocsSentOfferContract
                : l.signingDocsSentOffer,
            phrase: l.signingDocsSentOfferPhrase,
            fileName: name('teklif'),
            subtitle: option,
            load: doc.pdf,
          ),
      },
  ];
}

/// Dosya PDF mi (`%PDF` imzasi)?
bool isPdfBytes(Uint8List b) =>
    b.length >= 4 &&
    b[0] == 0x25 &&
    b[1] == 0x50 &&
    b[2] == 0x44 &&
    b[3] == 0x46;

/// Islak imzali belge PDF ya da fotograf (kamera/galeri) olarak yuklenir.
/// Onizleme ve paylasim PDF bekler: fotograf tek sayfalik A4 PDF'e sarilir.
Future<Uint8List> signedFilePdf(Uint8List bytes) async {
  if (isPdfBytes(bytes)) return bytes;
  final image = pw.MemoryImage(bytes);
  final doc = pw.Document()
    ..addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
    ));
  return doc.save();
}
