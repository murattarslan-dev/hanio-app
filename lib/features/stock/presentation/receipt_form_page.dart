import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/barcode.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/barcode_scanner.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../../../core/widgets/partner_picker.dart';
import '../../bundles/bundles_module.dart';
import '../../warehouses/warehouses_module.dart';
import '../data/stock_repository.dart';
import '../logic/receipt_lines.dart';
import '../stock_module.dart';
import '../../../l10n/l10n.dart';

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
  bool _loading = true, _saving = false, _saved = false;
  String? _loadError;

  /// Kullanici bir sey girdiyse (satir, tedarikci, belge no, not) kirli.
  bool get _dirty =>
      !_saved &&
      (_lines.isNotEmpty ||
          _supplierId != null ||
          _docC.text.trim().isNotEmpty ||
          _noteC.text.trim().isNotEmpty);

  @override
  void initState() {
    super.initState();
    _warehouseId = widget.warehouseId;
    _docC.addListener(_onText);
    _noteC.addListener(_onText);
    _load();
  }

  void _onText() => setState(() {});

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final w = await _repo.warehouseNames(activeOnly: true);
      if (!mounted) return;
      setState(() {
        _warehouses = w;
        if (_warehouseId != null && !w.containsKey(_warehouseId)) {
          _warehouseId = null;
        }
        if (_warehouseId == null && w.length == 1) _warehouseId = w.keys.first;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = apiErrorMessage(e);
        });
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
        title: context.l10n.stockReceiptAddProducts,
        direction: 'purchase',
        existingIds: {for (final l in _lines) l.productId});
    if (picked == null || !mounted) return;
    setState(() {
      for (final p in picked) {
        _lines.add(ReceiptLine(product: p, quantity: 1));
      }
    });
  }

  /// Surekli okutma: her kod (GS1 ise GTIN'den) urunu bulur; satir yoksa
  /// eklenir, varsa miktar/lot/seri islenir. Bir barkoda birden cok urun
  /// uyarsa kullaniciya sorulur.
  Future<void> _scan() async {
    final n = await showContinuousScanner(context,
        title: context.l10n.stockReceiptScanTitle, onCode: _onScanCode);
    if (n > 0 && mounted) _snack(context.l10n.stockScansProcessed(n));
  }

  Future<String?> _onScanCode(String code) async {
    final l10n = context.l10n;
    if (code.trim().isEmpty) return l10n.stockScanEmptyCode;
    try {
      final found = await _repo.productsByBarcode(code);
      if (!mounted) return null;
      if (found.isEmpty) {
        return l10n.stockScanNoProduct(productBarcodeOf(code));
      }
      final product =
          found.length == 1 ? found.first : await _chooseProduct(found);
      if (product == null || !mounted) return l10n.stockScanNoProductPicked;
      late final String msg;
      setState(() => msg = applyReceiptScan(_lines, product, parseGs1(code)));
      return isReceiptScanError(msg) ? msg : null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Ayni barkodu tasiyan birden cok urun: hangisi?
  Future<Map<String, dynamic>?> _chooseProduct(
          List<Map<String, dynamic>> found) =>
      showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(ctx.l10n.stockScanMultipleProducts),
          children: [
            for (final f in found)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, f),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                      [
                        '${f['name'] ?? ctx.l10n.stockProductFallback}',
                        if ('${f['sku'] ?? ''}'.isNotEmpty) '${f['sku']}',
                      ].join(' · '),
                      style: context.type.body),
                ),
              ),
          ],
        ),
      );

  /// Satiri kaldirir; SnackBar'dan geri alinabilir.
  void _removeLine(int i) {
    final line = _lines[i];
    setState(() => _lines.removeAt(i));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.l10n.stockLineRemoved(
            '${line.product['name'] ?? context.l10n.stockProductFallback}')),
        action: SnackBarAction(
          label: context.l10n.commonUndo,
          onPressed: () {
            if (!mounted) return;
            setState(() => _lines.insert(i.clamp(0, _lines.length), line));
          },
        ),
      ));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: _date,
        firstDate: DateTime(now.year - 3),
        lastDate: now,
        helpText: context.l10n.stockReceiptDate);
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (_warehouseId == null) return _snack(l10n.stockPickWarehouse);
    if (_saving) return;
    if (_lines.isEmpty) return _snack(l10n.stockReceiptNeedsLine);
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
      setState(() => _saved = true);
      _snack(l10n.stockReceiptSaved(
          '${rc['code'] ?? l10n.stockReceiptFallbackTitle}'));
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
    if (_loadError != null) {
      return Scaffold(body: HanioError(message: _loadError, onRetry: _load));
    }
    final p = context.palette;
    final totalQty = _lines.fold<double>(0, (s, l) => s + l.quantity);
    final totalCost =
        _lines.fold<double>(0, (s, l) => s + l.quantity * (l.unitCost ?? 0));
    final l10n = context.l10n;
    return UnsavedChangesGuard(
      dirty: _dirty,
      child: Scaffold(
        body: Column(children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: HanioBody(children: [
                  if (_warehouses.isEmpty)
                    HanioEmptyState(
                      icon: Icons.warehouse_outlined,
                      title: l10n.stockNoActiveWarehouse,
                      subtitle: l10n.stockReceiptNeedsWarehouse,
                      action: HanioButton(l10n.stockAddWarehouse,
                          icon: Icons.add, onPressed: context.goWarehouses),
                    ),
                  _header(p),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    HanioButton(l10n.stockAddProduct,
                        icon: Icons.add,
                        onPressed: _saving ? null : _addProducts),
                    HanioButton(l10n.stockScanBarcode,
                        icon: Icons.qr_code_scanner,
                        tone: HanioTone.neutral,
                        onPressed: _saving ? null : _scan),
                  ]),
                  if (_lines.isEmpty)
                    HanioEmptyState(
                      icon: Icons.move_to_inbox_outlined,
                      title: l10n.stockReceiptNoLinesTitle,
                      subtitle: l10n.stockReceiptNoLinesSubtitle,
                    )
                  else
                    for (var i = 0; i < _lines.length; i++)
                      _LineCard(
                        key: ObjectKey(_lines[i]),
                        line: _lines[i],
                        onChanged: () => setState(() {}),
                        onRemove: () => _removeLine(i),
                      ),
                  HanioField(
                    label: l10n.stockReceiptNote,
                    child: TextField(
                        controller: _noteC,
                        maxLines: 2,
                        decoration: InputDecoration(
                            isDense: true, hintText: l10n.stockOptional)),
                  ),
                ]),
              ),
            ),
          ),
          _footer(p, totalQty, totalCost),
        ]),
      ),
    );
  }

  Widget _header(AppPalette p) => HanioSectionCard(
        label: context.l10n.stockReceiptDocSection,
        child: Column(children: [
          HanioField(
            label: context.l10n.stockReceiptWarehouse,
            child: DropdownButtonFormField<String>(
              key: const ValueKey('receipt-warehouse'),
              initialValue: _warehouseId,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true),
              hint: Text(context.l10n.stockPickWarehouse),
              items: [
                for (final e in _warehouses.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _warehouseId = v),
            ),
          ),
          const SizedBox(height: 12),
          HanioField(
            label: context.l10n.stockReceiptSupplier,
            child: PartnerPickerField(
              name: _supplierName,
              title: context.l10n.stockReceiptPickSupplier,
              hint: context.l10n.stockOptional,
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
                label: context.l10n.stockReceiptDocNo,
                child: TextField(
                    controller: _docC,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                        isDense: true,
                        hintText: context.l10n.stockReceiptDocNoHint)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: HanioField(
                label: context.l10n.stockReceiptDate,
                child: InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(isDense: true),
                    child: Row(children: [
                      Expanded(child: Text(dayText(_date))),
                      Icon(Icons.event_outlined, size: 18, color: p.ink3),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ]),
      );

  /// Sabit alt serit: kalem/miktar/maliyet ozeti + Vazgec/Kaydet.
  /// Dar ekranda (ya da buyuk yazida) ozet dugmelerin ustune alinir; yan
  /// yana dizilince ozet sutunu ~48 px'e sikisip satirlara bolunuyordu.
  Widget _footer(AppPalette p, double totalQty, double totalCost) {
    final l10n = context.l10n;
    final summary = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.stockReceiptFooterSummary(_lines.length, qty(totalQty)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.caption),
          const SizedBox(height: 2),
          Text(
              totalCost > 0
                  ? money(totalCost, currency: 'TRY')
                  : l10n.stockReceiptNoCost,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: totalCost > 0
                  ? context.type.subtitle.copyWith(color: p.primaryInk)
                  : context.type.bodySm
                      .copyWith(fontWeight: FontWeight.w800, color: p.ink3)),
        ]);
    // leave() guard'i bulsun diye guard'in altindaki context.
    final cancel = Builder(
        builder: (ctx) => OutlinedButton(
            onPressed: () => UnsavedChangesGuard.leave(ctx,
                fallback: context.goStockReceipts),
            child: Text(l10n.commonCancelForm)));
    final save = FilledButton.icon(
      key: const ValueKey('receipt-save'),
      onPressed: _saving ? null : _save,
      icon: _saving
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.check),
      label: Text(l10n.commonSave),
    );
    return HanioBottomBar(
      child: LayoutBuilder(builder: (context, c) {
        // Ozet + iki dugme yan yana ~ 440 mantiksal px ister (1.0 olcek).
        final scale = MediaQuery.textScalerOf(context).scale(1);
        if (c.maxWidth >= 440 * scale) {
          return Row(children: [
            Expanded(child: summary),
            cancel,
            const SizedBox(width: 8),
            save,
          ]);
        }
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              summary,
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: cancel),
                const SizedBox(width: 8),
                Expanded(child: save),
              ]),
            ]);
      }),
    );
  }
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
    final l10n = context.l10n;
    final name = '${l.product['name'] ?? l10n.stockProductFallback}';
    final sub = [
      '${l.product['sku'] ?? ''}',
      '${l.product['barcode'] ?? ''}',
      switch (l.tracking) {
        'lot' => l10n.stockLotTracked,
        'serial' => l10n.stockSerialTracked,
        _ => '',
      },
      if (l.requiresExpiry) l10n.stockExpiryRequired,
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
                  style: context.type.button),
              if (sub.isNotEmpty)
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.caption),
            ]),
          ),
          IconButton(
              tooltip: l10n.stockRemove,
              icon: Icon(Icons.close, size: 18, color: p.ink3),
              onPressed: widget.onRemove),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: _NumField(
              label: l10n.stockQtyUnitLabel('${l.product['unit'] ?? 'adet'}'),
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
              label: l10n.stockUnitCostLabel,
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
                              ? l10n.stockSerialsProgress(
                                  l.lots.length, qty(l.quantity))
                              : l10n.stockLotsProgress(
                                  qty(l.lotTotal), qty(l.quantity)),
                          style: context.type.label.copyWith(
                              fontWeight: FontWeight.w800, color: p.onSurface)),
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
                      label: Text(l.tracking == 'serial'
                          ? l10n.stockAddSerial
                          : l10n.stockAddLot),
                    ),
                  ]),
                  for (final x in l.lots)
                    KeyedSubtree(key: ObjectKey(x), child: _lotRow(p, x)),
                  if (l.lots.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 4),
                      child: Text(l10n.stockLotsOptionalHint,
                          style: context.type.caption),
                    ),
                ]),
          ),
        ],
        if (err != null && l.quantity > 0) ...[
          const SizedBox(height: 6),
          Text(err, style: context.type.caption.copyWith(color: p.danger)),
        ],
      ]),
    );
  }

  /// Parti/seri satirini kaldirir; SnackBar'dan geri alinabilir.
  void _removeLot(ReceiptLot x) {
    final serial = l.tracking == 'serial';
    final index = l.lots.indexOf(x);
    final prevQty = l.quantity;
    l.lots.remove(x);
    if (serial && l.quantity > l.lots.length && l.lots.isNotEmpty) {
      l.quantity = l.lots.length.toDouble();
    }
    _changed();
    final label = serial ? x.serialNo.trim() : x.lotNo.trim();
    final l10n = context.l10n;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(label.isEmpty
            ? (serial ? l10n.stockSerialRowRemoved : l10n.stockLotRowRemoved)
            : (serial
                ? l10n.stockSerialRemoved(label)
                : l10n.stockLotRemoved(label))),
        action: SnackBarAction(
          label: l10n.commonUndo,
          onPressed: () {
            if (!mounted) return;
            l.lots.insert(index.clamp(0, l.lots.length), x);
            l.quantity = prevQty;
            _changed();
          },
        ),
      ));
  }

  Widget _lotRow(AppPalette p, ReceiptLot x) {
    final serial = l.tracking == 'serial';
    final exp = x.expiry;
    final today = DateTime.now();
    final expTone = exp == null
        ? p.ink3
        : (isExpired(exp, today) ? p.danger : p.primaryInk);
    final l10n = context.l10n;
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
                labelText: serial ? l10n.stockSerialNo : l10n.stockLotNo,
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
              decoration: InputDecoration(
                  isDense: true,
                  labelText: l10n.stockLotQty,
                  border: const OutlineInputBorder()),
            ),
          ),
        ],
        const SizedBox(width: 4),
        // SKT dugmesi esnek: dar ekran + buyuk yazida tarih kisalir.
        Flexible(
          flex: 2,
          child: TextButton.icon(
            style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6)),
            onPressed: () async {
              final d = await _pickDay(x.expiry, l10n.stockExpiryHelp);
              if (d != null) {
                x.expiry = d;
                _changed();
              }
            },
            icon: Icon(Icons.event_outlined, size: 16, color: expTone),
            label: Text(exp == null ? l10n.stockExpiryShort : dayText(exp),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.label
                    .copyWith(fontWeight: FontWeight.w400, color: expTone)),
          ),
        ),
        IconButton(
          tooltip: l10n.stockRemove,
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.close, size: 16, color: p.ink3),
          onPressed: () => _removeLot(x),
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
