import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/expired_lot_confirm.dart';
import '../../../bundles/bundles_module.dart';
import '../../../entitlements/entitlements_module.dart';
import '../../../stock/stock_module.dart';
import '../../data/warehouse_repository.dart';
import '../../logic/stock_op_rules.dart';
import '../../../../l10n/l10n.dart';

/// Stok islemi: bu depodan cikis, baska depoya transfer ya da hizli giris.
/// Urun aramali seciciden (ad/stok kodu/barkod) secilir; takipli urunde
/// parti/seri girilir (bos birakilirsa FEFO: SKT'si en yakin parti once).
/// Cikista neden (fire, kirik...), giriste birim maliyet ve tarih alinir.
/// Basariliysa Navigator.pop(context, true). Hata diyalog icinde gosterilir;
/// girilen bilgi varken kapatmak onay ister (barrierDismissible: false ile ac).
class StockOpDialog extends StatefulWidget {
  const StockOpDialog(
      {super.key,
      required this.warehouseId,
      required this.names,
      this.stocks = const [],
      this.initialType = 'out'});

  final String warehouseId;
  final Map<String, String> names; // productId -> ad

  /// Bu deponun stok satirlari: cikis/transferde kullanilabilir miktari
  /// gostermek icin.
  final List<Map<String, dynamic>> stocks;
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
  bool _whLoading = true;
  String? _whError;
  bool _submitting = false;
  String? _error;

  bool get _dirty =>
      _product != null ||
      _qty.text.trim().isNotEmpty ||
      _cost.text.trim().isNotEmpty;

  /// Transfer icin baska aktif depo yok (yukleme basarili ve liste bos).
  bool get _noTarget => !_whLoading && _whError == null && _warehouses.isEmpty;

  @override
  void initState() {
    super.initState();
    _loadWarehouses();
  }

  Future<void> _loadWarehouses() async {
    setState(() {
      _whLoading = true;
      _whError = null;
    });
    try {
      final all = await _repo.list(active: true, limit: 100);
      if (!mounted) return;
      setState(() {
        _whLoading = false;
        _warehouses = all.items
            .where((w) => w['id'].toString() != widget.warehouseId)
            .toList();
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _whLoading = false;
          _whError = apiErrorMessage(e);
        });
      }
    }
  }

  Future<void> _close() async {
    if (_submitting) return;
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (mounted) Navigator.pop(context, false);
  }

  @override
  void dispose() {
    _qty.dispose();
    _cost.dispose();
    _serial.dispose();
    super.dispose();
  }

  /// Diyalog icinde satir ici hata (SnackBar diyalogun arkasinda kalir).
  void _snack(String m) => setState(() => _error = m);

  double get _quantity => double.tryParse(unformatInput(_qty.text)) ?? 0;

  Future<void> _pickProduct() async {
    final picked = await showProductPicker(context,
        title: context.l10n.warehousesOpPickProduct,
        single: true,
        direction: 'purchase');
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
    if (pid == null) return _snack(context.l10n.warehousesOpPickProduct);
    if (quantity <= 0) return _snack(context.l10n.warehousesOpInvalidQty);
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
      if (_target == null) return _snack(context.l10n.warehousesOpPickTarget);
      body['from_warehouse_id'] = widget.warehouseId;
      body['to_warehouse_id'] = _target;
    } else {
      body['warehouse_id'] = widget.warehouseId;
    }
    final cost = parseNum(unformatInput(_cost.text));
    if (_type == 'in' && cost != null) body['unit_cost'] = cost;

    setState(() {
      _submitting = true;
      _error = null;
    });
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
        helpText: context.l10n.warehousesOpDateHelp);
    if (d != null) setState(() => _date = d);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = _product == null ? null : '${_product!['name'] ?? ''}';
    final balance = _product == null || _type == 'in'
        ? null
        : stockBalanceOf(widget.stocks, '${_product!['id']}');
    final warn = balance == null ? null : stockOpWarning(balance, _quantity);
    final sub = _product == null
        ? ''
        : ['${_product!['sku'] ?? ''}', '${_product!['barcode'] ?? ''}']
            .where((e) => e.isNotEmpty)
            .join(' · ');
    return PopScope(
      canPop: !_dirty && !_submitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: _dialog(context, p, name, sub, balance, warn),
    );
  }

  Widget _dialog(BuildContext context, AppPalette p, String? name, String sub,
      StockBalance? balance, String? warn) {
    final l = context.l10n;
    final unit = _product?['unit'];
    return AlertDialog(
      title: Text(l.warehousesOpTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 'in', label: Text(l.warehousesOpIn)),
                  ButtonSegment(value: 'out', label: Text(l.warehousesOpOut)),
                  ButtonSegment(
                      value: 'transfer',
                      label: Text(l.warehousesOpTransfer),
                      enabled: !_noTarget || _type == 'transfer'),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() {
                  _type = s.first;
                  _reason = '';
                  _error = null;
                }),
              ),
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _pickProduct,
                child: InputDecorator(
                  decoration:
                      InputDecoration(labelText: l.warehousesOpProductLabel),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name ?? l.warehousesOpProductHint,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.type.body.copyWith(
                                    color:
                                        name == null ? p.ink3 : p.onSurface)),
                            if (sub.isNotEmpty)
                              Text(sub, style: context.type.caption),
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
                        labelText: _product == null
                            ? l.warehousesOpQtyLabel
                            : l.warehousesOpQtyUnitLabel(
                                '${_product!['unit'] ?? 'adet'}')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration:
                          InputDecoration(labelText: l.warehousesOpDateLabel),
                      child: Text(dayText(_date)),
                    ),
                  ),
                ),
              ]),
              if (balance != null) ...[
                const SizedBox(height: 6),
                Text(
                    balance.quantity == 0
                        ? l.warehousesOpNoStock
                        : l.warehousesOpBalance(
                                qty(balance.quantity), qty(balance.available)) +
                            (unit == null ? '' : ' $unit'),
                    style: context.type.caption),
                if (warn != null)
                  Text(warn,
                      style: context.type.caption.copyWith(color: p.accentInk)),
              ],
              if (_type == 'in') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _cost,
                  onChanged: (_) => setState(() {}),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [ThousandsInputFormatter()],
                  decoration: InputDecoration(
                      labelText: l.warehousesOpCostLabel,
                      helperText: l.warehousesOpCostHelper),
                ),
              ],
              if (_type == 'out') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _reason.isEmpty ? null : _reason,
                  isExpanded: true,
                  decoration:
                      InputDecoration(labelText: l.warehousesOpReasonLabel),
                  items: [
                    for (final e in stockReasonLabels.entries)
                      if (e.key != 'sayim')
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _reason = v ?? ''),
                ),
              ],
              if (_type == 'transfer' && _whLoading) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ] else if (_type == 'transfer' && _whError != null) ...[
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: Text(l.warehousesOpWarehousesError('$_whError'),
                        style: context.type.label.copyWith(
                            fontWeight: FontWeight.w400, color: p.danger)),
                  ),
                  TextButton(
                      onPressed: _loadWarehouses, child: Text(l.commonRetry)),
                ]),
              ] else if (_type == 'transfer' && _noTarget) ...[
                const SizedBox(height: 12),
                Text(l.warehousesOpNoTarget,
                    style: context.type.label
                        .copyWith(fontWeight: FontWeight.w400)),
              ] else if (_type == 'transfer') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _target,
                  isExpanded: true,
                  decoration:
                      InputDecoration(labelText: l.warehousesOpTargetLabel),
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
                    child: Text(l.warehousesOpFefoHint,
                        style: context.type.caption),
                  ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!,
                    style: context.type.bodySm.copyWith(color: p.danger)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _submitting ? null : _close,
            child: Text(l.commonCancelForm)),
        FilledButton(
          onPressed: _submitting || (_type == 'transfer' && _noTarget)
              ? null
              : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Text(l.commonSave),
        ),
      ],
    );
  }
}
