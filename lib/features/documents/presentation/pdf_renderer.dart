import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter/services.dart' show rootBundle;
import 'package:printing/printing.dart' show networkImage;

import '../../../core/config/env.dart';
import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';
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
    this.contract,
    this.signers,
    this.audit = const [],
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

  /// Teklife eklenmis sozlesme (doldurulmus metin). Varsa teklifin ardindan
  /// yeni sayfada basilir.
  final DocumentContract? contract;

  /// Imza alani taraflari. Verilirse sablondaki imza bolumu yerine belgenin
  /// SONUNA imzalarla (gorsel varsa) basilir; gorselsiz taraf bos kutu olur.
  final List<DocumentSigner>? signers;

  /// Imza kaydi (etiket, deger). Bos degilse son sayfada "Imza Kaydi" basilir.
  final List<MapEntry<String, String>> audit;
}

/// Teklife eklenen sozlesme.
class DocumentContract {
  const DocumentContract({required this.name, required this.body});
  final String name;
  final String body;
}

/// Imza kutusundaki taraf.
class DocumentSigner {
  const DocumentSigner(
      {required this.role,
      this.name = '',
      this.title = '',
      this.image,
      this.date = ''});
  final String role; // "Firma adına" / "Müşteri"
  final String name;
  final String title;
  final Uint8List? image; // PNG; null = islak imza icin bos kutu
  final String date;
}

String _s(dynamic v) => (v ?? '').toString();

double _d(dynamic v) => (v is num) ? v.toDouble() : 0.0;

// Yazi tipleri uygulama acikken bir kez yuklenir.
pw.Font? _fontRegular;
pw.Font? _fontBold;

/// Belge yazi tipleri: pakete gomulu Noto Sans (assets/fonts, Latin + Latin
/// Extended alt kumesi; Turkce harfler dahil). Ag gerektirmez; cevrimdisi da
/// PDF dogru uretilir. Asset okunamazsa (test ortami) Helvetica'ya duser.
Future<(pw.Font, pw.Font)> _documentFonts() async {
  final r = _fontRegular, b = _fontBold;
  if (r != null && b != null) return (r, b);
  try {
    final regular =
        pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));
    final bold =
        pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Bold.ttf'));
    _fontRegular = regular;
    _fontBold = bold;
    return (regular, bold);
  } catch (_) {
    return (pw.Font.helvetica(), pw.Font.helveticaBold());
  }
}

/// Sablona gore belgeyi uretir.
///
/// Kagit boyutu sablondan gelir; [PdfPreview]'in verdigi format yok sayilir
/// (kullanici sayfa formatini onizlemeden degistiremiyor).
Future<Uint8List> renderDocumentPdf({
  required PdfTemplate tpl,
  required DocumentPdfData data,
}) async {
  final accent = PdfColor.fromInt(tpl.accentArgb);
  final format =
      tpl.paper == PaperSize.letter ? PdfPageFormat.letter : PdfPageFormat.a4;

  final (regular, bold) = await _documentFonts();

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
  final l = l10nCurrent;
  final partnerLabel = data.kind == DocKind.purchase
      ? l.documentsPdfSupplier
      : l.documentsPdfCustomer;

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
          block = _installmentsBlock(
              insts, cur, accent, data.installmentStatusLabels);
        }
        break;
      case SectionKeys.notes:
        final notes = _s(order['notes']);
        if (notes.trim().isNotEmpty) {
          block = pw.Text(l.documentsPdfNote(notes),
              style: const pw.TextStyle(fontSize: 9, color: _muted));
        }
        break;
      case SectionKeys.terms:
        if (sec.text.trim().isNotEmpty) {
          block = _termsBlock(sec.text.trim());
        }
        break;
      case SectionKeys.signature:
        // Taraflar verildiyse imzalar belgenin sonunda (sozlesmeden sonra).
        if (data.signers == null) block = _signatureBlock(data, partnerLabel);
        break;
    }
    if (block == null) continue;
    if (blocks.isNotEmpty) blocks.add(pw.SizedBox(height: 16));
    blocks.add(block);
  }

  final contract = data.contract;
  if (contract != null && contract.body.trim().isNotEmpty) {
    blocks.add(pw.NewPage());
    blocks.addAll(_contractBlocks(contract, accent));
  }
  final signers = data.signers;
  if (signers != null && signers.isNotEmpty) {
    blocks.add(pw.SizedBox(height: 22));
    blocks.add(_signersBlock(signers));
  }
  if (data.audit.isNotEmpty) {
    blocks.add(pw.NewPage());
    blocks.add(_auditBlock(data.audit, accent));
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
      : pw.SizedBox(
          width: 58, height: 58, child: pw.Image(logo, fit: pw.BoxFit.contain));

  final identity = pw.Expanded(
    child:
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Text(
        _s(company['name']),
        style: pw.TextStyle(
            fontSize: 18, fontWeight: pw.FontWeight.bold, color: accent),
      ),
      if (h.showLegalName && _s(company['legal_name']).isNotEmpty)
        pw.Text(_s(company['legal_name']),
            style: const pw.TextStyle(fontSize: 10, color: _muted)),
      pw.SizedBox(height: 3),
      if (h.showTaxInfo)
        _kv(l10nCurrent.documentsPdfTaxOffice,
            '${_s(company['tax_office'])} ${_s(company['tax_number'])}'.trim()),
      if (h.showAddress) _kv('', _s(company['address'])),
      if (h.showContact)
        _kv(l10nCurrent.documentsPdfPhone, _s(company['phone'])),
      if (h.showContact) _kv('', _s(company['email'])),
    ]),
  );

  final meta =
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
    pw.Text(tpl.titleFor(data.kind),
        style:
            const pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
    if (h.showCode && _s(order['code']).isNotEmpty)
      pw.Text(l10nCurrent.documentsPdfCode(_s(order['code'])),
          style: const pw.TextStyle(fontSize: 9, color: _muted)),
    if (h.showDate)
      pw.Text(l10nCurrent.documentsPdfDate(dayText(order['order_date'])),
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
  final l = l10nCurrent;
  final partner = data.partner;
  final order = data.order;
  return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    pw.Expanded(
      child: _box(partnerLabel, [
        pw.Text(_s(partner['name']),
            style: const pw.TextStyle(
                fontSize: 11, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        _kv(l.documentsPdfContact, data.partnerContact),
        _kv(l.documentsPdfTaxOffice,
            '${_s(partner['tax_office'])} ${_s(partner['tax_number'])}'.trim()),
        _kv('', _s(partner['address'])),
        _kv(l.documentsPdfPhone, _s(partner['phone'])),
      ]),
    ),
    pw.SizedBox(width: 12),
    pw.Expanded(
      child: _box(l.documentsPdfStatus, [
        _statusRow(l.documentsPdfStatusOrder,
            data.orderStatusLabels[_s(order['status'])] ?? _s(order['status'])),
        _statusRow(
            l.documentsPdfStatusPayment,
            data.paymentStatusLabels[_s(order['payment_status'])] ??
                _s(order['payment_status'])),
        _statusRow(
            l.documentsPdfStatusDelivery,
            data.deliveryStatusLabels[_s(order['delivery_status'])] ??
                _s(order['delivery_status'])),
      ]),
    ),
  ]);
}

// ------------------------------------------------------------ urun tablosu

/// Urun tablosu. Paket kendi satirinda paket fiyati ve tutariyla yer alir;
/// bilesenleri (urun ve kategoriler) altinda agac baglantisiyla, "Paket
/// içeriği" olarak listelenir. Bilesenlerin fiyati satilmaz: liste birim
/// fiyati ve tutari ustu cizili, soluk gosterilir (yalniz bilgi). Paket altina
/// liste degeri / paket fiyati / avantaj notu duser.
List<pw.Widget> _itemsBlocks(Map<String, dynamic> order, List<String> columns,
    String cur, PdfColor accent) {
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
        return n.isEmpty ? l10nCurrent.documentsPdfProductFallback : n;
      case ItemColumns.qty:
        return qty(it['quantity']);
      case ItemColumns.unitPrice:
        return money(it['unit_price'], currency: cur);
      case ItemColumns.discount:
        return _d(it['discount']) == 0
            ? '—'
            : money(it['discount'], currency: cur);
      case ItemColumns.vat:
        return '%${qty(it['tax_rate'])}';
      case ItemColumns.total:
        return money(lineAmount(it), currency: cur);
    }
    return '';
  }

  pw.TableRow row(Map<String, dynamic> it) => pw.TableRow(
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _line, width: .5)),
        ),
        children: [
          for (final c in cols) _td(cell(it, c), right: rightAligned(c))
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
          for (final c in cols)
            _th(ItemColumns.labels[c] ?? c, right: rightAligned(c)),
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
    out.add(table([
      _packageRow(b, cols, cur, accent),
      for (var i = 0; i < b.items.length; i++)
        _componentRow(b, b.items[i], cols, cur, accent,
            last: i == b.items.length - 1),
    ]));
    out.add(_packageNote(b, cur));
  }
  flush();
  return out;
}

/// Paketin liste degeri: bilesenlerin liste birim fiyati × miktar toplami.
double _packageList(OrderLineBlock b) =>
    b.items.fold(0.0, (s, it) => s + _d(it['unit_price']) * _d(it['quantity']));

/// Paket indirimli mi (bilesenlere iskonto dagitildiysa liste fiyatlari anlamli).
bool _packageDiscounted(OrderLineBlock b) =>
    b.items.any((it) => _d(it['discount']) > 0.004);

/// Paket satiri: ad + "PAKET" etiketi, paket adedi, paket fiyati, KDV, tutar.
pw.TableRow _packageRow(
    OrderLineBlock b, List<String> cols, String cur, PdfColor accent) {
  final rates = {for (final it in b.items) _d(it['tax_rate'])};
  final bold = pw.TextStyle(
      fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: accent);
  pw.Widget right(String t) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 3),
        child: pw.Text(t, textAlign: pw.TextAlign.right, style: bold),
      );
  pw.Widget cellFor(String c) {
    switch (c) {
      case ItemColumns.name:
        return pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 3),
          child: pw.Row(children: [
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: pw.BoxDecoration(
                  color: accent, borderRadius: pw.BorderRadius.circular(3)),
              // const degil: Flutter 3.35 (CI) analizcisi PdfColors.white'i const ifadede kabul etmez.
              // ignore: prefer_const_constructors
              child: pw.Text(l10nCurrent.documentsPdfPackageBadge,
                  style: const pw.TextStyle(
                      fontSize: 6.5,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white)),
            ),
            pw.SizedBox(width: 5),
            pw.Expanded(child: pw.Text(b.groupName, style: bold)),
          ]),
        );
      case ItemColumns.qty:
        return right(qty(b.groupQty));
      case ItemColumns.unitPrice:
        return right(money(b.group?['package_price'], currency: cur));
      case ItemColumns.discount:
        return right('—');
      case ItemColumns.vat:
        return right(rates.length == 1
            ? '%${qty(rates.first)}'
            : l10nCurrent.documentsPdfMixedVat);
      case ItemColumns.total:
        return right(money(b.groupTotal, currency: cur));
    }
    return pw.SizedBox();
  }

  return pw.TableRow(
    decoration: pw.BoxDecoration(
      // PDF dolgusu saydamligi yok sayar: acik tonu beyazla karistirarak uret.
      color: PdfColor(1 - (1 - accent.red) * .08, 1 - (1 - accent.green) * .08,
          1 - (1 - accent.blue) * .08),
      border: pw.Border(top: pw.BorderSide(color: accent, width: .8)),
    ),
    children: [for (final c in cols) cellFor(c)],
  );
}

/// Paket icerigi satiri: agac baglantili ad ("Paket içeriği" / kategori notu),
/// miktar; birim fiyat ve tutar ustu cizili (paket indirimliyse) ya da "—".
pw.TableRow _componentRow(
  OrderLineBlock b,
  Map<String, dynamic> it,
  List<String> cols,
  String cur,
  PdfColor accent, {
  required bool last,
}) {
  final struck = _packageDiscounted(b);
  final isCat = _s(it['category']).isNotEmpty && _s(it['product_id']).isEmpty;
  final name = _s(it['name_snapshot']).isEmpty
      ? l10nCurrent.documentsPdfProductFallback
      : _s(it['name_snapshot']);
  final sub = isCat
      ? l10nCurrent.documentsPdfPackageContentCategory
      : l10nCurrent.documentsPdfPackageContent;
  pw.Widget strike(String t) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 3),
        child: pw.Text(
          struck ? t : '—',
          textAlign: pw.TextAlign.right,
          style: pw.TextStyle(
            fontSize: 8.5,
            color: _muted,
            decoration: struck ? pw.TextDecoration.lineThrough : null,
            decorationColor: _muted,
          ),
        ),
      );
  pw.Widget cellFor(String c) {
    switch (c) {
      case ItemColumns.name:
        return _treeCell(name, sub: sub, last: last, color: accent);
      case ItemColumns.qty:
        return _td(qty(it['quantity']), right: true);
      case ItemColumns.unitPrice:
        return strike(money(it['unit_price'], currency: cur));
      case ItemColumns.total:
        return strike(
            money(_d(it['unit_price']) * _d(it['quantity']), currency: cur));
    }
    return pw.SizedBox(); // iskonto, KDV: paket satirinda
  }

  return pw.TableRow(
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _line, width: .5)),
    ),
    children: [for (final c in cols) cellFor(c)],
  );
}

/// Paket alt notu: bilesen fiyatlarinin bilgi amacli oldugu + avantaj.
pw.Widget _packageNote(OrderLineBlock b, String cur) {
  final list = _packageList(b);
  final saving = list - b.groupTotal;
  final text = _packageDiscounted(b) && saving > 0.004
      ? l10nCurrent.documentsPdfPackageNoteDiscounted(
          money(list, currency: cur),
          money(b.groupTotal, currency: cur),
          money(saving, currency: cur))
      : l10nCurrent.documentsPdfPackageNoteIncluded;
  return pw.Padding(
    padding: const pw.EdgeInsets.fromLTRB(18, 3, 3, 4),
    child:
        pw.Text(text, style: const pw.TextStyle(fontSize: 7.5, color: _muted)),
  );
}

/// Paket bileseninin ad hucresi: solda agac baglantisi (├ / son bilesende └),
/// uygulamadaki girintili sol cizgiyle ayni fikir; paket ici/disi satirlar
/// karismaz. Cizgiler kenarlik ile cizilir (boyut icerikten gelir): ara
/// bilesende dikey hat hucrenin sol kenarligi (TableCellVerticalAlignment.full
/// ile satir boyu uzanir), kol kucuk kutunun alt kenarligi; son bilesende
/// sol+alt kenarlikli kutu └ olusturur. [sub]: adin altinda kucuk aciklama.
pw.Widget _treeCell(String t,
    {String? sub, required bool last, required PdfColor color}) {
  final side = pw.BorderSide(color: color, width: .8);
  final text = pw.Expanded(
    child: pw.Padding(
      padding: const pw.EdgeInsets.fromLTRB(2, 6, 3, 6),
      child:
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(t, style: const pw.TextStyle(fontSize: 9.5)),
        if (sub != null)
          pw.Text(sub, style: pw.TextStyle(fontSize: 7, color: color)),
      ]),
    ),
  );
  // Kol, ilk metin satirinin ortasinda (ust bosluk 6 + yarim satir).
  const armTop = 11.5;
  if (last) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(left: 7),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Container(
            width: 8,
            height: armTop,
            decoration:
                pw.BoxDecoration(border: pw.Border(left: side, bottom: side))),
        text,
      ]),
    );
  }
  return pw.Container(
    margin: const pw.EdgeInsets.only(left: 7),
    decoration: pw.BoxDecoration(border: pw.Border(left: side)),
    child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Container(
          width: 8,
          height: armTop,
          decoration: pw.BoxDecoration(border: pw.Border(bottom: side))),
      text,
    ]),
  );
}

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
        // Genel (fatura alti) iskonto varsa: iskonto oncesi ara toplam,
        // iskonto ve KDV matrahi ayri satirlar.
        final st = orderSubtotals(order);
        children.add(
            _totRow(TotalRows.labels[key]!, money(st.gross, currency: cur)));
        final kind = generalDiffKind(st.discount);
        if (kind != GeneralDiffKind.none) {
          // Alista negatif fark "Fatura farki" (+) olarak eklenir.
          children.add(kind == GeneralDiffKind.surcharge
              ? _totRow(l10nCurrent.documentsTotalInvoiceDifference,
                  '+${money(-st.discount, currency: cur)}')
              : _totRow(l10nCurrent.documentsTotalGeneralDiscount,
                  '-${money(st.discount, currency: cur)}'));
          children.add(_totRow(
              l10nCurrent.documentsTotalVatBase, money(st.net, currency: cur)));
        }
        break;
      case TotalRows.tax:
        children.add(_totRow(
            TotalRows.labels[key]!, money(order['tax_total'], currency: cur)));
        break;
      case TotalRows.grand:
        if (children.isNotEmpty) {
          children.add(pw.Divider(color: accent, thickness: 1.2));
        }
        children.add(_totRow(
            TotalRows.labels[key]!, money(order['grand_total'], currency: cur),
            bold: true));
        break;
      case TotalRows.fx:
        if (cur != 'TRY' && fx > 0) {
          children.add(_totRow(
              l10nCurrent.documentsPdfFxRow(TotalRows.labels[key]!, qty(fx)),
              money(grand * fx, currency: 'TRY')));
        }
        break;
      case TotalRows.paid:
        children.add(_totRow(TotalRows.labels[key]!,
            money(order['paid_amount'], currency: cur)));
        break;
      case TotalRows.remaining:
        children.add(_totRow(TotalRows.labels[key]!,
            money(order['remaining_amount'], currency: cur)));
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
    pw.Text(l10nCurrent.documentsPdfInstallments,
        style:
            const pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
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
            _th(l10nCurrent.documentsPdfInstDue),
            _th(l10nCurrent.documentsPdfInstAmount, right: true),
            _th(l10nCurrent.documentsPdfInstPaid, right: true),
            _th(l10nCurrent.documentsPdfInstStatus, right: true),
          ],
        ),
        for (final raw in insts)
          _instRow(Map<String, dynamic>.from(raw as Map), cur, statusLabels),
      ],
    ),
  ]);
}

pw.TableRow _instRow(
        Map<String, dynamic> t, String cur, Map<String, String> statusLabels) =>
    pw.TableRow(
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _line, width: .5)),
      ),
      children: [
        _td(_s(t['seq'])),
        _td(dayText(t['due_date'])),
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
      child:
          pw.Text(text, style: const pw.TextStyle(fontSize: 9, color: _muted)),
    );

/// Sozlesme: baslik + paragraflar (Paragraph sayfalar arasinda bolunebilir).
List<pw.Widget> _contractBlocks(DocumentContract c, PdfColor accent) {
  final out = <pw.Widget>[
    pw.Text(trUpper(c.name),
        style: pw.TextStyle(
            fontSize: 13,
            fontWeight: pw.FontWeight.bold,
            color: accent,
            letterSpacing: 0.6)),
    pw.SizedBox(height: 10),
  ];
  // Her satir ayri paragraf (madde listeleri korunur); bos satir = ara bosluk.
  for (final line in c.body.split('\n')) {
    final t = line.trimRight();
    if (t.trim().isEmpty) {
      out.add(pw.SizedBox(height: 6));
      continue;
    }
    out.add(pw.Paragraph(
      text: t,
      style: const pw.TextStyle(fontSize: 9.5, lineSpacing: 2.2),
      margin: const pw.EdgeInsets.only(bottom: 3),
    ));
  }
  return out;
}

/// Imzali (ya da islak imza icin bos) taraf kutulari.
pw.Widget _signersBlock(List<DocumentSigner> signers) => pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < signers.length; i++) ...[
          if (i > 0) pw.SizedBox(width: 24),
          pw.Expanded(child: _signerBox(signers[i])),
        ],
      ],
    );

pw.Widget _signerBox(DocumentSigner s) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(trUpper(s.role),
            style: const pw.TextStyle(
                fontSize: 7.5,
                color: _muted,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 0.6)),
        pw.SizedBox(
          height: 58,
          child: s.image == null
              ? pw.SizedBox()
              : pw.Align(
                  alignment: pw.Alignment.bottomLeft,
                  child: pw.Image(pw.MemoryImage(s.image!),
                      height: 54, fit: pw.BoxFit.contain),
                ),
        ),
        pw.Container(height: 1, color: _line),
        pw.SizedBox(height: 4),
        if (s.name.trim().isNotEmpty)
          pw.Text(s.name.trim(),
              style: const pw.TextStyle(
                  fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
        if (s.title.trim().isNotEmpty)
          pw.Text(s.title.trim(),
              style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
        if (s.date.trim().isNotEmpty)
          pw.Text(s.date.trim(),
              style: const pw.TextStyle(fontSize: 8, color: _muted)),
      ],
    );

/// Imza kaydi: imzanin kim tarafindan, ne zaman, nereden atildigi + belge hash'i.
pw.Widget _auditBlock(List<MapEntry<String, String>> rows, PdfColor accent) =>
    pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(l10nCurrent.documentsPdfAuditTitle,
            style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: accent,
                letterSpacing: 0.6)),
        pw.SizedBox(height: 4),
        pw.Text(l10nCurrent.documentsPdfAuditIntro,
            style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
        pw.SizedBox(height: 12),
        pw.Table(
          border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(color: _line, width: .6)),
          columnWidths: {
            0: const pw.FixedColumnWidth(150),
            1: const pw.FlexColumnWidth()
          },
          children: [
            for (final r in rows)
              pw.TableRow(children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 6),
                  child: pw.Text(r.key,
                      style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 6),
                  child: pw.Text(r.value,
                      style: const pw.TextStyle(fontSize: 8.5)),
                ),
              ]),
          ],
        ),
      ],
    );

pw.Widget _signatureBlock(DocumentPdfData data, String partnerLabel) => pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
            child:
                _signBox(l10nCurrent.documentsPdfPreparedBy, data.preparedBy)),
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
              style: const pw.TextStyle(
                  fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
        ],
      ],
    );

/// PDF altina eklenen KVKK aydinlatma metni baglantisi (sirket kimligi yoksa null).
String? privacyNoticeLine(Map<String, dynamic> company) {
  final id = (company['id'] ?? '').toString().trim();
  if (id.isEmpty) return null;
  return l10nCurrent.documentsPdfPrivacyNotice(Env.privacyNoticeUrl(id));
}

pw.Widget _footer(
    PdfTemplate tpl, Map<String, dynamic> company, pw.Context ctx) {
  final text = tpl.footer.text.trim().isEmpty
      ? l10nCurrent.documentsPdfFooterDefault(_s(company['name']))
      : tpl.footer.text.trim();
  final notice = privacyNoticeLine(company);
  return pw.Column(children: [
    pw.Divider(color: _line),
    pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(
            child: pw.Text(text,
                style: const pw.TextStyle(fontSize: 8, color: _muted))),
        if (tpl.footer.showPageNumbers)
          pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: _muted)),
      ],
    ),
    if (notice != null)
      pw.Align(
        alignment: pw.Alignment.centerLeft,
        child: pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2),
          child: pw.Text(notice,
              style: const pw.TextStyle(fontSize: 7, color: _muted)),
        ),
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
      child:
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(title.toUpperCase(),
            style: const pw.TextStyle(
                fontSize: 8, color: _muted, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        ...children,
      ]),
    );

pw.Widget _statusRow(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(children: [
        pw.Text('$label: ',
            style: const pw.TextStyle(fontSize: 9, color: _muted)),
        pw.Text(value,
            style: const pw.TextStyle(
                fontSize: 9, fontWeight: pw.FontWeight.bold)),
      ]),
    );

pw.Widget _th(String t, {bool right = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 3),
      child: pw.Text(t,
          textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
          style: const pw.TextStyle(
              fontSize: 8, color: _muted, fontWeight: pw.FontWeight.bold)),
    );

pw.Widget _td(String t, {bool right = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 3),
      child: pw.Text(t,
          textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
          style: const pw.TextStyle(fontSize: 9.5)),
    );

pw.Widget _totRow(String label, String value, {bool bold = false}) =>
    pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw
          .Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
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
