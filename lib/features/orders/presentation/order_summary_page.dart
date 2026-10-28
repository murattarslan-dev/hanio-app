import 'package:flutter/material.dart';
import 'package:printing/printing.dart' show PdfPreview;

import '../../../core/network/api_error.dart';
import '../data/order_repository.dart';
import '../logic/order_document.dart';
import 'widgets/share_document_sheet.dart';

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
  OrderDocument? _doc;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final doc = await OrderDocument.load(widget.order, _repo);
      if (mounted) setState(() => _doc = doc);
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = _doc;
    Widget body;
    if (_error != null) {
      body = Center(child: Text(_error!));
    } else if (doc == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = PdfPreview(
        build: (_) => doc.pdf(),
        pdfFileName: doc.fileName,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
        loadingWidget: const Center(child: CircularProgressIndicator()),
      );
    }
    final isDraft = (widget.order['status'] ?? '') == 'draft';
    final isPurchase = (widget.order['direction'] ?? '') == 'purchase';
    return Scaffold(
      appBar: AppBar(
        title: Text(doc?.kind.screenTitle ??
            (isDraft ? 'Teklif' : (isPurchase ? 'Alış Özeti' : 'Satış Özeti'))),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          if (doc != null)
            IconButton(
              tooltip: 'E-posta / WhatsApp ile gönder',
              icon: const Icon(Icons.send_outlined),
              onPressed: () => showShareDocumentSheet(context, document: doc),
            ),
        ],
      ),
      body: body,
    );
  }
}
