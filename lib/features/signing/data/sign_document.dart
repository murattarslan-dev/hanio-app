import 'dart:typed_data';

import '../../../core/widgets/signature_pad.dart' show signatureBytes;
import '../../../l10n/l10n.dart';
import '../../documents/documents_module.dart';
import '../logic/signing_status.dart';

// Belgedeki durum etiketleri (belge dili = uygulama dili, `l10nCurrent`).
// Dondurulmus belge hep imza oncesi teklif oldugundan "Taslak" yerine
// "Teklif" yazilir.
Map<String, String> get _orderLabels => {
      'draft': l10nCurrent.signingDocStatusOffer,
      'confirmed': l10nCurrent.ordersStatusConfirmed,
      'delivered': l10nCurrent.signingDocStatusDelivered,
      'cancelled': l10nCurrent.ordersStatusCancelled,
    };
Map<String, String> get _paymentLabels => {
      'unpaid': l10nCurrent.ordersPaymentUnpaid,
      'partial': l10nCurrent.signingDocPaymentPartial,
      'paid': l10nCurrent.ordersPaymentPaid,
    };
Map<String, String> get _deliveryLabels => {
      'pending': l10nCurrent.ordersDeliveryPending,
      'partial': l10nCurrent.signingDocDeliveryPartial,
      'delivered': l10nCurrent.signingDocStatusDelivered,
    };
Map<String, String> get _installmentLabels => {
      'pending': l10nCurrent.ordersInstPending,
      'partial': l10nCurrent.ordersInstPartial,
      'paid': l10nCurrent.ordersInstPaid,
      'overdue': l10nCurrent.ordersInstOverdue,
    };

/// Imza talebindeki DONDURULMUS belge (teklif + doldurulmus sozlesme). Hem
/// firma uygulamasi hem musteri imza sayfasi PDF'i bundan uretir; boylece
/// musterinin gordugu/imzaladigi icerik sonradan degismez.
///
/// Opsiyonlu teklifte belge `options[]` tasir (her biri kendi siparis
/// gorunumu ve sozlesmesiyle). Gosterilen opsiyon: imzalandiysa talepteki
/// `selected_option_id`, degilse [optionId] (musterinin sayfadaki secimi).
class SignDocument {
  SignDocument(this.request, {String? optionId})
      : _doc = _map(request['document']),
        _pick = optionId;

  final Map<String, dynamic> request;
  final Map<String, dynamic> _doc;
  final String? _pick;

  /// Belgedeki opsiyonlar (birden fazla opsiyon gonderildiyse; yoksa bos).
  List<Map<String, dynamic>> get options => [
        if (_doc['options'] is List)
          for (final o in _doc['options'] as List)
            if (o is Map) Map<String, dynamic>.from(o),
      ];

  /// Gosterilen opsiyonun kimligi (imzali talepte secilen, yoksa secim).
  String get optionId {
    final signed = _s(request['selected_option_id']);
    return signed.isNotEmpty ? signed : (_pick ?? '');
  }

  /// Gosterilen opsiyon (opsiyonsuz belgede ya da secim yokken null).
  Map<String, dynamic>? get option {
    final id = optionId;
    if (id.isEmpty) return null;
    for (final o in options) {
      if (_s(o['id']) == id) return o;
    }
    return null;
  }

  static Map<String, dynamic> _map(Object? v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  static String _s(Object? v) => (v ?? '').toString();

  Map<String, dynamic> get order =>
      _map(option == null ? _doc['order'] : option!['order']);
  Map<String, dynamic> get company => _map(_doc['company']);
  Map<String, dynamic> get customer => _map(_doc['customer']);
  Map<String, dynamic> get contact => _map(_doc['contact']);
  Map<String, dynamic> get sender => _map(_doc['sender']);
  String get preparedBy => _s(_doc['prepared_by']);

  DocumentContract? get contract {
    final c = _map(option == null ? _doc['contract'] : option!['contract']);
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
        role: l10nCurrent.signingDocSignerCompany(companyName),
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
        role: l10nCurrent.signingDocSignerCustomer(_s(customer['name'])),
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
