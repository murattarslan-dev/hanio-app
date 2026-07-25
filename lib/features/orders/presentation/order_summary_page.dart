import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/network/api_error.dart';
import '../../../core/utils/format.dart';
import '../data/order_repository.dart';
import 'orders_list_page.dart' show orderStatusLabels, paymentLabels, deliveryLabels;

const _brand = PdfColor.fromInt(0xFF0F766E);
const _muted = PdfColor.fromInt(0xFF6B7280);
const _line = PdfColor.fromInt(0xFFE5E7EB);

const _instLabels = {'pending': 'Bekliyor', 'partial': 'Kısmi', 'paid': 'Ödendi', 'overdue': 'Gecikmiş'};

/// Siparis satis/alis ozetini uygulama icinde PDF olarak gosterir;
/// ust bardaki butonlarla yazdir / PDF kaydet / paylas yapilabilir.
/// Firma ve partner kimligini kendi ceker.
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
  bool _loading = true;
  String? _error;

  Map<String, dynamic> get order => widget.order;
  bool get _purchase => (order['direction'] ?? '') == 'purchase';
  bool get _isDraft => (order['status'] ?? '') == 'draft';
  String get _docTitle => _isDraft ? 'Teklif' : (_purchase ? 'Alış Özeti' : 'Satış Özeti');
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
      final company = await _repo.company();
      Map<String, dynamic> customer = const {};
      final cid = (order['customer_id'] ?? '').toString();
      if (cid.isNotEmpty) {
        try {
          customer = await _repo.customerDetail(cid);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _company = company;
        _customer = customer;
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

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(child: Text(_error!));
    } else {
      body = PdfPreview(
        build: (format) => _buildPdf(format),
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
        title: Text(_docTitle),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).maybePop()),
      ),
      body: body,
    );
  }

  Future<Uint8List> _buildPdf(PdfPageFormat format) async {
    final company = _company;
    final customer = _customer;
    final regular = await PdfGoogleFonts.notoSansRegular();
    final bold = await PdfGoogleFonts.notoSansBold();
    final doc = pw.Document();

    // Firma logosu (varsa) — cevrimici yuklenir, hata olursa atlanir.
    pw.ImageProvider? logo;
    final logoUrl = (company['logo_url'] ?? '').toString();
    if (logoUrl.isNotEmpty) {
      try {
        logo = await networkImage(logoUrl);
      } catch (_) {}
    }

    final cur = (order['currency'] ?? '').toString();
    final fx = (order['fx_rate_to_try'] is num) ? (order['fx_rate_to_try'] as num).toDouble() : 1.0;
    final items = (order['items'] as List?) ?? const [];
    final insts = (order['installments'] as List?) ?? const [];
    final grand = (order['grand_total'] is num) ? (order['grand_total'] as num).toDouble() : 0.0;
    final title = _isDraft ? 'TEKLİF' : (_purchase ? 'ALIŞ ÖZETİ' : 'SATIŞ ÖZETİ');
    final partnerLabel = _purchase ? 'Tedarikçi' : 'Müşteri';

    pw.Widget kv(String label, String value) => value.trim().isEmpty
        ? pw.SizedBox()
        : pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2),
            child: pw.Text('$label $value', style: pw.TextStyle(fontSize: 9, color: _muted)),
          );

    String s(dynamic v) => (v ?? '').toString();

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        theme: pw.ThemeData.withFont(base: regular, bold: bold),
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => [
          // Ust: firma logosu + kimligi + belge basligi
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              if (logo != null) ...[
                pw.Container(
                  width: 58,
                  height: 58,
                  child: pw.Image(logo!, fit: pw.BoxFit.contain),
                ),
                pw.SizedBox(width: 12),
              ],
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text(s(company['name']), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _brand)),
                  if (s(company['legal_name']).isNotEmpty) pw.Text(s(company['legal_name']), style: pw.TextStyle(fontSize: 10, color: _muted)),
                  pw.SizedBox(height: 3),
                  kv('VD:', '${s(company['tax_office'])} ${s(company['tax_number'])}'.trim()),
                  kv('', s(company['address'])),
                  kv('Tel:', s(company['phone'])),
                  kv('', s(company['email'])),
                ]),
              ),
              pw.SizedBox(width: 12),
              pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                pw.Text(title, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                if (s(order['code']).isNotEmpty) pw.Text('No: ${s(order['code'])}', style: pw.TextStyle(fontSize: 9, color: _muted)),
                pw.Text('Tarih: ${s(order['order_date']).split('T').first}', style: pw.TextStyle(fontSize: 9, color: _muted)),
              ]),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Container(height: 2, color: _brand),
          pw.SizedBox(height: 14),

          // Taraflar
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Expanded(child: _box(partnerLabel, [
              pw.Text(s(customer['name']), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 2),
              kv('VD:', '${s(customer['tax_office'])} ${s(customer['tax_number'])}'.trim()),
              kv('', s(customer['address'])),
              kv('Tel:', s(customer['phone'])),
            ])),
            pw.SizedBox(width: 12),
            pw.Expanded(child: _box('Durum', [
              _statusRow('Sipariş', orderStatusLabels[s(order['status'])] ?? s(order['status'])),
              _statusRow('Ödeme', paymentLabels[s(order['payment_status'])] ?? s(order['payment_status'])),
              _statusRow('Teslimat', deliveryLabels[s(order['delivery_status'])] ?? s(order['delivery_status'])),
            ])),
          ]),
          pw.SizedBox(height: 16),

          // Urunler tablosu
          pw.Table(
            border: pw.TableBorder(bottom: pw.BorderSide(color: _line)),
            columnWidths: {
              0: const pw.FlexColumnWidth(3.6),
              1: const pw.FlexColumnWidth(1.3),
              2: const pw.FlexColumnWidth(1.8),
              3: const pw.FlexColumnWidth(1.5),
              4: const pw.FlexColumnWidth(1.1),
              5: const pw.FlexColumnWidth(2),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _brand, width: 1.5))),
                children: [
                  _th('ÜRÜN'), _th('MİKTAR', right: true), _th('BİRİM FİYAT', right: true), _th('İSKONTO', right: true), _th('KDV', right: true), _th('TUTAR', right: true),
                ],
              ),
              for (final it in items)
                pw.TableRow(
                  decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _line, width: .5))),
                  children: [
                    _td(s(it['name_snapshot']).isEmpty ? 'Ürün' : s(it['name_snapshot'])),
                    _td(qty(it['quantity']), right: true),
                    _td(money(it['unit_price'], currency: cur), right: true),
                    _td((it['discount'] ?? 0) == 0 ? '—' : money(it['discount'], currency: cur), right: true),
                    _td('%${qty(it['tax_rate'])}', right: true),
                    _td(money(it['line_total'], currency: cur), right: true),
                  ],
                ),
            ],
          ),
          pw.SizedBox(height: 12),

          // Toplamlar
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.end, children: [
            pw.SizedBox(
              width: 240,
              child: pw.Column(children: [
                _totRow('Ara toplam', money(order['subtotal'], currency: cur)),
                _totRow('KDV', money(order['tax_total'], currency: cur)),
                pw.Divider(color: _brand, thickness: 1.2),
                _totRow('Genel Toplam', money(order['grand_total'], currency: cur), bold: true),
                if (cur != 'TRY' && fx > 0) _totRow('TRY karşılığı (kur ${qty(fx)})', money(grand * fx, currency: 'TRY')),
                _totRow('Ödenen', money(order['paid_amount'], currency: cur)),
                _totRow('Kalan', money(order['remaining_amount'], currency: cur)),
              ]),
            ),
          ]),

          // Odeme takvimi
          if (insts.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text('Ödeme Takvimi', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.Table(
              border: pw.TableBorder(bottom: pw.BorderSide(color: _line)),
              columnWidths: {
                0: const pw.FlexColumnWidth(0.8),
                1: const pw.FlexColumnWidth(2),
                2: const pw.FlexColumnWidth(2),
                3: const pw.FlexColumnWidth(2),
                4: const pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _brand, width: 1.5))),
                  children: [_th('#'), _th('VADE'), _th('TUTAR', right: true), _th('ÖDENEN', right: true), _th('DURUM', right: true)],
                ),
                for (final t in insts)
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _line, width: .5))),
                    children: [
                      _td(s(t['seq'])),
                      _td(s(t['due_date']).split('T').first),
                      _td(money(t['amount'], currency: cur), right: true),
                      _td(money(t['paid_amount'], currency: cur), right: true),
                      _td(_instLabels[s(t['status'])] ?? s(t['status']), right: true),
                    ],
                  ),
              ],
            ),
          ],

          if (s(order['notes']).isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('Not: ${s(order['notes'])}', style: pw.TextStyle(fontSize: 9, color: _muted)),
          ],
        ],
        footer: (ctx) => pw.Column(children: [
          pw.Divider(color: _line),
          pw.Text('Bu belge ${s(company['name'])} tarafından oluşturulmuştur.',
              style: pw.TextStyle(fontSize: 8, color: _muted)),
        ]),
      ),
    );

    return doc.save();
  }

  pw.Widget _box(String title, List<pw.Widget> children) => pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFF9FAFB),
          border: pw.Border.all(color: _line),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(title.toUpperCase(), style: pw.TextStyle(fontSize: 8, color: _muted, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          ...children,
        ]),
      );

  pw.Widget _statusRow(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2),
        child: pw.Row(children: [
          pw.Text('$label: ', style: pw.TextStyle(fontSize: 9, color: _muted)),
          pw.Text(value, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
        ]),
      );

  pw.Widget _th(String t, {bool right = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 3),
        child: pw.Text(t, textAlign: right ? pw.TextAlign.right : pw.TextAlign.left, style: pw.TextStyle(fontSize: 8, color: _muted, fontWeight: pw.FontWeight.bold)),
      );

  pw.Widget _td(String t, {bool right = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 3),
        child: pw.Text(t, textAlign: right ? pw.TextAlign.right : pw.TextAlign.left, style: const pw.TextStyle(fontSize: 9.5)),
      );

  pw.Widget _totRow(String label, String value, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(label, style: pw.TextStyle(fontSize: bold ? 11 : 9.5, color: bold ? PdfColors.black : _muted, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          pw.Text(value, style: pw.TextStyle(fontSize: bold ? 12 : 9.5, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        ]),
      );
}
