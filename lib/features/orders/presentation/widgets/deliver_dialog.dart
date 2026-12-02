import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../l10n/l10n.dart';
import '../../../entitlements/entitlements_module.dart';
import '../../../stock/stock_module.dart';

/// Depodaki partileri getirir (GET /stock/lots): {lots, serials, lotless}.
typedef LotLoader = Future<Map<String, dynamic>> Function(
    String warehouseId, String productId);

/// Teslimat sonucu: satirlar + teslimatin GERCEKTE oldugu tarih + teslim alan
/// kisi (hekim). Tarih gecmise alinabilir; stok hareketi de siparisin teslim
/// tarihi de bu degeri alir (bkz. API deliverReq.delivered_at).
typedef DeliverResult = ({
  List<Map<String, dynamic>> lines,
  DateTime deliveredAt,
  String? contactId
});

/// Siparis teslimi: teslim tarihi + her kalem icin miktar (+ urunlu ise depo).
/// Kategori kaleminde ("50 Abutment") verilecek urun secilir; seri/lot takipli
/// urunde numaralar girilir (satista zorunlu, alista opsiyonel).
/// Onaylaninca [DeliverResult] dondurur; iptalde null.
class DeliverDialog extends StatefulWidget {
  const DeliverDialog({
    super.key,
    required this.items,
    required this.warehouses,
    this.products = const {},
    this.categoryProducts = const {},
    this.contacts = const [],
    this.purchase = false,
    this.loadLots,
    this.defaultWarehouseId,
  });

  final List<Map<String, dynamic>> items;
  final Map<String, String> warehouses; // id -> ad
  /// Urunlu kalemlerin urunleri (id -> urun; takip turu icin).
  final Map<String, Map<String, dynamic>> products;

  /// Kategori kalemleri icin secilebilir urunler (kategori -> urunler).
  final Map<String, List<Map<String, dynamic>>> categoryProducts;

  /// Musterinin yetkili kisileri (teslim alan hekim).
  final List<Map<String, dynamic>> contacts;
  final bool purchase;

  /// Satista FEFO onerisi icin (verilmezse "FEFO" dugmesi yok).
  final LotLoader? loadLots;

  /// Siparisin deposu (listede varsa varsayilan secilir).
  final String? defaultWarehouseId;

  @override
  State<DeliverDialog> createState() => _DeliverDialogState();
}

class _LineState {
  final Map<String, dynamic> item;
  final TextEditingController qtyC = TextEditingController();
  final serial = SerialEntryController();
  String? warehouseId;
  String? productId; // kategori kaleminde secilen urun
  _LineState(this.item);

  double get ordered =>
      (item['quantity'] is num) ? (item['quantity'] as num).toDouble() : 0;
  double get delivered => (item['delivered_quantity'] is num)
      ? (item['delivered_quantity'] as num).toDouble()
      : 0;
  double get remaining => ordered - delivered;
  String get category => (item['category'] ?? '').toString();
  bool get isCategory =>
      category.isNotEmpty && (item['product_id'] ?? '').toString().isEmpty;
  bool get hasProduct =>
      (item['product_id'] ?? '').toString().isNotEmpty || isCategory;
  double get qty => double.tryParse(unformatInput(qtyC.text)) ?? 0;

  void dispose() {
    qtyC.dispose();
    serial.dispose();
  }
}

class _DeliverDialogState extends State<DeliverDialog> {
  late final List<_LineState> _lines;

  /// Teslimatin gerceklestigi tarih. Varsayilan bugun; gecmise alinabilir.
  DateTime _deliveredAt = DateTime.now();
  String? _contactId;

  /// Dogrulama hatasi: diyalogun icinde gosterilir (SnackBar diyalogun
  /// arkasinda kalir).
  String? _error;

  @override
  void initState() {
    super.initState();
    final firstWh = widget.warehouses.containsKey(widget.defaultWarehouseId)
        ? widget.defaultWarehouseId
        : (widget.warehouses.isNotEmpty ? widget.warehouses.keys.first : null);
    _lines = widget.items.map((it) {
      final l = _LineState(it);
      final rem = l.remaining;
      // Kategori hakki genelde parca parca kullanilir: miktar elle girilir.
      if (rem > 0 && !l.isCategory) l.qtyC.text = numToInput(rem);
      if (l.hasProduct) l.warehouseId = firstWh;
      if (!l.isCategory) {
        final pr = widget.products['${it['product_id']}'];
        l.serial.reset('${pr?['tracking'] ?? 'none'}', l.qty,
            barcode: pr?['barcode']);
      }
      return l;
    }).toList();
    if (widget.contacts.length == 1) {
      _contactId = '${widget.contacts.first['id']}';
    }
  }

  void _pickProduct(_LineState l, String? id) => setState(() {
        l.productId = id;
        final pr = (widget.categoryProducts[l.category] ?? const [])
            .where((p) => '${p['id']}' == id);
        l.serial.reset(
            '${pr.isEmpty ? 'none' : pr.first['tracking'] ?? 'none'}', l.qty,
            barcode: pr.isEmpty ? null : pr.first['barcode']);
      });

  void _fail(String m) => setState(() => _error = m);

  /// FEFO onerisi: secili depodaki partilerden SKT'si en yakin (gecmisler
  /// haric) olanlarla seri/lot girisini doldurur.
  Future<String?> _suggest(_LineState l) async {
    final t = context.l10n;
    final pid = l.isCategory ? l.productId : '${l.item['product_id']}';
    if (l.warehouseId == null || pid == null) return t.ordersDeliverPickFirst;
    try {
      final d = await widget.loadLots!(l.warehouseId!, pid);
      final today = DateTime.now();
      if (l.serial.tracking == 'serial') {
        final serials = [
          for (final e in (d['serials'] as List? ?? const []))
            if (e['expired'] != true) '${e['serial_no']}'
        ].take(l.qty.toInt()).toList();
        if (serials.isEmpty) return t.ordersDeliverNoSerials;
        l.serial.fillSerials(serials);
        return t.ordersDeliverSerialsSuggested(serials.length);
      }
      final lots = [
        for (final e in (d['lots'] as List? ?? const []))
          LotBalance.fromJson(Map<String, dynamic>.from(e as Map))
      ];
      final picks = suggestFefo(lots, l.qty, today: today);
      if (picks.isEmpty) return t.ordersDeliverNoLots;
      l.serial.fillLots(picks);
      final got = picks.fold<double>(0, (a, e) => a + e.quantity);
      return got + 0.00005 < l.qty
          ? t.ordersDeliverLotsShort(qty(got), qty(l.qty - got))
          : t.ordersDeliverFefo(picks.map((e) => e.lotNo).join(', '));
    } catch (_) {
      return t.ordersDeliverLotsError;
    }
  }

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  void _submit() {
    setState(() => _error = null);
    final t = context.l10n;
    final lines = <Map<String, dynamic>>[];
    for (final l in _lines) {
      if (l.qty <= 0) continue;
      final name =
          (l.item['name_snapshot'] ?? t.ordersDeliverLineFallback).toString();
      if (l.hasProduct && l.warehouseId == null) {
        return _fail(t.ordersDeliverPickWarehouse(name));
      }
      if (l.isCategory) {
        if (l.productId == null) return _fail(t.ordersDeliverPickProduct(name));
        if (l.qty > l.remaining + 0.00005) {
          return _fail(t.ordersDeliverOverEntitlement(name, qty(l.remaining)));
        }
      }
      final err = l.serial.validate(l.qty, required: !widget.purchase);
      if (err != null) return _fail(t.ordersDeliverLineError(name, err));
      final serials = l.serial.toJson();
      lines.add({
        'order_item_id': l.item['id'],
        'quantity': l.qty,
        if (l.hasProduct) 'warehouse_id': l.warehouseId,
        if (l.isCategory) 'product_id': l.productId,
        if (serials.isNotEmpty) 'serials': serials,
      });
    }
    if (lines.isEmpty) return _fail(t.ordersDeliverEnterQty);
    Navigator.pop<DeliverResult>(context,
        (lines: lines, deliveredAt: _deliveredAt, contactId: _contactId));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _deliveredAt,
      firstDate: DateTime(now.year - 5),
      lastDate: now, // ileri tarihli teslimat yok
      helpText: context.l10n.ordersDeliverDate,
    );
    if (d != null) setState(() => _deliveredAt = d);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = context.l10n;
    return AlertDialog(
      title: Text(t.ordersDeliverTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.warehouses.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(t.ordersDeliverNoWarehouse,
                    style: TextStyle(color: scheme.error)),
              ),
            _dateRow(scheme),
            if (!widget.purchase && widget.contacts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: DropdownButtonFormField<String?>(
                  initialValue: _contactId,
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: t.ordersDeliverReceiver,
                      isDense: true,
                      border: const OutlineInputBorder()),
                  items: [
                    DropdownMenuItem<String?>(
                        value: null, child: Text(t.ordersDeliverNotSpecified)),
                    for (final c in widget.contacts)
                      DropdownMenuItem<String?>(
                          value: '${c['id']}', child: Text('${c['name']}')),
                  ],
                  onChanged: (v) => setState(() => _contactId = v),
                ),
              ),
            for (final l in _lines) _lineCard(l, scheme),
            if (_error != null)
              Container(
                key: const ValueKey('deliver-error'),
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(children: [
                  Icon(Icons.error_outline, size: 18, color: scheme.error),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(_error!,
                          style: TextStyle(color: scheme.onErrorContainer))),
                ]),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t.commonCancelForm)),
        FilledButton(onPressed: _submit, child: Text(t.ordersDeliverTitle)),
      ],
    );
  }

  /// Teslim tarihi secici. Bugunden farkliysa gecmise donuk oldugu belirtilir
  /// ki kullanici stok cikisinin o tarihe yazilacagini bilsin.
  Widget _dateRow(ColorScheme scheme) {
    final now = DateTime.now();
    final isToday = _deliveredAt.year == now.year &&
        _deliveredAt.month == now.month &&
        _deliveredAt.day == now.day;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: _pickDate,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: context.l10n.ordersDeliverDate,
            isDense: true,
            border: const OutlineInputBorder(),
            helperText: isToday ? null : context.l10n.ordersDeliverBackdated,
          ),
          child: Row(children: [
            Expanded(
              child: Text(dayText(_deliveredAt)),
            ),
            Icon(Icons.calendar_month_outlined,
                size: 18, color: scheme.outline),
          ]),
        ),
      ),
    );
  }

  Widget _lineCard(_LineState l, ColorScheme scheme) {
    final t = context.l10n;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Paket bileseni ise paket adi (detay sayfasi '_group_name' ekler).
          if ((l.item['_group_name'] ?? '').toString().isNotEmpty)
            Text(t.ordersDeliverBundle('${l.item['_group_name']}'),
                style: context.type.caption.copyWith(
                    fontWeight: FontWeight.w700, color: scheme.tertiary)),
          Text((l.item['name_snapshot'] ?? t.ordersProductFallback).toString(),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(
              t.ordersDeliverLineQty(
                  qty(l.ordered), qty(l.delivered), qty(l.remaining)),
              style: context.type.caption.copyWith(color: scheme.outline)),
          if (l.isCategory) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: l.productId,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: t.ordersDeliverProductFor(l.category),
                  isDense: true),
              items: [
                for (final pr in widget.categoryProducts[l.category] ??
                    const <Map<String, dynamic>>[])
                  DropdownMenuItem(
                    value: '${pr['id']}',
                    child: Text(
                      [
                        pr['name'],
                        if ((pr['sku'] ?? '').toString().isNotEmpty) pr['sku']
                      ].join(' · '),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => _pickProduct(l, v),
            ),
          ],
          const SizedBox(height: 8),
          Row(children: [
            SizedBox(
              width: 110,
              child: TextField(
                controller: l.qtyC,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [ThousandsInputFormatter()],
                onChanged: (_) => setState(() {}),
                decoration:
                    InputDecoration(labelText: t.ordersQuantity, isDense: true),
              ),
            ),
            const SizedBox(width: 8),
            if (l.hasProduct)
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: l.warehouseId,
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: t.ordersWarehouse, isDense: true),
                  items: [
                    for (final e in widget.warehouses.entries)
                      DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value.isEmpty ? e.key : e.value)),
                  ],
                  onChanged: (v) => setState(() => l.warehouseId = v),
                ),
              )
            else
              Expanded(
                  child: Text(t.ordersDeliverFreeLine,
                      style: TextStyle(color: scheme.outline))),
          ]),
          if (l.qty > 0)
            SerialEntry(
                controller: l.serial,
                quantity: l.qty,
                required: !widget.purchase,
                onSuggest: widget.purchase || widget.loadLots == null
                    ? null
                    : () => _suggest(l)),
        ]),
      ),
    );
  }
}
