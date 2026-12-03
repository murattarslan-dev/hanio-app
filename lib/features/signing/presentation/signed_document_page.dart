import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart' show PdfPreview;

import '../../../core/network/file_links.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../l10n/l10n.dart';
import '../data/signed_documents.dart';

/// Imzali belgeyi (uzaktan imzali teklif, islak imzali yuklenen belge ya da
/// imzaya gonderilen teklif) uygulama icinde gosterir. Ustteki dugmelerle
/// yazdirilir / kaydedilir; [onShare] verilirse e-posta / WhatsApp ile
/// gonderilir. Kabugun ustune (root navigator) acilir, kendi geri oku vardir.
class SignedDocumentPage extends StatefulWidget {
  const SignedDocumentPage({super.key, required this.doc, this.onShare});

  final SignedPdf doc;
  final void Function(SignedPdf doc)? onShare;

  @override
  State<SignedDocumentPage> createState() => _SignedDocumentPageState();
}

class _SignedDocumentPageState extends State<SignedDocumentPage> {
  int _attempt = 0; // hata sonrasi onizlemeyi yeniden kurmak icin

  Future<void> _openOriginal() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await openFileUrl(widget.doc.sourceUrl);
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text(l.signingDocsOpenFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final doc = widget.doc;
    return Scaffold(
      appBar: AppBar(
        title: Text(doc.title),
        leading: IconButton(
          tooltip: l.signingDocsBack,
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          if (doc.sourceUrl.isNotEmpty)
            IconButton(
              tooltip: l.signingDocsOpenOriginal,
              icon: const Icon(Icons.open_in_new),
              onPressed: _openOriginal,
            ),
          if (widget.onShare != null)
            IconButton(
              tooltip: l.signingDocsSendTooltip,
              icon: const Icon(Icons.send_outlined),
              onPressed: () => widget.onShare!(doc),
            ),
        ],
      ),
      body: PdfPreview(
        key: ValueKey(_attempt),
        build: (_) => doc.bytes(),
        pdfFileName: doc.fileName,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
        loadingWidget: const Center(child: CircularProgressIndicator()),
        onError: (_, e) => Padding(
            padding: const EdgeInsets.all(24),
            child: HanioError(
                message: l.signingDocsPdfError,
                onRetry: () => setState(() => _attempt++))),
      ),
    );
  }
}
