import 'dart:typed_data';

import '../../../core/widgets/signature_pad.dart' show signatureBytes;
import '../../documents/documents_module.dart';
import '../logic/signing_status.dart';

// Belgedeki durum etiketleri. Dondurulmus belge hep imza oncesi teklif
// oldugundan "Taslak" yerine "Teklif" yazilir.
const _orderLabels = {
  'draft': 'Teklif',
  'confirmed': 'Onaylandı',
  'delivered': 'Teslim edildi',
  'cancelled': 'İptal'
};
const _paymentLabels = {
  'unpaid': 'Ödenmedi',
  'partial': 'Kısmi ödeme',
  'paid': 'Ödendi'
};
const _deliveryLabels = {
  'pending': 'Bekliyor',
  'partial': 'Kısmi teslimat',
  'delivered': 'Teslim edildi'
};
const _installmentLabels = {
  'pending': 'Bekliyor',
  'partial': 'Kısmi',
  'paid': 'Ödendi',
  'overdue': 'Gecikmiş'
};

/// Imza talebindeki DONDURULMUS belge (teklif + doldurulmus sozlesme). Hem
/// firma uygulamasi hem musteri imza sayfasi PDF'i bundan uretir; boylece
/// musterinin gordugu/imzaladigi icerik sonradan degismez.
class SignDocument {
  SignDocument(this.request) : _doc = _map(request['document']);

  final Map<String, dynamic> request;
  final Map<String, dynamic> _doc;

  static Map<String, dynamic> _map(Object? v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  static String _s(Object? v) => (v ?? '').toString();

  Map<String, dynamic> get order => _map(_doc['order']);
  Map<String, dynamic> get company => _map(_doc['company']);
  Map<String, dynamic> get customer => _map(_doc['customer']);
  Map<String, dynamic> get contact => _map(_doc['contact']);
  Map<String, dynamic> get sender => _map(_doc['sender']);
  String get preparedBy => _s(_doc['prepared_by']);

  DocumentContract? get contract {
    final c = _map(_doc['contract']);
    final body = _s(c['body']);
    return body.trim().isEmpty
        ? null
        : DocumentContract(name: _s(c['name']), body: body);
  }

  String get companyName => _s(company['name']);
  bool get isWet => request['method'] == 'pdf';
  bool get isSigned => request['status'] == 'signed';

  String get fileName {
    final code = _s(order['code']);
    final base = isSigned ? 'imzali-teklif' : 'teklif';
    return code.isEmpty ? '$base.pdf' : '$base-$code.pdf';
  }

  /// Imza kutulari. Islak imza belgesinde gorsel yok (elle imzalanacak).
  List<DocumentSigner> get signers {
    final companySig =
        isWet ? null : signatureBytes(request['sender_signature']);
    final customerSig =
        isWet ? null : signatureBytes(request['signer_signature']);
    final contactName = _s(contact['name']);
    return [
      DocumentSigner(
        role: 'Firma adına · $companyName',
        name: _s(request['sender_name']).isEmpty
            ? _s(sender['name'])
            : _s(request['sender_name']),
        title: _s(request['sender_title']).isEmpty
            ? _s(sender['title'])
            : _s(request['sender_title']),
        image: companySig,
        date: isWet ? '' : trDateTime(request['sent_at']),
      ),
      DocumentSigner(
        role: 'Müşteri · ${_s(customer['name'])}',
        name: isSigned && !isWet ? _s(request['signer_name']) : contactName,
        title: isSigned && !isWet
            ? _s(request['signer_title'])
            : _s(contact['title']),
        image: customerSig,
        date: isSigned && !isWet ? trDateTime(request['signed_at']) : '',
      ),
    ];
  }

  Future<Uint8List> pdf() => renderDocumentPdf(
        tpl: TemplateRepository.templateOf(company),
        data: DocumentPdfData(
          kind: DocKind.draft,
          company: company,
          partner: customer,
          order: order,
          preparedBy: preparedBy,
          partnerContact: _s(contact['name']),
          orderStatusLabels: _orderLabels,
          paymentStatusLabels: _paymentLabels,
          deliveryStatusLabels: _deliveryLabels,
          installmentStatusLabels: _installmentLabels,
          contract: contract,
          signers: signers,
          audit: isSigned && !isWet
              ? signatureAuditRows(request, contractName: contract?.name ?? '')
              : const [],
        ),
      );
}
