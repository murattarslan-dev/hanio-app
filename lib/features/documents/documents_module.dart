import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/template_editor_page.dart';

// Diger moduller (or. siparisler) belge uretmek icin bu yuzeyi kullanir;
// modulun ic dosyalarini DOGRUDAN import etmezler.
export 'data/order_lines.dart' show OrderLineBlock, orderLineBlocks;
export 'data/pdf_template.dart' show PdfTemplate, DocKind;
export 'data/template_repository.dart' show TemplateRepository;
export 'presentation/pdf_renderer.dart' show DocumentPdfData, renderDocumentPdf;

/// Belgeler modulunun disa actigi TEK yuzey.
/// Sirketin teklif/ozet PDF duzenini (companies.document_layout) yonetir.
/// Disaridan navigasyon [DocumentNav] extension metoduyla yapilir.
class DocumentRoutes {
  DocumentRoutes._();
  static const template = '/home/document-template';
}

/// /home altina eklenecek belge rota agaci.
List<RouteBase> documentRoutes() => [
      GoRoute(
        path: 'document-template',
        pageBuilder: (_, s) =>
            fadePage(s, const TemplateEditorPage(), key: 'document-template'),
      ),
    ];

extension DocumentNav on BuildContext {
  void goDocumentTemplate() => go(DocumentRoutes.template);
}
