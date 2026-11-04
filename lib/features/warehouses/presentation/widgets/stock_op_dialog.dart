import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/expired_lot_confirm.dart';
import '../../../bundles/bundles_module.dart';
import '../../../entitlements/entitlements_module.dart';
import '../../../stock/stock_module.dart';
import '../../data/warehouse_repository.dart';

/// Stok islemi: bu depodan cikis, baska depoya transfer ya da hizli giris.
/// Urun aramali seciciden (ad/stok kodu/barkod) secilir; takipli urunde
/// parti/seri girilir (bos birakilirsa FEFO: SKT'si en yakin parti once).
/// Cikista neden (fire, kirik...), giriste birim maliyet ve tarih alinir.
/// Basariliysa Navigator.pop(context, true).
class StockOpDialog extends StatefulWidget {
  const StockOpDialog(
      {super.key,
      required this.warehouseId,
      required this.names,
      this.initialType = 'out'});

  final String warehouseId;
  final Map<String, String> names; // productId -> ad
  final String initialType; // in | out | transfer

  @override
  State<StockOpDialog> createState() => _StockOpDialogState();
}

class _StockOpDialogState extends State<StockOpDialog> {
  final _repo = WarehouseRepository();
  final _qty = TextEditingController();
  final _cost = TextEditingController();
  final _serial = SerialEntryController();

  late String _type = widget.initialType;
  Map<String, dynamic>? _product;
  String? _target;
  String _reason = '';
  DateTime _date = DateTime.now();
  List<Map<String, dynamic>> _warehouses = const [];
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadWarehouses();
  }

  Future<void> _loadWarehouses() async {
    try {
      final all = await _repo.list(active: true, limit: 100);
      if (!mounted) return;
      setState(() => _warehouses = all.items
          .where((w) => w['id'].toString() != widget.warehouseId)
          .toList());
    } catch (_) {}
  }

  @override
  void dispose() {
    _qty.dispose();
    _cost.dispose();
    _serial.dispose();
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  double get _quantity => double.tryParse(unformatInput(_qty.text)) ?? 0;

  Future<void> _pickProduct() async {
    final picked = await showProductPicker(context,
        title: 'Ürün seç', single: true, direction: 'purchase');
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      _product = picked.first;
      _serial.reset('${_product!['tracking'] ?? 'none'}', _quantity,
          barcode: _product!['barcode']);
    });
  }

  Future<void> _submit() async {
    final pid = _product?['id'];
    final quantity = _quantity;
    if (pid == null) return _snack('Ürün seç');
    if (quantity <= 0) return _snack('Geçerli miktar gir');
    final err = _serial.validate(quantity, required: false);
    if (err != null) return _snack(err);
    final lots = _serial.toJson();

    final body = <String, dynamic>{
      'type': _type,
      'product_id': pid,
      'quantity': quantity,
      'occurred_at': dayParam(_date),
      if (lots.isNotEmpty) 'lots': lots,
      if (_reason.isNotEmpty) 'reason': _reason,
    };
    if (_type == 'transfer') {
      if (_target == null) return _snack('Hedef depo seç');
      body['from_warehouse_id'] = widget.warehouseId;
      body['to_warehouse_id'] = _target;
    } else {
      body['warehouse_id'] = widget.warehouseId;
    }
    final cost = parseNum(unformatInput(_cost.text));
    if (_type == 'in' && cost != null) body['unit_cost'] = cost;

    setState(() => _submitting = true);
    try {
      final done = await runWithExpiredConfirm(context, (allow) async {
        await _repo.moveStock(body, allowExpired: allow);
        return true;
      });
      if (!mounted) return;
      if (done == true) {
        Navigator.pop(context, true);
      } else {
        setState(() => _submitting = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: _date,
        firstDate: DateTime(now.year - 3),
        lastDate: now,
        helpText: 'Hareket tarihi');
    if (d != null) setState(() => _date = d);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = _product == null ? null : '${_product!['name'] ?? ''}';
    final sub = _product == null
        ? ''
        : ['${_product!['sku'] ?? ''}', '${_product!['barcode'] ?? ''}']
            .where((e) => e.isNotEmpty)
            .join(' · ');
    return AlertDialog(
      title: const Text('Stok işlemi'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'in', label: Text('Giriş')),
                  ButtonSegment(value: 'out', label: Text('Çıkış')),
                  ButtonSegment(value: 'transfer', label: Text('Transfer')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() {
                  _type = s.first;
                  _reason = '';
                }),
              ),
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _pickProduct,
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Ürün'),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name ?? 'Ara ya da barkod okut…',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 14,
                                    color:
                                        name == null ? p.ink3 : p.onSurface)),
                            if (sub.isNotEmpty)
                              Text(sub,
                                  style:
                                      TextStyle(fontSize: 11.5, color: p.ink3)),
                          ]),
                    ),
                    Icon(Icons.search, size: 20, color: p.ink3),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _qty,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [ThousandsInputFormatter()],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                        labelText:
                            'Miktar${_product == null ? '' : ' (${_product!['unit'] ?? 'adet'})'}'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Tarih'),
                      child: Text(dayLabel(_date)),
                    ),
                  ),
                ),
              ]),
              if (_type == 'in') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _cost,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [ThousandsInputFormatter()],
                  decoration: const InputDecoration(
                      labelText: 'Birim maliyet (TRY, isteğe bağlı)',
                      helperText: 'Ortalama maliyete katılır'),
                ),
              ],
              if (_type == 'out') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _reason.isEmpty ? null : _reason,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Neden'),
                  items: [
                    for (final e in stockReasonLabels.entries)
                      if (e.key != 'sayim')
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _reason = v ?? ''),
                ),
              ],
              if (_type == 'transfer') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _target,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Hedef depo'),
                  items: [
                    for (final w in _warehouses)
                      DropdownMenuItem(
                          value: w['id'].toString(),
                          child: Text((w['name'] ?? '').toString())),
                  ],
                  onChanged: (v) => setState(() => _target = v),
                ),
              ],
              if (_serial.active) ...[
                SerialEntry(
                    controller: _serial, quantity: _quantity, required: false),
                if (_type != 'in')
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                        'Parti girmezseniz önce lotsuz stok, sonra SKT\'si en yakın parti (FEFO) düşülür.',
                        style: TextStyle(fontSize: 11.5, color: p.ink3)),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _submitting ? null : () => Navigator.pop(context, false),
            child: const Text('İptal')),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kaydet'),
        ),
      ],
    );
  }
}
