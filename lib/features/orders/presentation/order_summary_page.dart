import 'package:flutter/material.dart';
import 'package:printing/printing.dart' show PdfPreview;

import '../../../core/network/api_error.dart';
import '../../documents/documents_module.dart';
import '../data/order_repository.dart';
import 'orders_list_page.dart' show orderStatusLabels, paymentLabels, deliveryLabels;

const _instLabels = {
  'pending': 'Bekliyor',
  'partial': 'Kısmi',
  'paid': 'Ödendi',
  'overdue': 'Gecikmiş',
};

/// Siparis satis/alis ozetini uygulama icinde PDF olarak gosterir;
/// ust bardaki butonlarla yazdir / PDF kaydet / paylas yapilabilir.
///
/// Belgenin DUZENI sirketin kendi sablonundan gelir
/// (companies.document_layout); sablon yoksa gomulu varsayilan kullanilir.
/// Sablonu duzenleme ekrani: Ayarlar › Belgeler › PDF sablonu.
class OrderSummaryPage extends StatefulWidget {
  const OrderSummaryPage({super.key, required this.order});
  final Map<String, dynamic> order;

  @override
  State<OrderSummaryPage> createState() => _OrderSummaryPageState();
}

class _OrderSummaryPageState extends State<OrderSummaryPage> {
  final _repo = OrderRepository();
  Map<String, dynamic> _company = const {};
  Map<String, dynamic> _customer = const {};
  PdfTemplate _tpl = PdfTemplate.defaults();
  String _preparedBy = '';
  String _partnerContact = '';
  bool _loading = true;
  String? _error;

  Map<String, dynamic> get order => widget.order;
  bool get _purchase => (order['direction'] ?? '') == 'purchase';
  bool get _isDraft => (order['status'] ?? '') == 'draft';
  DocKind get _kind => DocKind.fromOrder(isDraft: _isDraft, isPurchase: _purchase);

  String get _fileName {
    final code = (order['code'] ?? '').toString();
    final base = _isDraft ? 'teklif' : (_purchase ? 'alis-ozeti' : 'satis-ozeti');
    return code.isEmpty ? '$base.pdf' : '$base-$code.pdf';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      // Sirket kaydi zorunlu (sablon + antet buradan gelir); digerleri
      // "olursa iyi" — biri patlarsa belge yine uretilir, alan bos kalir.
      final company = await _repo.company();
      final cid = (order['customer_id'] ?? '').toString();

      final results = await Future.wait([
        _safe(() => cid.isEmpty
            ? Future.value(<String, dynamic>{})
            : _repo.customerDetail(cid)),
        _safe(_resolvePreparedBy),
        _safe(() => _resolvePartnerContact(cid)),
      ]);

      if (!mounted) return;
      setState(() {
        _company = company;
        _customer = (results[0] as Map<String, dynamic>?) ?? const {};
        _preparedBy = (results[1] as String?) ?? '';
        _partnerContact = (results[2] as String?) ?? '';
        _tpl = TemplateRepository.templateOf(company);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = apiErrorMessage(e);
        _loading = false;
      });
    }
  }

  /// Yardimci alanlarin hatasi belgeyi engellemesin.
  Future<T?> _safe<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (_) {
      return null;
    }
  }

  /// "Duzenleyen": siparisi olusturan kullanicinin adi (orders.user_id).
  Future<String> _resolvePreparedBy() async {
    final uid = (order['user_id'] ?? '').toString();
    if (uid.isEmpty) return '';
    final users = await _repo.teamUsers();
    for (final u in users) {
      if ((u['id'] ?? '').toString() == uid) return (u['name'] ?? '').toString();
    }
    return '';
  }

  /// Musteri tarafindaki yetkili: siparise bagli kisi varsa o, yoksa
  /// partnerin birincil bagli kisisi (/contacts zaten is_primary DESC sirali).
  Future<String> _resolvePartnerContact(String customerId) async {
    if (customerId.isEmpty) return '';
    final list = await _repo.contacts(customerId);
    if (list.isEmpty) return '';
    final ocid = (order['contact_id'] ?? '').toString();
    if (ocid.isNotEmpty) {
      for (final c in list) {
        if ((c['id'] ?? '').toString() == ocid) return (c['name'] ?? '').toString();
      }
    }
    return (list.first['name'] ?? '').toString();
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(child: Text(_error!));
    } else {
      body = PdfPreview(
        build: (_) => renderDocumentPdf(
          tpl: _tpl,
          data: DocumentPdfData(
            kind: _kind,
            company: _company,
            partner: _customer,
            order: order,
            preparedBy: _preparedBy,
            partnerContact: _partnerContact,
            orderStatusLabels: orderStatusLabels,
            paymentStatusLabels: paymentLabels,
            deliveryStatusLabels: deliveryLabels,
            installmentStatusLabels: _instLabels,
          ),
        ),
        pdfFileName: _fileName,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
        loadingWidget: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(_kind.screenTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: body,
    );
  }
}
