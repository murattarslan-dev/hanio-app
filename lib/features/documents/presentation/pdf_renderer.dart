import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart' show PdfGoogleFonts, networkImage;

import '../../../core/utils/format.dart';
import '../data/order_lines.dart';
import '../data/pdf_template.dart';

/// Marka rengi disindaki notr tonlar sabittir.
const _muted = PdfColor.fromInt(0xFF6B7280);
const _line = PdfColor.fromInt(0xFFE5E7EB);
const _boxBg = PdfColor.fromInt(0xFFF9FAFB);

/// Render icin gereken ham veri. Belgeler modulu siparis modulunun ic
/// yapisini BILMEZ; etiket haritalari disaridan verilir.
class DocumentPdfData {
  const DocumentPdfData({
    required this.kind,
    required this.company,
    required this.partner,
    required this.order,
    this.preparedBy = '',
    this.partnerContact = '',
    this.orderStatusLabels = const {},
    this.paymentStatusLabels = const {},
    this.deliveryStatusLabels = const {},
    this.installmentStatusLabels = const {},
  });

  final DocKind kind;
  final Map<String, dynamic> company;
  final Map<String, dynamic> partner;
  final Map<String, dynamic> order;

  /// Belgeyi duzenleyen — siparisi olusturan kullanicinin adi. Bos gecilebilir.
  final String preparedBy;

  /// Musteri/tedarikci tarafindaki yetkili kisi. Siparise bagli kisi varsa o,
  /// yoksa partnerin birincil bagli kisisi. Bos gecilebilir.
  final String partnerContact;
  final Map<String, String> orderStatusLabels;
  final Map<String, String> paymentStatusLabels;
  final Map<String, String> deliveryStatusLabels;
  final Map<String, String> installmentStatusLabels;
}

String _s(dynamic v) => (v ?? '').toString();

double _d(dynamic v) => (v is num) ? v.toDouble() : 0.0;

/// Sablona gore belgeyi uretir.
///
/// Kagit boyutu sablondan gelir; [PdfPreview]'in verdigi format yok sayilir
/// (kullanici sayfa formatini onizlemeden degistiremiyor).
Future<Uint8List> renderDocumentPdf({
  required PdfTemplate tpl,
  required DocumentPdfData data,
}) async {
  final accent = PdfColor.fromInt(tpl.accentArgb);
  final format = tpl.paper == PaperSize.letter ? PdfPageFormat.letter : PdfPageFormat.a4;

  final regular = await PdfGoogleFonts.notoSansRegular();
  final bold = await PdfGoogleFonts.notoSansBold();

  final company = data.company;
  final order = data.order;

  // Firma logosu — yalnizca sablon istiyorsa indirilir, hata olursa atlanir.
  pw.ImageProvider? logo;
  if (tpl.header.logo != LogoPos.none) {
    final url = _s(company['logo_url']);
    if (url.isNotEmpty) {
      try {
        logo = await networkImage(url);
      } catch (_) {
        logo = null;
      }
    }
  }

  final cur = _s(order['currency']);
  final fx = _d(order['fx_rate_to_try']);
  final grand = _d(order['grand_total']);
  final insts = (order['installments'] as List?) ?? const [];
  final partnerLabel = data.kind == DocKind.purchase ? 'Tedarikçi' : 'Müşteri';

  final doc = pw.Document();

  // ---- bolumler, sablondaki SIRAYLA ----
  final blocks = <pw.Widget>[];
  for (final sec in tpl.sections) {
    if (!sec.visible) continue;
    pw.Widget? block;
    switch (sec.key) {
      case SectionKeys.parties:
        block = _partiesBlock(data, partnerLabel);
        break;
      case SectionKeys.items:
        // Birden fazla parca: MultiPage tablolari sayfalar arasinda bolebilsin.
        if (blocks.isNotEmpty) blocks.add(pw.SizedBox(height: 16));
        blocks.addAll(_itemsBlocks(order, sec.columns, cur, accent));
        continue;
      case SectionKeys.totals:
        block = _totalsBlock(order, sec.rows, cur, fx, grand, accent);
        break;
      case SectionKeys.installments:
        if (insts.isNotEmpty) {
          block = _installmentsBlock(insts, cur, accent, data.installmentStatusLabels);
        }
        break;
      case SectionKeys.notes:
        final notes = _s(order['notes']);
        if (notes.trim().isNotEmpty) {
          block = pw.Text('Not: $notes', style: const pw.TextStyle(fontSize: 9, color: _muted));
        }
        break;
      case SectionKeys.terms:
        if (sec.text.trim().isNotEmpty) {
          block = _termsBlock(sec.text.trim());
        }
        break;
      case SectionKeys.signature:
        block = _signatureBlock(data, partnerLabel);
        break;
    }
    if (block == null) continue;
    if (blocks.isNotEmpty) blocks.add(pw.SizedBox(height: 16));
    blocks.add(block);
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: format,
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      margin: const pw.EdgeInsets.all(32),
      build: (ctx) => [
        _header(tpl, data, accent, logo),
        pw.SizedBox(height: 6),
        pw.Container(height: 2, color: accent),
        pw.SizedBox(height: 14),
        ...blocks,
      ],
      footer: (ctx) => _footer(tpl, company, ctx),
    ),
  );

  return doc.save();
}

// ---------------------------------------------------------------- ust bilgi

pw.Widget _header(
  PdfTemplate tpl,
  DocumentPdfData data,
  PdfColor accent,
  pw.ImageProvider? logo,
) {
  final h = tpl.header;
  final company = data.company;
  final order = data.order;

  final logoWidget = logo == null
      ? null
      : pw.SizedBox(width: 58, height: 58, child: pw.Image(logo, fit: pw.BoxFit.contain));

  final identity = pw.Expanded(
    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Text(
        _s(company['name']),
        style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: accent),
      ),
      if (h.showLegalName && _s(company['legal_name']).isNotEmpty)
        pw.Text(_s(company['legal_name']), style: const pw.TextStyle(fontSize: 10, color: _muted)),
      pw.SizedBox(height: 3),
      if (h.showTaxInfo)
        _kv('VD:', '${_s(company['tax_office'])} ${_s(company['tax_number'])}'.trim()),
      if (h.showAddress) _kv('', _s(company['address'])),
      if (h.showContact) _kv('Tel:', _s(company['phone'])),
      if (h.showContact) _kv('', _s(company['email'])),
    ]),
  );

  final meta = pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
    pw.Text(tpl.titleFor(data.kind),
        style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
    if (h.showCode && _s(order['code']).isNotEmpty)
      pw.Text('No: ${_s(order['code'])}', style: const pw.TextStyle(fontSize: 9, color: _muted)),
    if (h.showDate)
      pw.Text('Tarih: ${_s(order['order_date']).split('T').first}',
          style: const pw.TextStyle(fontSize: 9, color: _muted)),
  ]);

  final children = <pw.Widget>[];
  if (logoWidget != null && h.logo == LogoPos.left) {
    children.addAll([logoWidget, pw.SizedBox(width: 12)]);
  }
  children.addAll([identity, pw.SizedBox(width: 12), meta]);
  if (logoWidget != null && h.logo == LogoPos.right) {
    children.addAll([pw.SizedBox(width: 12), logoWidget]);
  }

  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: children,
  );
}

// ----------------------------------------------------------------- taraflar

pw.Widget _partiesBlock(DocumentPdfData data, String partnerLabel) {
  final partner = data.partner;
  final order = data.order;
  return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    pw.Expanded(
      child: _box(partnerLabel, [
        pw.Text(_s(partner['name']),
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        _kv('Yetkili:', data.partnerContact),
        _kv('VD:', '${_s(partner['tax_office'])} ${_s(partner['tax_number'])}'.trim()),
        _kv('', _s(partner['address'])),
        _kv('Tel:', _s(partner['phone'])),
      ]),
    ),
    pw.SizedBox(width: 12),
    pw.Expanded(
      child: _box('Durum', [
        _statusRow('Sipariş',
            data.orderStatusLabels[_s(order['status'])] ?? _s(order['status'])),
        _statusRow('Ödeme',
            data.paymentStatusLabels[_s(order['payment_status'])] ?? _s(order['payment_status'])),
        _statusRow('Teslimat',
            data.deliveryStatusLabels[_s(order['delivery_status'])] ?? _s(order['delivery_status'])),
      ]),
    ),
  ]);
}

// ------------------------------------------------------------ urun tablosu

/// Urun tablosu. Paket bilesenleri, paket adinin yazdigi bir ayracin altinda
/// bir girinti icerden ve diger satirlarla ayni tasarimda listelenir. Ayrac
/// tablo satiri olamadigindan (colspan yok) tablo, ayni sutun genislikleriyle
/// parcalara bolunur; sutunlar hizali kalir.
List<pw.Widget> _itemsBlocks(Map<String, dynamic> order, List<String> columns, String cur, PdfColor accent) {
  final cols = columns.isEmpty ? ItemColumns.all : columns;

  final widths = <int, pw.TableColumnWidth>{};
  for (var i = 0; i < cols.length; i++) {
    widths[i] = pw.FlexColumnWidth(ItemColumns.flex[cols[i]] ?? 1.5);
  }

  bool rightAligned(String c) => c != ItemColumns.name;

  String cell(Map<String, dynamic> it, String c) {
    switch (c) {
      case ItemColumns.name:
        final n = _s(it['name_snapshot']);
        return n.isEmpty ? 'Ürün' : n;
      case ItemColumns.qty:
        return qty(it['quantity']);
      case ItemColumns.unitPrice:
        return money(it['unit_price'], currency: cur);
      case ItemColumns.discount:
        return _d(it['discount']) == 0 ? '—' : money(it['discount'], currency: cur);
      case ItemColumns.vat:
        return '%${qty(it['tax_rate'])}';
      case ItemColumns.total:
        return money(it['line_total'], currency: cur);
    }
    return '';
  }

  /// [tree]: paket bileseni; ad hucresine agac baglantisi cizilir (son bilesende └).
  pw.TableRow row(Map<String, dynamic> it, {_Tree? tree}) => pw.TableRow(
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _line, width: .5)),
        ),
        children: [
          for (final c in cols)
            tree != null && c == ItemColumns.name
                ? _treeCell(cell(it, c), last: tree == _Tree.last, color: accent)
                : _td(cell(it, c), right: rightAligned(c)),
        ],
      );

  // full: agac cizgisi satir yuksekliginin tamamini kaplasin (kesintisiz dikey hat).
  pw.Widget table(List<pw.TableRow> rows) => pw.Table(
        columnWidths: widths,
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.full,
        children: rows,
      );

  final out = <pw.Widget>[
    table([
      pw.TableRow(
        decoration: pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: accent, width: 1.5)),
        ),
        children: [
          for (final c in cols) _th(ItemColumns.labels[c] ?? c, right: rightAligned(c)),
        ],
      ),
    ]),
  ];
  var pending = <pw.TableRow>[];
  void flush() {
    if (pending.isEmpty) return;
    out.add(table(pending));
    pending = [];
  }

  for (final b in orderLineBlocks(order)) {
    if (!b.isGroup) {
      pending.add(row(b.items.first));
      continue;
    }
    flush();
    out.add(_groupDivider(b, accent));
    out.add(table([
      for (var i = 0; i < b.items.length; i++)
        row(b.items[i], tree: i == b.items.length - 1 ? _Tree.last : _Tree.mid),
    ]));
  }
  flush();
  return out;
}

enum _Tree { mid, last }

/// Paket bileseninin ad hucresi: solda agac baglantisi (├ / son bilesende └),
/// uygulamadaki girintili sol cizgiyle ayni fikir; paket ici/disi satirlar
/// karismaz. Cizgiler kenarlik ile cizilir (boyut icerikten gelir): ara
/// bilesende dikey hat hucrenin sol kenarligi (TableCellVerticalAlignment.full
/// ile satir boyu uzanir), kol kucuk kutunun alt kenarligi; son bilesende
/// sol+alt kenarlikli kutu └ olusturur.
pw.Widget _treeCell(String t, {required bool last, required PdfColor color}) {
  final side = pw.BorderSide(color: color, width: .8);
  final text = pw.Expanded(
    child: pw.Padding(
      padding: const pw.EdgeInsets.fromLTRB(2, 6, 3, 6),
      child: pw.Text(t, style: const pw.TextStyle(fontSize: 9.5)),
    ),
  );
  // Kol, ilk metin satirinin ortasinda (ust bosluk 6 + yarim satir).
  const armTop = 11.5;
  if (last) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(left: 7),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Container(width: 8, height: armTop, decoration: pw.BoxDecoration(border: pw.Border(left: side, bottom: side))),
        text,
      ]),
    );
  }
  return pw.Container(
    margin: const pw.EdgeInsets.only(left: 7),
    decoration: pw.BoxDecoration(border: pw.Border(left: side)),
    child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Container(width: 8, height: armTop, decoration: pw.BoxDecoration(border: pw.Border(bottom: side))),
      text,
    ]),
  );
}

/// Paket ayraci: paket adi (+ adet), altinda marka renginde ince cizgi
/// (sunucu ozetindeki tr.grp ile ayni gorunum).
pw.Widget _groupDivider(OrderLineBlock b, PdfColor accent) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 9),
      padding: const pw.EdgeInsets.fromLTRB(3, 0, 3, 3),
      decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: accent, width: .8))),
      // Row + Expanded: cizgi tablo genisliginde uzansin (Container kendiliginden daralir).
      child: pw.Row(children: [
        pw.Expanded(
          child: pw.Text(
            b.groupQty == 1 ? b.groupName : '${b.groupName}  ×${qty(b.groupQty)}',
            style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: accent),
          ),
        ),
      ]),
    );

// -------------------------------------------------------------- toplamlar

pw.Widget _totalsBlock(
  Map<String, dynamic> order,
  List<String> rows,
  String cur,
  double fx,
  double grand,
  PdfColor accent,
) {
  final keys = rows.isEmpty ? TotalRows.all : rows;
  final children = <pw.Widget>[];

  for (final key in keys) {
    switch (key) {
      case TotalRows.subtotal:
        children.add(_totRow(TotalRows.labels[key]!, money(order['subtotal'], currency: cur)));
        break;
      case TotalRows.tax:
        children.add(_totRow(TotalRows.labels[key]!, money(order['tax_total'], currency: cur)));
        break;
      case TotalRows.grand:
        if (children.isNotEmpty) children.add(pw.Divider(color: accent, thickness: 1.2));
        children.add(_totRow(TotalRows.labels[key]!, money(order['grand_total'], currency: cur),
            bold: true));
        break;
      case TotalRows.fx:
        if (cur != 'TRY' && fx > 0) {
          children.add(_totRow('${TotalRows.labels[key]!} (kur ${qty(fx)})',
              money(grand * fx, currency: 'TRY')));
        }
        break;
      case TotalRows.paid:
        children.add(_totRow(TotalRows.labels[key]!, money(order['paid_amount'], currency: cur)));
        break;
      case TotalRows.remaining:
        children
            .add(_totRow(TotalRows.labels[key]!, money(order['remaining_amount'], currency: cur)));
        break;
    }
  }

  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.end,
    children: [pw.SizedBox(width: 240, child: pw.Column(children: children))],
  );
}

// --------------------------------------------------------- odeme takvimi

pw.Widget _installmentsBlock(
  List<dynamic> insts,
  String cur,
  PdfColor accent,
  Map<String, String> statusLabels,
) {
  return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    pw.Text('Ödeme Takvimi', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
    pw.SizedBox(height: 6),
    pw.Table(
      border: const pw.TableBorder(bottom: pw.BorderSide(color: _line)),
      columnWidths: {
        0: const pw.FlexColumnWidth(0.8),
        1: const pw.FlexColumnWidth(2),
        2: const pw.FlexColumnWidth(2),
        3: const pw.FlexColumnWidth(2),
        4: const pw.FlexColumnWidth(2),
      },
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: accent, width: 1.5)),
          ),
          children: [
            _th('#'),
            _th('VADE'),
            _th('TUTAR', right: true),
            _th('ÖDENEN', right: true),
            _th('DURUM', right: true),
          ],
        ),
        for (final raw in insts)
          _instRow(Map<String, dynamic>.from(raw as Map), cur, statusLabels),
      ],
    ),
  ]);
}

pw.TableRow _instRow(Map<String, dynamic> t, String cur, Map<String, String> statusLabels) =>
    pw.TableRow(
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _line, width: .5)),
      ),
      children: [
        _td(_s(t['seq'])),
        _td(_s(t['due_date']).split('T').first),
        _td(money(t['amount'], currency: cur), right: true),
        _td(money(t['paid_amount'], currency: cur), right: true),
        _td(statusLabels[_s(t['status'])] ?? _s(t['status']), right: true),
      ],
    );

// ------------------------------------------------------------------ diger

pw.Widget _termsBlock(String text) => pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _boxBg,
        border: pw.Border.all(color: _line),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Text(text, style: const pw.TextStyle(fontSize: 9, color: _muted)),
    );

pw.Widget _signatureBlock(DocumentPdfData data, String partnerLabel) => pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: _signBox('Düzenleyen', data.preparedBy)),
        pw.SizedBox(width: 24),
        pw.Expanded(child: _signBox(partnerLabel, data.partnerContact)),
      ],
    );

/// Imza kutusu: bosluk + cizgi + rol etiketi (+ varsa kisi adi).
pw.Widget _signBox(String label, String name) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: 34),
        pw.Container(height: 1, color: _line),
        pw.SizedBox(height: 4),
        pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: _muted)),
        if (name.trim().isNotEmpty) ...[
          pw.SizedBox(height: 2),
          pw.Text(name.trim(),
              style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
        ],
      ],
    );

pw.Widget _footer(PdfTemplate tpl, Map<String, dynamic> company, pw.Context ctx) {
  final text = tpl.footer.text.trim().isEmpty
      ? 'Bu belge ${_s(company['name'])} tarafından oluşturulmuştur.'
      : tpl.footer.text.trim();
  return pw.Column(children: [
    pw.Divider(color: _line),
    pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(child: pw.Text(text, style: const pw.TextStyle(fontSize: 8, color: _muted))),
        if (tpl.footer.showPageNumbers)
          pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: _muted)),
      ],
    ),
  ]);
}

// -------------------------------------------------------- ortak parcalar

pw.Widget _kv(String label, String value) => value.trim().isEmpty
    ? pw.SizedBox()
    : pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2),
        child: pw.Text('$label $value'.trim(),
            style: const pw.TextStyle(fontSize: 9, color: _muted)),
      );

pw.Widget _box(String title, List<pw.Widget> children) => pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _boxBg,
        border: pw.Border.all(color: _line),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(title.toUpperCase(),
            style: pw.TextStyle(fontSize: 8, color: _muted, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        ...children,
      ]),
    );

pw.Widget _statusRow(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(children: [
        pw.Text('$label: ', style: const pw.TextStyle(fontSize: 9, color: _muted)),
        pw.Text(value, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
      ]),
    );

pw.Widget _th(String t, {bool right = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 3),
      child: pw.Text(t,
          textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
          style: pw.TextStyle(fontSize: 8, color: _muted, fontWeight: pw.FontWeight.bold)),
    );

pw.Widget _td(String t, {bool right = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 3),
      child: pw.Text(t,
          textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
          style: const pw.TextStyle(fontSize: 9.5)),
    );

pw.Widget _totRow(String label, String value, {bool bold = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text(label,
            style: pw.TextStyle(
                fontSize: bold ? 11 : 9.5,
                color: bold ? PdfColors.black : _muted,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        pw.Text(value,
            style: pw.TextStyle(
                fontSize: bold ? 12 : 9.5,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
      ]),
    );
