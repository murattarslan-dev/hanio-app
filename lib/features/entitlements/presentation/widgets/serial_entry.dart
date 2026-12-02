import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/barcode.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/barcode_scanner.dart';
import '../../../../l10n/l10n.dart';

/// Lot satiri: parti no + miktar + opsiyonel SKT.
class _LotRow {
  _LotRow({String qtyText = ''}) : qtyC = TextEditingController(text: qtyText);
  final lotC = TextEditingController();
  final TextEditingController qtyC;
  DateTime? expiry;

  void dispose() {
    lotC.dispose();
    qtyC.dispose();
  }
}

/// Seri/lot girisinin durumu. Teslimat diyaloglari kendi satiri icin bir tane
/// tutar; [toJson] API'nin `serials` dizisini, [validate] hata metnini verir.
///
///   - serial: her adet icin bir seri no (satir satir yazilir ya da okutulur).
///   - lot: lot no + miktar satirlari; miktarlar toplami teslim miktarina esit.
class SerialEntryController {
  SerialEntryController();

  String tracking = 'none';

  /// Teslim edilen urunun barkodu: okutulan GS1 kodunun GTIN'i buna uymali.
  String? productBarcode;
  final serialsC = TextEditingController();
  final List<_LotRow> _lots = [_LotRow()];

  bool get active => tracking == 'serial' || tracking == 'lot';

  /// Urun (dolayisiyla takip turu) degisince cagrilir: girisi sifirlar ve tek
  /// lot satirinin miktarini teslim miktarina esitler. Olay isleyicisinden
  /// (build disinda) cagrilmali. [barcode]: urunun barkodu (GS1 kontrolu icin).
  void reset(String? newTracking, double quantity, {Object? barcode}) {
    tracking = newTracking ?? 'none';
    final b = '${barcode ?? ''}'.trim();
    productBarcode = b.isEmpty ? null : b;
    serialsC.clear();
    for (final l in _lots) {
      l.dispose();
    }
    _lots
      ..clear()
      ..add(_LotRow(qtyText: quantity > 0 ? numToInput(quantity) : ''));
  }

  /// Girilen seri numaralari (satir, virgul ya da noktali virgulle ayrilmis).
  List<String> get serials => serialsC.text
      .split(RegExp(r'[\n,;]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  double get lotTotal => _lots.fold(
      0.0, (s, l) => s + (parseNum(unformatInput(l.qtyC.text)) ?? 0));

  /// Hata yoksa null. [required]=false ise (alis) bos giris kabul edilir.
  String? validate(double q, {bool required = true}) {
    if (!active) return null;
    if (tracking == 'serial') {
      final s = serials;
      if (s.isEmpty && !required) return null;
      if (q != q.truncateToDouble()) {
        return l10nCurrent.entitlementsSerialWholeQty;
      }
      if (s.toSet().length != s.length) {
        return l10nCurrent.entitlementsSerialTwice;
      }
      if (s.length != q) {
        return l10nCurrent.entitlementsSerialCountMismatch(qty(q), s.length);
      }
      return null;
    }
    final filled = _lots.where((l) => l.lotC.text.trim().isNotEmpty).toList();
    if (filled.isEmpty && !required) return null;
    if (filled.isEmpty) return l10nCurrent.entitlementsLotRequired;
    final total = filled.fold(
        0.0, (s, l) => s + (parseNum(unformatInput(l.qtyC.text)) ?? 0));
    if ((total - q).abs() > 0.00005) {
      return l10nCurrent.entitlementsLotSumMismatch(qty(total), qty(q));
    }
    return null;
  }

  /// Okutulan kodu girise ekler; kullaniciya gosterilecek mesaji dondurur.
  /// GS1 DataMatrix'te (or. (01)GTIN(17)SKT(10)PARTI) lot modunda parti no
  /// ve SKT, seri modunda (21) seri no alinir; GS1 olmayan kod oldugu gibi
  /// kullanilir. GTIN teslim edilen urunun barkoduna uymazsa eklenmez.
  /// [quantity]: teslim miktari (yeni lot satirina kalan miktar yazilir).
  String applyScan(String code, double quantity) {
    final gs1 = parseGs1(code);
    if (gs1 != null &&
        productBarcode != null &&
        !sameBarcode(productBarcode, gs1.gtin!)) {
      return l10nCurrent.entitlementsScanWrongProduct('${gs1.gtin}');
    }
    if (tracking == 'serial') {
      final s = gs1 == null ? code.trim() : gs1.serial;
      if (s == null || s.isEmpty) return l10nCurrent.entitlementsScanNoSerial;
      if (serials.contains(s)) {
        return l10nCurrent.entitlementsScanSerialExists(s);
      }
      final t = serialsC.text.trimRight();
      serialsC.text = t.isEmpty ? s : '$t\n$s';
      return l10nCurrent.entitlementsScanSerialAdded(s);
    }
    if (tracking != 'lot') return l10nCurrent.entitlementsScanNotTracked;
    final lot = gs1 == null ? code.trim() : gs1.lot;
    if (lot == null || lot.isEmpty) return l10nCurrent.entitlementsScanNoLot;
    if (_lots.any((l) => l.lotC.text.trim() == lot)) {
      return l10nCurrent.entitlementsScanLotExists(lot);
    }
    final empty = _lots.where((l) => l.lotC.text.trim().isEmpty);
    final _LotRow row;
    if (empty.isNotEmpty) {
      row = empty.first;
    } else {
      final rest = quantity - lotTotal;
      row = _LotRow(qtyText: rest > 0 ? numToInput(rest) : '');
      _lots.add(row);
    }
    row.lotC.text = lot;
    if (gs1?.expiry != null) row.expiry = gs1!.expiry;
    return l10nCurrent.entitlementsScanLotAdded(lot);
  }

  /// Parti onerisiyle (FEFO) lot satirlarini doldurur; mevcut giris silinir.
  void fillLots(
      List<({String lotNo, double quantity, DateTime? expiry})> picks) {
    if (tracking != 'lot' || picks.isEmpty) return;
    for (final l in _lots) {
      l.dispose();
    }
    _lots.clear();
    for (final x in picks) {
      final row = _LotRow(qtyText: numToInput(x.quantity));
      row.lotC.text = x.lotNo;
      row.expiry = x.expiry;
      _lots.add(row);
    }
  }

  /// Seri onerisiyle (stoktaki, SKT'si en yakin seriler) giris alanini doldurur.
  void fillSerials(List<String> serials) {
    if (tracking != 'serial' || serials.isEmpty) return;
    serialsC.text = serials.join('\n');
  }

  /// Lot satirlari (test/okuma icin): parti no, miktar metni, SKT.
  List<({String lot, String qty, DateTime? expiry})> get lots => [
        for (final l in _lots)
          (lot: l.lotC.text, qty: l.qtyC.text, expiry: l.expiry)
      ];

  List<Map<String, dynamic>> toJson() {
    if (tracking == 'serial') {
      return [
        for (final s in serials) {'serial_no': s}
      ];
    }
    if (tracking != 'lot') return const [];
    String iso(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return [
      for (final l in _lots)
        if (l.lotC.text.trim().isNotEmpty)
          {
            'lot_no': l.lotC.text.trim(),
            'quantity': parseNum(unformatInput(l.qtyC.text)) ?? 0,
            if (l.expiry != null) 'expiry_date': iso(l.expiry!),
          },
    ];
  }

  void dispose() {
    serialsC.dispose();
    for (final l in _lots) {
      l.dispose();
    }
  }
}

/// Seri/lot giris alani. Takipsiz urunde hicbir sey cizmez.
/// [quantity]: teslim miktari (lot satirinin varsayilani ve sayac icin).
class SerialEntry extends StatefulWidget {
  const SerialEntry(
      {super.key,
      required this.controller,
      required this.quantity,
      this.required = true,
      this.onSuggest});

  final SerialEntryController controller;
  final double quantity;
  final bool required;

  /// Verilirse "FEFO" dugmesi gosterilir: depodaki partilerden SKT'si en yakin
  /// olanlarla girisi doldurur (cagiran [controller]'i doldurur, mesaj doner).
  final Future<String?> Function()? onSuggest;

  @override
  State<SerialEntry> createState() => _SerialEntryState();
}

class _SerialEntryState extends State<SerialEntry> {
  SerialEntryController get c => widget.controller;

  /// Barkod okut: GS1 DataMatrix ise lot modunda parti no + SKT, seri
  /// modunda seri no otomatik doldurulur.
  Future<void> _scan() async {
    final code = await showBarcodeScanner(context);
    if (code == null || code.trim().isEmpty || !mounted) return;
    late final String msg;
    setState(() => msg = c.applyScan(code, widget.quantity));
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _suggest() async {
    final msg = await widget.onSuggest!();
    if (!mounted) return;
    setState(() {});
    if (msg != null) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _pickExpiry(_LotRow l) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: l.expiry ?? DateTime(now.year + 2, now.month, now.day),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 30),
      helpText: context.l10n.entitlementsExpiryHelp,
    );
    if (d != null) setState(() => l.expiry = d);
  }

  @override
  Widget build(BuildContext context) {
    if (!c.active) return const SizedBox.shrink();
    final p = context.palette;
    final err = c.validate(widget.quantity, required: widget.required);
    final hint = context.type.caption
        .copyWith(color: err == null ? p.primaryInk : p.ink3);
    final l10n = context.l10n;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.qr_code_2, size: 16, color: p.ink2),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              c.tracking == 'serial'
                  ? l10n.entitlementsSerialHeader
                  : l10n.entitlementsLotHeader,
              style: context.type.label
                  .copyWith(fontWeight: FontWeight.w800, color: p.onSurface),
            ),
          ),
          if (widget.onSuggest != null)
            TextButton.icon(
              style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6)),
              onPressed: _suggest,
              icon:
                  Icon(Icons.auto_awesome_outlined, size: 16, color: p.primary),
              label: Text(l10n.entitlementsFefo,
                  style: context.type.label
                      .copyWith(fontWeight: FontWeight.w400, color: p.primary)),
            ),
          IconButton(
            tooltip: l10n.entitlementsScanBarcode,
            icon: Icon(Icons.qr_code_scanner, size: 18, color: p.primary),
            onPressed: _scan,
          ),
        ]),
        if (c.tracking == 'serial') ...[
          TextField(
            controller: c.serialsC,
            minLines: 2,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              hintText: l10n.entitlementsSerialHint,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 4),
          Text(
              l10n.entitlementsSerialCount(
                  c.serials.length, qty(widget.quantity)),
              style: hint),
        ] else ...[
          for (final l in c._lots) _lotRow(p, l),
          Row(children: [
            Expanded(
                child: Text(
                    l10n.entitlementsLotTotal(
                        qty(c.lotTotal), qty(widget.quantity)),
                    style: hint)),
            TextButton.icon(
              onPressed: () => setState(() => c._lots.add(_LotRow())),
              icon: const Icon(Icons.add, size: 16),
              label: Text(l10n.entitlementsAddLot),
            ),
          ]),
        ],
        if (err != null && widget.required)
          Text(err, style: context.type.caption.copyWith(color: p.danger)),
      ]),
    );
  }

  Widget _lotRow(AppPalette p, _LotRow l) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Expanded(
          flex: 3,
          child: TextField(
            controller: l.lotC,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
                isDense: true,
                labelText: l10n.entitlementsLotNo,
                border: const OutlineInputBorder()),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 70,
          child: TextField(
            controller: l.qtyC,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
            ],
            decoration: InputDecoration(
                isDense: true,
                labelText: l10n.entitlementsLotQty,
                border: const OutlineInputBorder()),
          ),
        ),
        const SizedBox(width: 2),
        // SKT metin olarak satirda gorunur (yalniz ipucunda degil).
        Tooltip(
          message: l.expiry == null
              ? l10n.entitlementsExpiryOptionalTooltip
              : l10n.entitlementsExpiryChangeTooltip,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              foregroundColor: l.expiry == null ? p.ink3 : p.primaryInk,
            ),
            icon: const Icon(Icons.event_outlined, size: 16),
            label: Text(
                l.expiry == null
                    ? l10n.entitlementsExpiryShort
                    : l10n.entitlementsExpiryLabel(dayText(l.expiry)),
                style: context.type.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: l.expiry == null ? p.ink3 : p.primaryInk)),
            onPressed: () => _pickExpiry(l),
          ),
        ),
        if (c._lots.length > 1)
          IconButton(
            tooltip: l10n.entitlementsRemove,
            icon: Icon(Icons.close, size: 16, color: p.ink3),
            onPressed: () => setState(() {
              c._lots.remove(l);
              l.dispose();
            }),
          ),
      ]),
    );
  }
}
