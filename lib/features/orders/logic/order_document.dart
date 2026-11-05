import 'dart:typed_data';

import '../../../l10n/l10n.dart';
import '../../documents/documents_module.dart';
import '../data/order_repository.dart';

// PDF (musteri belgesi) etiketleri; belge dili uygulama diliyle ayni
// (`l10nCurrent`). Ekrandaki etiketler presentation/order_labels.dart.
Map<String, String> get _orderStatusLabels => {
      'draft': l10nCurrent.ordersStatusDraft,
      'confirmed': l10nCurrent.ordersStatusConfirmed,
      'delivered': l10nCurrent.ordersStatusDelivered,
      'cancelled': l10nCurrent.ordersStatusCancelled,
    };
Map<String, String> get _paymentLabels => {
      'unpaid': l10nCurrent.ordersPaymentUnpaid,
      'partial': l10nCurrent.ordersPaymentPartial,
      'paid': l10nCurrent.ordersPaymentPaid,
    };
Map<String, String> get _deliveryLabels => {
      'pending': l10nCurrent.ordersDeliveryPending,
      'partial': l10nCurrent.ordersDeliveryPartial,
      'delivered': l10nCurrent.ordersDeliveryDelivered,
    };
Map<String, String> get _instLabels => {
      'pending': l10nCurrent.ordersInstPending,
      'partial': l10nCurrent.ordersInstPartial,
      'paid': l10nCurrent.ordersInstPaid,
      'overdue': l10nCurrent.ordersInstOverdue,
    };

/// Siparisin belge (teklif / satis-alis ozeti) PDF'i icin gereken her sey:
/// sirket + sablon, partner, yetkili kisiler, duzenleyen. PDF onizleme ve
/// paylasim (e-posta / WhatsApp) ayni veriden ayni belgeyi uretir.
class OrderDocument {
  OrderDocument._({
    required this.order,
    required this.company,
    required this.customer,
    required this.contacts,
    required this.template,
    required this.preparedBy,
  });

  final Map<String, dynamic> order;
  final Map<String, dynamic> company;
  final Map<String, dynamic> customer;

  /// Partnerin yetkili kisileri (/contacts: is_primary once).
  final List<Map<String, dynamic>> contacts;
  final PdfTemplate template;
  final String preparedBy;

  bool get isPurchase => (order['direction'] ?? '') == 'purchase';
  bool get isDraft => (order['status'] ?? '') == 'draft';
  DocKind get kind =>
      DocKind.fromOrder(isDraft: isDraft, isPurchase: isPurchase);

  String get fileName {
    final code = (order['code'] ?? '').toString();
    final base =
        isDraft ? 'teklif' : (isPurchase ? 'alis-ozeti' : 'satis-ozeti');
    return code.isEmpty ? '$base.pdf' : '$base-$code.pdf';
  }

  /// Teklife eklenmis yetkili kisi (orders.contact_id); yoksa null.
  Map<String, dynamic>? get orderContact {
    final id = (order['contact_id'] ?? '').toString();
    if (id.isEmpty) return null;
    for (final c in contacts) {
      if ('${c['id']}' == id) return c;
    }
    return null;
  }

  /// Belgedeki "yetkili": siparise bagli kisi, yoksa partnerin birincil kisisi.
  String get partnerContactName {
    final c = orderContact ?? (contacts.isEmpty ? null : contacts.first);
    return (c?['name'] ?? '').toString();
  }

  /// Sirket kaydi zorunlu (sablon + antet buradan gelir); digerleri "olursa
  /// iyi" — biri patlarsa belge yine uretilir, alan bos kalir.
  static Future<OrderDocument> load(
      Map<String, dynamic> order, OrderRepository repo) async {
    final company = await repo.company();
    final cid = (order['customer_id'] ?? '').toString();
    final r = await Future.wait([
      _safe(() => cid.isEmpty
          ? Future.value(<String, dynamic>{})
          : repo.customerDetail(cid)),
      _safe(() => cid.isEmpty
          ? Future.value(<Map<String, dynamic>>[])
          : repo.contacts(cid)),
      _safe(() => _preparedBy(order, repo)),
    ]);
    return OrderDocument._(
      order: order,
      company: company,
      customer: (r[0] as Map<String, dynamic>?) ?? const {},
      contacts: (r[1] as List<Map<String, dynamic>>?) ?? const [],
      template: TemplateRepository.templateOf(company),
      preparedBy: (r[2] as String?) ?? '',
    );
  }

  Future<Uint8List> pdf() => renderDocumentPdf(
        tpl: template,
        data: DocumentPdfData(
          kind: kind,
          company: company,
          partner: customer,
          order: order,
          preparedBy: preparedBy,
          partnerContact: partnerContactName,
          orderStatusLabels: _orderStatusLabels,
          paymentStatusLabels: _paymentLabels,
          deliveryStatusLabels: _deliveryLabels,
          installmentStatusLabels: _instLabels,
        ),
      );

  static Future<T?> _safe<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (_) {
      // Istege bagli belge alani; hata belgeyi durdurmaz, alan bos kalir.
      return null;
    }
  }

  /// "Duzenleyen": siparisi olusturan kullanicinin adi (orders.user_id).
  static Future<String> _preparedBy(
      Map<String, dynamic> order, OrderRepository repo) async {
    final uid = (order['user_id'] ?? '').toString();
    if (uid.isEmpty) return '';
    for (final u in await repo.teamUsers()) {
      if ((u['id'] ?? '').toString() == uid) {
        return (u['name'] ?? '').toString();
      }
    }
    return '';
  }
}
