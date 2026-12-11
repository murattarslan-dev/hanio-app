import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/route_transitions.dart';
import 'presentation/contract_editor_page.dart';
import 'presentation/contracts_page.dart';
import 'presentation/template_editor_page.dart';

// Diger moduller (or. siparisler) belge uretmek icin bu yuzeyi kullanir;
// modulun ic dosyalarini DOGRUDAN import etmezler.
export 'data/order_lines.dart'
    show
        OrderLineBlock,
        orderLineBlocks,
        lineAmount,
        orderGeneralDiscount,
        orderSubtotals,
        GeneralDiffKind,
        generalDiffKind;
export 'data/pdf_template.dart' show PdfTemplate, DocKind;
export 'data/template_repository.dart' show TemplateRepository;
export 'data/contract_repository.dart' show ContractRepository;
export 'presentation/contract_picker_sheet.dart' show showContractPicker;
export 'presentation/pdf_renderer.dart'
    show DocumentPdfData, DocumentContract, DocumentSigner, renderDocumentPdf;

/// Belgeler modulunun disa actigi TEK yuzey.
/// Sirketin teklif/ozet PDF duzenini (companies.document_layout) ve tekliflere
/// eklenen sozlesme sablonlarini (/contract-templates) yonetir.
/// Disaridan navigasyon [DocumentNav] extension metoduyla yapilir.
class DocumentRoutes {
  DocumentRoutes._();
  static const template = '/home/document-template';
  static const contracts = '/home/contracts';
  static const newContract = '/home/contracts/new';
  static String contract(String id) => '/home/contracts/$id';
}

/// /home altina eklenecek belge rota agaci.
List<RouteBase> documentRoutes() => [
      GoRoute(
        path: 'document-template',
        pageBuilder: (_, s) =>
            fadePage(s, const TemplateEditorPage(), key: 'document-template'),
      ),
      // Sozlesme sablonlari: liste -> yeni / duzenle.
      GoRoute(
        path: 'contracts',
        pageBuilder: (_, s) =>
            fadePage(s, const ContractsPage(), key: 'contracts'),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (_, s) =>
                fadePage(s, const ContractEditorPage(), key: 'contract-new'),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (_, s) => fadePage(
                s, ContractEditorPage(id: s.pathParameters['id']!),
                key: 'contract-${s.pathParameters['id']}'),
          ),
        ],
      ),
    ];

extension DocumentNav on BuildContext {
  void goDocumentTemplate() => go(DocumentRoutes.template);
  void goContracts() => go(DocumentRoutes.contracts);
  Future<bool?> pushNewContract() => push<bool>(DocumentRoutes.newContract);
  Future<bool?> pushContract(String id) =>
      push<bool>(DocumentRoutes.contract(id));
}
