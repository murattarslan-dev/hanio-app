import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/barcode.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/barcode_scanner.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/partner_picker.dart';
import '../../bundles/bundles_module.dart';
import '../data/stock_repository.dart';
import '../logic/receipt_lines.dart';
import '../stock_module.dart';

/// Stok giris belgesi (irsaliye/fatura karsiligi): depo, tedarikci, belge no,
/// tarih ve cok satirli urun girisi. Takipli urunde parti/seri + SKT girilir;
/// GS1 DataMatrix okutulunca urun, lot, seri ve SKT kendiliginden dolar.
class ReceiptFormPage extends StatefulWidget {
  const ReceiptFormPage({super.key, this.warehouseId, this.repository});
  final String? warehouseId;
  final StockRepository? repository;

  @override
  State<ReceiptFormPage> createState() => _ReceiptFormPageState();
}

class _ReceiptFormPageState extends State<ReceiptFormPage> {
  late final StockRepository _repo = widget.repository ?? StockRepository();
  final _docC = TextEditingController();
  final _noteC = TextEditingController();
  final _lines = <ReceiptLine>[];
  Map<String, String> _warehouses = const {};
  String? _warehouseId;
  String? _supplierId, _supplierName;
  DateTime _date = DateTime.now();
  bool _loading = true, _saving = false;

  @override
  void initState() {
    super.initState();
    _warehouseId = widget.warehouseId;
    _load();
  }

  Future<void> _load() async {
    try {
      final w = await _repo.warehouseNames(activeOnly: true);
      if (!mounted) return;
      setState(() {
        _warehouses = w;
        if (_warehouseId == null && w.length == 1) _warehouseId = w.keys.first;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  @override
  void dispose() {
    _docC.dispose();
    _noteC.dispose();
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _addProducts() async {
    final picked = await showProductPicker(context,
        title: 'Girişe ürün ekle',
        direction: 'purchase',
        existingIds: {for (final l in _lines) l.productId});
    if (picked == null || !mounted) return;
    setState(() {
      for (final p in picked) {
        _lines.add(ReceiptLine(product: p, quantity: 1));
      }
    });
  }

  /// Barkod okut: GS1 ise GTIN'den urun bulunur, lot/seri/SKT satira yazilir.
  Future<void> _scan() async {
    final code = await showBarcodeScanner(context);
    if (code == null || code.trim().isEmpty || !mounted) return;
    try {
      final found = await _repo.productsByBarcode(code);
      if (!mounted) return;
      if (found.isEmpty) {
        return _snack('Bu barkoda ait ürün yok (${productBarcodeOf(code)})');
      }
      late final String msg;
      setState(
          () => msg = applyReceiptScan(_lines, found.first, parseGs1(code)));
      _snack(msg);
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: _date,
        firstDate: DateTime(now.year - 3),
        lastDate: now,
        helpText: 'Giriş tarihi');
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    if (_warehouseId == null) return _snack('Depo seçin');
    if (_lines.isEmpty) return _snack('En az bir ürün ekleyin');
    for (final l in _lines) {
      final err = validateReceiptLine(l);
      if (err != null) return _snack(err);
    }
    setState(() => _saving = true);
    try {
      final r = await _repo.createReceipt({
        'warehouse_id': _warehouseId,
        if (_supplierId != null) 'supplier_id': _supplierId,
        if (_docC.text.trim().isNotEmpty) 'document_no': _docC.text.trim(),
        'received_at': dayParam(_date),
        if (_noteC.text.trim().isNotEmpty) 'note': _noteC.text.trim(),
        'lines': [for (final l in _lines) l.toJson()],
      });
      if (!mounted) return;
      final rc = Map<String, dynamic>.from(r['receipt'] as Map? ?? const {});
      _snack('${rc['code'] ?? 'Giriş'} kaydedildi');
      context.goStockReceiptDetail('${rc['id']}');
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final p = context.palette;
    final totalQty = _lines.fold<double>(0, (s, l) => s + l.quantity);
    final totalCost =
        _lines.fold<double>(0, (s, l) => s + l.quantity * (l.unitCost ?? 0));
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: HanioBody(children: [
            HanioSectionCard(
              label: 'Belge',
              child: Column(children: [
                HanioField(
                  label: 'Depo',
                  child: DropdownButtonFormField<String>(
                    key: const ValueKey('receipt-warehouse'),
                    initialValue: _warehouseId,
                    isExpanded: true,
                    decoration: const InputDecoration(isDense: true),
                    hint: const Text('Depo seçin'),
                    items: [
                      for (final e in _warehouses.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => setState(() => _warehouseId = v),
                  ),
                ),
                const SizedBox(height: 12),
                HanioField(
                  label: 'Tedarikçi',
                  child: PartnerPickerField(
                    name: _supplierName,
                    title: 'Tedarikçi seç',
                    hint: 'İsteğe bağlı',
                    search: _repo.searchSuppliers,
                    onPicked: (m) => setState(() {
                      _supplierId = '${m['id']}';
                      _supplierName = '${m['name'] ?? ''}';
                    }),
                  ),
                ),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: HanioField(
                      label: 'İrsaliye / fatura no',
                      child: TextField(
                          controller: _docC,
                          decoration: const InputDecoration(
                              isDense: true, hintText: 'IRS-2026-114')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HanioField(
                      label: 'Giriş tarihi',
                      child: InkWell(
                        onTap: _pickDate,
                        child: InputDecorator(
                          decoration: const InputDecoration(isDense: true),
                          child: Row(children: [
                            Expanded(child: Text(dayLabel(_date))),
                            Icon(Icons.event_outlined, size: 18, color: p.ink3),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ]),
              ]),
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              HanioButton('Ürün ekle',
                  icon: Icons.add, onPressed: _saving ? null : _addProducts),
              HanioButton('Barkod okut',
                  icon: Icons.qr_code_scanner,
                  tone: HanioTone.neutral,
                  onPressed: _saving ? null : _scan),
            ]),
            if (_lines.isEmpty)
              const HanioEmptyState(
                icon: Icons.move_to_inbox_outlined,
                title: 'Henüz ürün eklenmedi',
                subtitle:
                    'Ürün ekleyin ya da kutudaki karekodu okutun: GS1 karekodda parti no, seri no ve SKT kendiliğinden dolar.',
              )
            else
              for (var i = 0; i < _lines.length; i++)
                _LineCard(
                  key: ObjectKey(_lines[i]),
                  line: _lines[i],
                  onChanged: () => setState(() {}),
                  onRemove: () => setState(() => _lines.removeAt(i)),
                ),
            HanioSectionCard(
              label: 'Özet',
              child: Column(children: [
                _sum(p, 'Kalem', '${_lines.length}'),
                _sum(p, 'Toplam miktar', qty(totalQty)),
                if (totalCost > 0) _sum(p, 'Toplam maliyet', money(totalCost)),
                const SizedBox(height: 8),
                TextField(
                    controller: _noteC,
                    decoration: const InputDecoration(
                        isDense: true, hintText: 'Not (isteğe bağlı)')),
              ]),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('receipt-save'),
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check),
                label: const Text('Girişi kaydet'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _sum(AppPalette p, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
              child: Text(k, style: TextStyle(fontSize: 13.5, color: p.ink3))),
          Text(v,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
        ]),
      );
}

/// Giris satiri: miktar, birim maliyet ve (takipli urunde) parti/seri satirlari.
class _LineCard extends StatefulWidget {
  const _LineCard(
      {super.key,
      required this.line,
      required this.onChanged,
      required this.onRemove});
  final ReceiptLine line;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  State<_LineCard> createState() => _LineCardState();
}

class _LineCardState extends State<_LineCard> {
  ReceiptLine get l => widget.line;

  void _changed() {
    setState(() {});
    widget.onChanged();
  }

  Future<DateTime?> _pickDay(DateTime? initial, String help) {
    final now = DateTime.now();
    return showDatePicker(
        context: context,
        initialDate: initial ?? DateTime(now.year + 1, now.month, now.day),
        firstDate: DateTime(now.year - 10),
        lastDate: DateTime(now.year + 30),
        helpText: help);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = '${l.product['name'] ?? 'Ürün'}';
    final sub = [
      '${l.product['sku'] ?? ''}',
      '${l.product['barcode'] ?? ''}',
      switch (l.tracking) {
        'lot' => 'Lot takipli',
        'serial' => 'Seri takipli',
        _ => '',
      },
      if (l.requiresExpiry) 'SKT zorunlu',
    ].where((e) => e.isNotEmpty).join(' · ');
    final err = validateReceiptLine(l);
    return HanioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const HanioAvatar('', icon: Icons.inventory_2_outlined, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface)),
              if (sub.isNotEmpty)
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: p.ink3)),
            ]),
          ),
          IconButton(
              tooltip: 'Kaldır',
              icon: Icon(Icons.close, size: 18, color: p.ink3),
              onPressed: widget.onRemove),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: _NumField(
              label: 'Miktar (${l.product['unit'] ?? 'adet'})',
              value: l.quantity,
              onChanged: (v) {
                l.quantity = v ?? 0;
                _changed();
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _NumField(
              label: 'Birim maliyet (TRY)',
              value: l.unitCost,
              onChanged: (v) {
                l.unitCost = v;
                _changed();
              },
            ),
          ),
        ]),
        if (l.tracked) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 6, 8),
            decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.line)),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Icon(Icons.qr_code_2, size: 16, color: p.ink2),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                          l.tracking == 'serial'
                              ? 'Seri numaraları · ${l.lots.length}/${qty(l.quantity)}'
                              : 'Partiler · ${qty(l.lotTotal)}/${qty(l.quantity)}',
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: p.onSurface)),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() {
                        l.lots.add(ReceiptLot(
                            quantity: l.tracking == 'serial'
                                ? 1
                                : (l.quantity - l.lotTotal)
                                    .clamp(0, double.infinity)
                                    .toDouble()));
                        widget.onChanged();
                      }),
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(
                          l.tracking == 'serial' ? 'Seri ekle' : 'Lot ekle'),
                    ),
                  ]),
                  for (final x in l.lots) _lotRow(p, x),
                  if (l.lots.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 4),
                      child: Text(
                          'İsteğe bağlı. Girilmeyen miktar lotsuz stoğa yazılır.',
                          style: TextStyle(fontSize: 11.5, color: p.ink3)),
                    ),
                ]),
          ),
        ],
        if (err != null && l.quantity > 0) ...[
          const SizedBox(height: 6),
          Text(err, style: TextStyle(fontSize: 12, color: p.danger)),
        ],
      ]),
    );
  }

  Widget _lotRow(AppPalette p, ReceiptLot x) {
    final serial = l.tracking == 'serial';
    final exp = x.expiry;
    final today = DateTime.now();
    final expTone = exp == null
        ? p.ink3
        : (isExpired(exp, today) ? p.danger : p.primaryInk);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Expanded(
          flex: 3,
          child: TextFormField(
            initialValue: serial ? x.serialNo : x.lotNo,
            onChanged: (v) {
              if (serial) {
                x.serialNo = v;
              } else {
                x.lotNo = v;
              }
              _changed();
            },
            decoration: InputDecoration(
                isDense: true,
                labelText: serial ? 'Seri no' : 'Lot no',
                border: const OutlineInputBorder()),
          ),
        ),
        if (!serial) ...[
          const SizedBox(width: 6),
          SizedBox(
            width: 72,
            child: TextFormField(
              initialValue: numToInput(x.quantity),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
              ],
              onChanged: (v) {
                x.quantity = parseNum(unformatInput(v)) ?? 0;
                _changed();
              },
              decoration: const InputDecoration(
                  isDense: true,
                  labelText: 'Adet',
                  border: OutlineInputBorder()),
            ),
          ),
        ],
        const SizedBox(width: 4),
        TextButton.icon(
          style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6)),
          onPressed: () async {
            final d = await _pickDay(x.expiry, 'Son kullanma tarihi');
            if (d != null) {
              x.expiry = d;
              _changed();
            }
          },
          icon: Icon(Icons.event_outlined, size: 16, color: expTone),
          label: Text(exp == null ? 'SKT' : dayLabel(exp),
              style: TextStyle(fontSize: 12.5, color: expTone)),
        ),
        IconButton(
          tooltip: 'Kaldır',
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.close, size: 16, color: p.ink3),
          onPressed: () {
            l.lots.remove(x);
            if (serial && l.quantity > l.lots.length && l.lots.isNotEmpty) {
              l.quantity = l.lots.length.toDouble();
            }
            _changed();
          },
        ),
      ]),
    );
  }
}

/// Sayi alani (binlik ayracli). Bos = null.
class _NumField extends StatefulWidget {
  const _NumField(
      {required this.label, required this.value, required this.onChanged});
  final String label;
  final double? value;
  final ValueChanged<double?> onChanged;

  @override
  State<_NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<_NumField> {
  late final _c = TextEditingController(
      text: widget.value == null || widget.value == 0
          ? ''
          : numToInput(widget.value));

  @override
  void didUpdateWidget(covariant _NumField old) {
    super.didUpdateWidget(old);
    // Barkod okutmayla miktar disaridan degisirse alani guncelle.
    final cur = parseNum(unformatInput(_c.text));
    if (widget.value != null && widget.value != cur) {
      _c.text = numToInput(widget.value);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsInputFormatter()],
        onChanged: (v) => widget.onChanged(parseNum(unformatInput(v))),
        decoration: InputDecoration(isDense: true, labelText: widget.label),
      );
}
